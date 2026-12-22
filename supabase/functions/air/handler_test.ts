// Run: node --test supabase/functions/air/handler_test.ts
import assert from "node:assert/strict";
import { beforeEach, test } from "node:test";
import { type AirCache, type Coverage, handle, type Provider } from "./handler.ts";

const DAY = 20_000; // 2024-10-04
const noon = (DAY * 24 + 12) * 3_600_000;

let now: number;
let hours: Map<string, number>;
let coverage: Map<string, Coverage>;
let calls: { lat: number; lon: number; fromDay: number; toDay: number }[];
let providerDown: boolean;

const cache: AirCache = {
  coverage: async (cell) => coverage.get(cell) ?? null,
  read: async (cell, from, to) => {
    const result: Record<number, number> = {};
    for (let h = from; h <= to; h++) {
      const pm = hours.get(`${cell}|${h}`);
      if (pm !== undefined) result[h] = pm;
    }
    return result;
  },
  write: async (cell, data, c) => {
    for (const [h, pm] of Object.entries(data)) hours.set(`${cell}|${h}`, pm);
    coverage.set(cell, c);
  },
};
const provider: Provider = {
  hourly: async (lat, lon, fromDay, toDay) => {
    calls.push({ lat, lon, fromDay, toDay });
    if (providerDown) throw new Error("down");
    const result: Record<number, number> = {};
    for (let h = fromDay * 24; h < (toDay + 1) * 24; h++) result[h] = 50;
    return result;
  },
  search: async (q) => [{ label: q, lat: 28.7, lon: 77.2, country: "IN" }],
};

const post = (body: unknown) =>
  handle(
    new Request("http://x/air", { method: "POST", body: JSON.stringify(body) }),
    { cache, provider, now: () => now },
  );
const ask = (over = {}) =>
  post({ action: "hourly", cell: "28.7,77.2", fromDay: DAY - 1, toDay: DAY, ...over });

beforeEach(() => {
  now = noon;
  hours = new Map();
  coverage = new Map();
  calls = [];
  providerDown = false;
});

test("returns hourly PM2.5 for a grid cell", async () => {
  const res = await ask();
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(Object.keys(body.hours).length, 48);
  assert.equal(body.hours[DAY * 24], 50);
  assert.deepEqual(calls, [{ lat: 28.7, lon: 77.2, fromDay: DAY - 1, toDay: DAY }]);
});

test("a second user in the same cell is served from the cache", async () => {
  await ask();
  now += 2 * 3_600_000;
  const body = await (await ask()).json();
  assert.equal(Object.keys(body.hours).length, 48);
  assert.equal(calls.length, 1);
});

test("the forecast is refreshed after three hours", async () => {
  await ask();
  now += 3 * 3_600_000;
  await ask();
  assert.equal(calls.length, 2);
});

test("asking further back fetches the older days", async () => {
  await ask();
  await ask({ fromDay: DAY - 30 });
  assert.equal(calls.length, 2);
  assert.equal(calls[1].fromDay, DAY - 30);
});

test("days long past are never fetched twice", async () => {
  await ask({ fromDay: DAY - 9, toDay: DAY - 5 });
  now += 48 * 3_600_000;
  await ask({ fromDay: DAY - 9, toDay: DAY - 5 });
  assert.equal(calls.length, 1);
});

test("a provider failure falls back to a complete cache", async () => {
  await ask();
  now += 5 * 3_600_000;
  providerDown = true;
  assert.equal((await ask()).status, 200);
});

test("a provider failure with days missing is an error, so the app retries", async () => {
  providerDown = true;
  assert.equal((await ask()).status, 502);
});

test("bad requests are refused without calling the provider", async () => {
  const bad = [
    { cell: "abc" },
    { cell: "99.0,10.0" },
    { cell: "28.71,77.23" },
    { fromDay: DAY + 1, toDay: DAY },
    { fromDay: DAY - 200 },
    { toDay: DAY + 30 },
    { fromDay: "1" },
    { action: "drop" },
  ];
  for (const b of bad) assert.equal((await ask(b)).status, 400, JSON.stringify(b));
  const broken = new Request("http://x/air", { method: "POST", body: "{" });
  assert.equal((await handle(broken, { cache, provider, now: () => now })).status, 400);
  assert.equal(calls.length, 0);
});

test("finds cities by name", async () => {
  const res = await post({ action: "search", query: "Delhi" });
  assert.deepEqual((await res.json()).places, [
    { label: "Delhi", lat: 28.7, lon: 77.2, country: "IN" },
  ]);
  assert.equal((await post({ action: "search", query: "x" })).status, 400);
});

test("browsers are allowed to call it", async () => {
  const pre = await handle(new Request("http://x/air", { method: "OPTIONS" }), {
    cache, provider, now: () => now,
  });
  assert.equal(pre.status, 200);
  assert.equal(pre.headers.get("access-control-allow-origin"), "*");
  assert.equal((await ask()).headers.get("access-control-allow-origin"), "*");
});
