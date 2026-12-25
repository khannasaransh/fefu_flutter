// Run: node --test supabase/functions/alerts/handler_test.ts
import assert from "node:assert/strict";
import { beforeEach, test } from "node:test";
import { type Hours } from "../air/handler.ts";
import { type Deps, handle, type Phone, type Sent } from "./handler.ts";

const DAY = 20_000; // 2024-10-04
/** 9:30 in Delhi by the sun, which its longitude puts 5 hours before London. */
const morning = (DAY * 24 + 4.5) * 3_600_000;

let now: number;
/** PM2.5 on each day where the phone is; 40 on days that are not named. */
let level: Record<number, number>;
let phones: Phone[];
let messages: { address: string; title: string; body: string }[];
let answer: Sent;
let forgotten: string[];
let providerCalls: number;
let providerDown: boolean;
let spent: string[];
let overLimit: string[];
let googleDown: boolean;

/** The day by the sun at this longitude, which the test's air changes with. */
const dayAt = (lon: number, hour: number) => Math.floor((hour + Math.round(lon / 15)) / 24);

const deps: Deps = {
  cache: { coverage: async () => null, read: async () => ({}), write: async () => {} },
  provider: {
    hourly: async (_lat, lon, fromDay, toDay) => {
      providerCalls++;
      if (providerDown) throw new Error("down");
      const hours: Hours = {};
      for (let h = fromDay * 24; h < (toDay + 1) * 24; h++) hours[h] = level[dayAt(lon, h)] ?? 40;
      return hours;
    },
    search: async () => [],
  },
  now: () => now,
  spend: async (user) => {
    spent.push(user);
    return !overLimit.includes(user);
  },
  isScheduler: async (key) => key === "the key",
  phones: async () => phones,
  claim: async (address, day) => {
    const phone = phones.find((p) => p.address === address)!;
    if ((phone.toldOn ?? 0) >= day) return false;
    phone.toldOn = day;
    return true;
  },
  connect: async () => {
    if (googleDown) throw new Error("down");
    return async (address, message) => {
      messages.push({ address, ...message });
      return answer;
    };
  },
  forget: async (address) => {
    forgotten.push(address);
  },
};

const phone = (over: Partial<Phone> = {}): Phone => ({
  address: "ann's phone", user: "ann", lat: 28.65, lon: 77.23, place: "Delhi, India",
  fullDays: [], toldOn: null, ...over,
});
const run = (key = "the key") =>
  handle(new Request("http://x/alerts", { method: "POST", headers: { "x-alerts-key": key } }), deps);

beforeEach(() => {
  now = morning;
  level = { [DAY]: 132 };
  phones = [phone()];
  messages = [];
  answer = "sent";
  forgotten = [];
  providerCalls = 0;
  providerDown = googleDown = false;
  overLimit = [];
  spent = [];
});

test("a day that is far worse than the week before is told, with the place", async () => {
  assert.equal((await run()).status, 200);
  assert.equal(messages.length, 1);
  assert.equal(messages[0].address, "ann's phone");
  assert.equal(messages[0].title, "Today’s air in Delhi is like 6 cigarettes");
});

test("a place without a name is where the app was last opened", async () => {
  // What the app calls the position of the phone.
  phones = [phone({ place: "Your area" })];
  await run();
  assert.equal(messages[0].title, "Today’s air is like 6 cigarettes");
  assert.equal(
    messages[0].body,
    "Where you last opened FeFu, it is much worse than in the last week. An estimate, not " +
      "medical advice.",
  );
});

test("only the schedule can start it", async () => {
  assert.equal((await run("a guess")).status, 401);
  assert.equal((await handle(new Request("http://x/alerts"), deps)).status, 401);
  assert.equal(providerCalls, 0);
});

test("a bad day like all the others is not told", async () => {
  level = {};
  for (let d = DAY - 10; d <= DAY; d++) level[d] = 132;
  await run();
  assert.equal(messages.length, 0);
});

test("half more than the week before is enough, a little less is not", async () => {
  level = { [DAY]: 60 };
  await run();
  assert.equal(messages.length, 1);
  phones = [phone()];
  level = { [DAY]: 59 };
  await run();
  assert.equal(messages.length, 1);
});

test("air that is not bad is not told, however clean it was before", async () => {
  level = {};
  for (let d = DAY - 10; d < DAY; d++) level[d] = 5;
  level[DAY] = 35;
  await run();
  assert.equal(messages.length, 0);
  level[DAY] = 36;
  await run();
  assert.equal(messages[0].title, "Today’s air in Delhi is like 1.6 cigarettes");
});

