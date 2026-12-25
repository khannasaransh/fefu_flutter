import { realAir } from "../_shared/air.ts";
import { db } from "../_shared/db.ts";
import { handle } from "./handler.ts";

const air = realAir(db);

Deno.serve((req) =>
  handle(req, {
    ...air,
    // Supabase's own check before this function also lets the publishable key
    // through, which is no user.
    async userOf(token) {
      const { data } = await db.auth.getClaims(token).catch(() => ({ data: null }));
      return data?.claims.sub ?? null;
    },
  })
);
