import { createClient } from "npm:@supabase/supabase-js@2";

// Supabase gives each function its secret keys by itself; every project has a
// "default" one.
const secretKeys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS")!);

/** May do what only the server may. */
export const db = createClient(Deno.env.get("SUPABASE_URL")!, secretKeys.default);