test("a smog that stays is told for four days and then no more", async () => {
  for (let d = DAY; d < DAY + 14; d++) level[d] = 132;
  const told = [];
  for (let day = 0; day < 14; day++) {
    now = morning + day * 24 * 3_600_000;
    messages = [];
    await run();
    if (messages.length > 0) told.push(day);
  }
  assert.deepEqual(told, [0, 1, 2, 3]);
});

test("comes once a day, however often the schedule runs", async () => {
  for (const hours of [0, 1, 1.4]) {
    now = morning + hours * 3_600_000;
    await run();
  }
  assert.equal(messages.length, 1);
});

test("comes in the morning where the user is, never at night", async () => {
  const told = [];
  for (let h = 0; h < 24; h++) {
    now = (DAY * 24 + h) * 3_600_000;
    for (const lon of [77.23, -118.2, 151.2]) {
      phones = [phone({ lon })];
      level = { [dayAt(lon, DAY * 24 + h)]: 132 };
      messages = [];
      await run();
      if (messages.length > 0) told.push([lon, ((h + Math.round(lon / 15)) % 24 + 24) % 24]);
    }
  }
  assert.deepEqual(
    told.sort((a, b) => a[0] - b[0] || a[1] - b[1]),
    [-118.2, 77.23, 151.2].flatMap((lon) => [9, 10, 11].map((hour) => [lon, hour])),
  );
});

test("a day that the phone has already filled is left alone", async () => {
  phones = [phone({ fullDays: [DAY] })];
  await run();
  assert.equal(messages.length, 0);
  phones = [phone({ fullDays: [DAY + 1] })];
  await run();
  assert.equal(messages.length, 1);
});

test("phones in one grid cell share the air, and one user pays for the call", async () => {
  phones = [phone(), phone({ address: "bob's phone", user: "bob", lat: 28.61, lon: 77.18 })];
  await run();
  assert.equal(messages.length, 2);
  assert.equal(providerCalls, 1);
  assert.deepEqual(spent, ["ann"]);
});

test("a user who may ask for no more air does not silence the cell", async () => {
  overLimit = ["ann"];
  phones = [phone(), phone({ address: "ann's tablet" }), phone({ address: "bob's phone", user: "bob" })];
  await run();
  assert.equal(messages.length, 3);
  assert.deepEqual(spent, ["ann", "bob"]);
});

test("an address that is gone is forgotten, one that only failed is kept", async () => {
  answer = "failed";
  await run();
  assert.deepEqual(forgotten, []);
  phones = [phone()];
  answer = "gone";
  await run();
  assert.deepEqual(forgotten, ["ann's phone"]);
});

test("without air nothing is told, and it is tried again an hour later", async () => {
  providerDown = true;
  await run();
  overLimit = ["ann"];
  await run();
  assert.equal(messages.length, 0);
  providerDown = false;
  overLimit = [];
  await run();
  assert.equal(messages.length, 1);
});

test("while Google is down nobody is noted as told", async () => {
  googleDown = true;
  await assert.rejects(run());
  assert.equal(phones[0].toldOn, null);
  googleDown = false;
  await run();
  assert.equal(messages.length, 1);
});

test("one cell without air does not stop the others", async () => {
  const hourly = deps.provider.hourly;
  deps.provider.hourly = (lat, ...rest) =>
    lat < 20 ? Promise.reject(new Error("down")) : hourly(lat, ...rest);
  phones = [phone({ address: "goa", lat: 15.3, lon: 74.1 }), phone()];
  await run();
  deps.provider.hourly = hourly;
  assert.deepEqual(messages.map((m) => m.address), ["ann's phone"]);
});

test("neither does one whose air cannot be read", async () => {
  const read = deps.cache.read;
  deps.cache.read = async (cell, ...rest) => {
    if (cell.startsWith("15.3")) throw new Error("the database stumbles");
    return read(cell, ...rest);
  };
  phones = [phone({ address: "goa", lat: 15.3, lon: 74.1 }), phone()];
  await run();
  deps.cache.read = read;
  assert.deepEqual(messages.map((m) => m.address), ["ann's phone"]);
});

test("too few days to compare with means no alert", async () => {
  const hourly = deps.provider.hourly;
  deps.provider.hourly = async (...args) => {
    const hours = await hourly(...args);
    for (const h of Object.keys(hours)) if (Number(h) < (DAY - 3) * 24) delete hours[Number(h)];
    return hours;
  };
  await run();
  deps.provider.hourly = hourly;
  assert.equal(messages.length, 0);
});
