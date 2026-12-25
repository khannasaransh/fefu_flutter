export type Hours = Record<number, number>;
export type Coverage = { fetchedAt: number; fromDay: number; toDay: number };
export type FoundPlace = { label: string; lat: number; lon: number; country: string | null };

/** Hours are counted from the epoch in UTC; days likewise. */
export interface AirCache {
  coverage(cell: string): Promise<Coverage | null>;
  read(cell: string, fromHour: number, toHour: number): Promise<Hours>;
  write(cell: string, hours: Hours, coverage: Coverage): Promise<void>;
}

export interface Provider {
  hourly(lat: number, lon: number, fromDay: number, toDay: number): Promise<Hours>;
  search(query: string): Promise<FoundPlace[]>;
}

/** What it takes to get air. */
export type AirDeps = {
  cache: AirCache;
  provider: Provider;
  now: () => number;
  /** Counts calls to the provider. False when a daily limit is reached (ADR-0041). */
  spend(user: string, calls: number): Promise<boolean>;
};

export type Deps = AirDeps & {
  /** The id of the signed-in user, or null for any token that is not a user's. */
  userOf(token: string): Promise<string | null>;
};

export type Cell = { id: string; lat: number; lon: number };

const MAX_AGE = 3 * 3_600_000;
const HOUR = 3_600_000;
/** After this many days the provider no longer revises its numbers. */
const SETTLED_DAYS = 2;
const MAX_BACK = 92;
const MAX_AHEAD = 3;
/** The provider counts a longer period as several calls. */
const DAYS_PER_CALL = 14;

const headers = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers": "authorization, x-client-info, apikey, content-type",
};
const reply = (status: number, body: unknown) => Response.json(body, { status, headers });

const overLimit = () => reply(429, { error: "Too many requests today" });

export async function handle(req: Request, deps: Deps): Promise<Response> {
  if (req.method === "OPTIONS") return new Response("ok", { headers });
  const token = req.headers.get("authorization")?.replace(/^Bearer /i, "");
  const user = token ? await deps.userOf(token) : null;
  if (!user) return reply(401, { error: "Not signed in" });
  let body;
  try {
    body = await req.json();
  } catch {
    return reply(400, { error: "Body must be JSON" });
  }
  if (body?.action === "hourly") return hourly(body, user, deps);
  if (body?.action === "search") return search(body, user, deps);
  return reply(400, { error: "Unknown action" });
}

async function search(
  body: { query?: unknown },
  user: string,
  { provider, spend }: Deps,
): Promise<Response> {
  const query = typeof body.query === "string" ? body.query.trim() : "";
  if (query.length < 2 || query.length > 80) return reply(400, { error: "Bad query" });
  if (!await spend(user, 1)) return overLimit();
  try {
    return reply(200, { places: await provider.search(query) });
  } catch {
    return reply(502, { error: "Search is unavailable" });
  }
}

type HourlyBody = { cell?: unknown; fromDay?: unknown; toDay?: unknown };

async function hourly(body: HourlyBody, user: string, deps: Deps): Promise<Response> {
  const today = Math.floor(deps.now() / (24 * HOUR));
  const cell = parseCell(body.cell);
  const { fromDay, toDay } = body as { fromDay: number; toDay: number };
  if (
    !cell || !Number.isInteger(fromDay) || !Number.isInteger(toDay) ||
    fromDay > toDay || toDay - fromDay > MAX_BACK + MAX_AHEAD || toDay > today + MAX_AHEAD
  ) {
    return reply(400, { error: "Bad cell or days" });
  }
  const hours = await airOf(cell, fromDay, toDay, user, deps);
  if (hours === "over limit") return overLimit();
  if (hours === "unavailable") return reply(502, { error: "Air quality is unavailable" });
  return reply(200, { hours });
}

/** The air of whole days, from the cache where it can be, and counted for
 * [user] where it cannot. */
export async function airOf(
  cell: Cell,
  fromDay: number,
  toDay: number,
  user: string,
  { cache, provider, now, spend }: AirDeps,
): Promise<Hours | "over limit" | "unavailable"> {
  const today = Math.floor(now() / (24 * HOUR));
  const from = fromDay * 24, to = toDay * 24 + 23;
  const cached = await cache.read(cell.id, from, to);
  // The provider has no more of days this old. For a lung that comes back on
  // another phone, what was saved is all there is (ADR-0044).
  if (fromDay < today - MAX_BACK) return cached;
  const covered = await cache.coverage(cell.id);
  const covers = covered !== null && covered.fromDay <= fromDay && covered.toDay >= toDay;
  const fresh = covered !== null && now() - covered.fetchedAt < MAX_AGE;
  const complete = Object.keys(cached).length === to - from + 1;
  // Fetched late enough, so none of it was still a forecast.
  const settled = covers && complete &&
    covered.fetchedAt >= (toDay + 1 + SETTLED_DAYS) * 24 * HOUR;
  if ((covers && fresh) || settled) return cached;

  const calls = Math.ceil((toDay - fromDay + 1) / DAYS_PER_CALL);
  if (!await spend(user, calls)) return complete ? cached : "over limit";

  try {
    const hours = await provider.hourly(cell.lat, cell.lon, fromDay, toDay);
    // Days fetched a moment ago for someone else stay covered.
    const joins = fresh && covered.fromDay <= toDay + 1 && covered.toDay >= fromDay - 1;
    await cache.write(cell.id, hours, {
      fetchedAt: joins ? covered.fetchedAt : now(),
      fromDay: joins ? Math.min(covered.fromDay, fromDay) : fromDay,
      toDay: joins ? Math.max(covered.toDay, toDay) : toDay,
    });
    return hours;
  } catch {
    return complete ? cached : "unavailable";
  }
}

/** Only whole grid cells, so that callers share cached rows. */
function parseCell(value: unknown): Cell | null {
  if (typeof value !== "string" || !/^-?\d{1,2}\.\d,-?\d{1,3}\.\d$/.test(value)) return null;
  const [lat, lon] = value.split(",").map(Number);
  return Math.abs(lat) <= 90 && Math.abs(lon) <= 180 ? { id: value, lat, lon } : null;
}
