import { createClient } from "npm:@supabase/supabase-js@2";
import { type AirCache, handle } from "./handler.ts";
import { openMeteo } from "./open_meteo.ts";

// Supabase gives the function its secret keys by itself; every project has a
// "default" one.
const secretKeys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS")!);
const db = createClient(Deno.env.get("SUPABASE_URL")!, secretKeys.default);

const cache: AirCache = {
  async coverage(cell) {
    const { data, error } = await db.from("air_cells").select().eq("cell", cell).maybeSingle();
    if (error) throw error;
    return data && { fetchedAt: Date.parse(data.fetched_at), fromDay: data.from_day, toDay: data.to_day };
  },
  async read(cell, fromHour, toHour) {
    const hours: Record<number, number> = {};
    // The API returns at most 1,000 rows per request.
    for (let from = fromHour; from <= toHour; from += 1000) {
      const { data, error } = await db.from("air_hours").select("hour, pm25").eq("cell", cell)
        .gte("hour", from).lte("hour", Math.min(toHour, from + 999));
      if (error) throw error;
      for (const r of data) hours[r.hour] = r.pm25;
    }
    return hours;
  },
  async write(cell, hours, c) {
    const rows = Object.entries(hours).map(([hour, pm25]) => ({ cell, hour: Number(hour), pm25 }));
    const saved = await db.from("air_hours").upsert(rows);
    if (saved.error) throw saved.error;
    const marked = await db.from("air_cells").upsert({
      cell, fetched_at: new Date(c.fetchedAt).toISOString(), from_day: c.fromDay, to_day: c.toDay,
    });
    if (marked.error) throw marked.error;
  },
};

Deno.serve((req) =>
  handle(req, {
    cache,
    provider: openMeteo(),
    now: Date.now,
    // Supabase's own check before this function also lets the publishable key
    // through, which is no user.
    async userOf(token) {
      const { data } = await db.auth.getClaims(token).catch(() => ({ data: null }));
      return data?.claims.sub ?? null;
    },
    async spend(user, calls) {
      const { data, error } = await db.rpc("spend_air_calls", { spender: user, amount: calls });
      if (error) throw error;
      return data;
    },
  })
);
