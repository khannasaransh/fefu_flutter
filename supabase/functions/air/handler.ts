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

export type Deps = { cache: AirCache; provider: Provider; now: () => number };

const MAX_AGE = 3 * 3_600_000;
const HOUR = 3_600_000;
/** After this many days the provider no longer revises its numbers. */
const SETTLED_DAYS = 2;
const MAX_BACK = 92;
const MAX_AHEAD = 3;

const headers = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers": "authorization, x-client-info, apikey, content-type",
};
const reply = (status: number, body: unknown) => Response.json(body, { status, headers });

export async function handle(req: Request, deps: Deps): Promise<Response> {
  if (req.method === "OPTIONS") return new Response("ok", { headers });
  let body;
  try {
    body = await req.json();
  } catch {
    return reply(400, { error: "Body must be JSON" });
  }
  if (body?.action === "hourly") return hourly(body, deps);
  if (body?.action === "search") return search(body, deps);
  return reply(400, { error: "Unknown action" });
}

async function search(body: { query?: unknown }, { provider }: Deps): Promise<Response> {
  const query = typeof body.query === "string" ? body.query.trim() : "";
  if (query.length < 2 || query.length > 80) return reply(400, { error: "Bad query" });
  try {
    return reply(200, { places: await provider.search(query) });
  } catch {
    return reply(502, { error: "Search is unavailable" });
  }
}

type HourlyBody = { cell?: unknown; fromDay?: unknown; toDay?: unknown };

async function hourly(body: HourlyBody, { cache, provider, now }: Deps): Promise<Response> {
  const today = Math.floor(now() / (24 * HOUR));
  const cell = parseCell(body.cell);
  const { fromDay, toDay } = body as { fromDay: number; toDay: number };
  if (
    !cell || !Number.isInteger(fromDay) || !Number.isInteger(toDay) ||
    fromDay > toDay || fromDay < today - MAX_BACK || toDay > today + MAX_AHEAD
  ) {
    return reply(400, { error: "Bad cell or days" });
  }

  const from = fromDay * 24, to = toDay * 24 + 23;
  const cached = await cache.read(cell.id, from, to);
  const covered = await cache.coverage(cell.id);
  const fresh = covered !== null && now() - covered.fetchedAt < MAX_AGE &&
    covered.fromDay <= fromDay && covered.toDay >= toDay;
  const complete = Object.keys(cached).length === to - from + 1;
  if (fresh || (complete && toDay < today - SETTLED_DAYS)) return reply(200, { hours: cached });

  try {
    const hours = await provider.hourly(cell.lat, cell.lon, fromDay, toDay);
    await cache.write(cell.id, hours, { fetchedAt: now(), fromDay, toDay });
    return reply(200, { hours });
  } catch {
    return complete
      ? reply(200, { hours: cached })
      : reply(502, { error: "Air quality is unavailable" });
  }
}

/** Only whole grid cells, so that callers share cached rows. */
function parseCell(value: unknown) {
  if (typeof value !== "string" || !/^-?\d{1,2}\.\d,-?\d{1,3}\.\d$/.test(value)) return null;
  const [lat, lon] = value.split(",").map(Number);
  return Math.abs(lat) <= 90 && Math.abs(lon) <= 180 ? { id: value, lat, lon } : null;
}
