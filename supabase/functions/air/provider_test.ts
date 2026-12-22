import assert from "node:assert/strict";
import { test } from "node:test";
import { openMeteo } from "./open_meteo.ts";

test("turns Open-Meteo's answer into hours since the epoch, skipping gaps", async () => {
  let url = "";
  const provider = openMeteo(async (u) => {
    url = String(u);
    return Response.json({
      hourly: { time: ["2024-10-04T00:00", "2024-10-04T01:00"], pm2_5: [12.5, null] },
    });
  });
  assert.deepEqual(await provider.hourly(28.7, 77.2, 20_000, 20_000), { 480000: 12.5 });
  assert.match(url, /start_date=2024-10-04&end_date=2024-10-04/);
});

test("treats an error status as a failure", async () => {
  const provider = openMeteo(async () => new Response("no", { status: 500 }));
  await assert.rejects(provider.hourly(1, 1, 20_000, 20_000));
});
