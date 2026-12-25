import { type AirDeps, airOf, type Cell, type Hours } from "../air/handler.ts";

/** A phone that wants alerts, and where its lung is. */
export type Phone = {
  /** Where Firebase finds it. */
  address: string;
  user: string;
  lat: number;
  lon: number;
  place: string;
  /** Days on which it tells two things itself, counted from the epoch. */
  fullDays: number[];
  toldOn: number | null;
};

export type Message = { title: string; body: string };

/** "gone" when the phone will never answer under this address again. */
export type Sent = "sent" | "gone" | "failed";
export type Send = (address: string, message: Message) => Promise<Sent>;

export type Deps = AirDeps & {
  isScheduler(key: string): Promise<boolean>;
  phones(): Promise<Phone[]>;
  /** Notes that this phone is told on [day]. False if it was already. */
  claim(address: string, day: number): Promise<boolean>;
  /** Signs in where messages are sent. Throws when that does not work. */
  connect(): Promise<Send>;
  forget(address: string): Promise<void>;
};

const HOUR = 3_600_000;

/** A bad-air day in the app too (lib/data/steps.dart). */
const BAD_AIR = 35.4;
/** Where the air is always bad, only a day this much worse is news (ADR-0045). */
const WORSE = 1.5;
const DAYS_BEFORE = 7, MIN_DAYS_BEFORE = 4;
/** Hours a day needs before its mean counts, as in the app. */
const MIN_HOURS = 16;
const CIGARETTE = 22;

/** By the sun. No clock is far behind it, and some are three hours ahead, so
 * this is always in the daytime. */
const FROM = 9, TO = 11;
/** How many phones are told at the same time. */
const AT_ONCE = 50;
/** How many users of a cell are tried until one may ask for its air. */
const MAX_PAYERS = 20;

/** One round. The schedule asks for it every hour. */
export async function handle(req: Request, deps: Deps): Promise<Response> {
  const key = req.headers.get("x-alerts-key");
  if (!key || !await deps.isScheduler(key)) {
    return Response.json({ error: "Only for the schedule" }, { status: 401 });
  }
  const cells = new Map<string, { cell: Cell; day: number; phones: Phone[] }>();
  for (const phone of await deps.phones()) {
    // Like Place.cell in the app, so that both share the cache.
    const [lat, lon] = [phone.lat.toFixed(1), phone.lon.toFixed(1)];
    const cell = { id: `${lat},${lon}`, lat: Number(lat), lon: Number(lon) };
    const { day, hour } = sunTime(deps.now(), cell);
    if (hour < FROM || hour > TO) continue;
    if ((phone.toldOn ?? 0) >= day || phone.fullDays.includes(day)) continue;
    const known = cells.get(cell.id);
    if (known) known.phones.push(phone);
    else cells.set(cell.id, { cell, day, phones: [phone] });
  }

  let sent = 0;
  let send: Send | undefined;
  for (const { cell, day, phones } of cells.values()) {
    const air = await airFor(cell, day, phones, deps);
    // The next round tries again.
    if (!air) continue;
    const pm25 = badAir(air, cell, day);
    if (pm25 === null) continue;
    // Before anyone is noted as told, so that the next round can try again.
    const sender = send ??= await deps.connect();
    for (let i = 0; i < phones.length; i += AT_ONCE) {
      const told = await Promise.all(
        phones.slice(i, i + AT_ONCE).map((phone) => tell(phone, day, pm25, sender, deps)),
      );
      sent += told.filter((ok) => ok).length;
    }
  }
  return Response.json({ cells: cells.size, sent });
}

/** The hours around [day], or null when there are none to be had now. */
async function airFor(cell: Cell, day: number, phones: Phone[], deps: Deps): Promise<Hours | null> {
  // One of them pays for the call. Whoever may ask for no more today must not
  // silence the others. But when nobody may, trying them all takes too long.
  const users = [...new Set(phones.map((phone) => phone.user))].slice(0, MAX_PAYERS);
  try {
    for (const user of users) {
      const air = await airOf(cell, day - DAYS_BEFORE - 1, day + 1, user, deps);
      if (air === "over limit") continue;
      return air === "unavailable" ? null : air;
    }
  } catch (e) {
    console.error(`No air for ${cell.id}:`, e instanceof Error ? e.message : "unknown");
  }
  return null;
}

async function tell(
  phone: Phone,
  day: number,
  pm25: number,
  send: Send,
  deps: Deps,
): Promise<boolean> {
  // First, because one alert too few is better than two.
  if (!await deps.claim(phone.address, day)) return false;
  try {
    const result = await send(phone.address, words(phone.place, pm25));
    if (result === "gone") await deps.forget(phone.address);
    return result === "sent";
  } catch (e) {
    // Never the address: whoever has it can reach the phone.
    console.error("An alert was not sent:", e instanceof Error ? e.message : "unknown");
    return false;
  }
}

/** Hours that the sun is ahead of London. */
const ahead = ({ lon }: Cell) => Math.round(lon / 15);

function sunTime(now: number, cell: Cell) {
  const hours = Math.floor(now / HOUR) + ahead(cell);
  const day = Math.floor(hours / 24);
  return { day, hour: hours - day * 24 };
}

/** The mean PM2.5 of [day] if that is worth an alert, or null. */
export function badAir(air: Hours, cell: Cell, day: number): number | null {
  const mean = (d: number) => {
    const known = [];
    for (let h = d * 24; h < (d + 1) * 24; h++) {
      const pm25 = air[h - ahead(cell)];
      if (pm25 !== undefined) known.push(pm25);
    }
    return known.length < MIN_HOURS ? null : average(known);
  };
  const today = mean(day);
  if (today === null || today <= BAD_AIR) return null;
  const before = [];
  for (let d = day - DAYS_BEFORE; d < day; d++) {
    const pm25 = mean(d);
    if (pm25 !== null) before.push(pm25);
  }
  if (before.length < MIN_DAYS_BEFORE) return null;
  return today >= WORSE * average(before) ? today : null;
}

const average = (list: number[]) => list.reduce((sum, n) => sum + n, 0) / list.length;

/** It says which place, because the phone may have left it (ADR-0043). */
function words(place: string, pm25: number): Message {
  const dose = pm25 / CIGARETTE;
  const count = dose < 9.95 ? String(Number(dose.toFixed(1))) : String(Math.round(dose));
  // The app gives the phone's own position no name (lib/services/device_places.dart).
  const named = place !== "Your area";
  return {
    title: `Today’s air${named ? ` in ${place.split(",")[0]}` : ""} is like ${count} cigarettes`,
    body: `${named ? "It" : "Where you last opened FeFu, it"} is much worse than in the last ` +
      "week. An estimate, not medical advice.",
  };
}
