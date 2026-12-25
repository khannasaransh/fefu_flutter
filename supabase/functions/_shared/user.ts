import { db } from "./db.ts";

/** The id of the user whose pass this is, or null. Supabase's own check before
 * a function also lets the publishable key through, which is no user. */
export async function userOf(pass: string): Promise<string | null> {
  const { data } = await db.auth.getClaims(pass).catch(() => ({ data: null }));
  return data?.claims.sub ?? null;
}
