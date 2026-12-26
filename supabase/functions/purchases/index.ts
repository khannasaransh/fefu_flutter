import { db } from "../_shared/db.ts";
import { userOf } from "../_shared/user.ts";
import { apple } from "./apple.ts";
import { google } from "./google.ts";
import { type Changes, handle, type Purchase } from "./handler.ts";

// The owner puts these in the dashboard (README.md, Selling). The first is the
// key file of a service account that may only see and confirm payments.
const googleKey = Deno.env.get("GOOGLE_PLAY_SERVICE_ACCOUNT");
const appleKey = {
  issuer: Deno.env.get("APPLE_PURCHASE_ISSUER_ID"),
  id: Deno.env.get("APPLE_PURCHASE_KEY_ID"),
  key: Deno.env.get("APPLE_PURCHASE_KEY"),
};

const columns = (p: Partial<Purchase>) => {
  const { user, boughtAt, checkedAt, ...same } = p;
  return {
    ...same,
    ...(user !== undefined && { user_id: user }),
    ...(boughtAt !== undefined && { bought_at: new Date(boughtAt).toISOString() }),
    ...(checkedAt !== undefined && { checked_at: new Date(checkedAt).toISOString() }),
  };
};

async function rows(column: string, values: string[], store?: string): Promise<Purchase[]> {
  if (values.length === 0) return [];
  let query = db.from("purchases").select().in(column, values);
  if (store) query = query.eq("store", store);
  const { data, error } = await query;
  if (error) throw error;
  return data.map(({ user_id, bought_at, checked_at, ...same }) => ({
    ...same, user: user_id, boughtAt: Date.parse(bought_at), checkedAt: Date.parse(checked_at),
  }));
}

Deno.serve((req) => {
  const { issuer, id, key } = appleKey;
  const stores = {
    google: googleKey ? google(JSON.parse(googleKey)) : null,
    apple: issuer && id && key ? apple({ issuer, id, key }) : null,
  };
  return handle(req, {
    userOf,
    now: Date.now,
    store: (name) => stores[name],
    async spend(user, checks) {
      const { data, error } = await db.rpc("spend_purchase_checks", {
        spender: user, amount: checks,
      });
      if (error) throw error;
      return data;
    },
    byToken: (store, tokens) => rows("token", tokens, store),
    byCode: async (code) => (await rows("code", [code]))[0] ?? null,
    byId: (ids) => rows("id", ids),
    byBuyer: (buyers) => rows("buyer", buyers),
    ofUser: (user) => rows("user_id", [user]),
    async add(purchase) {
      const { error } = await db.from("purchases")
        .upsert(columns(purchase), { onConflict: "store,token", ignoreDuplicates: true });
      if (error) throw error;
    },
    async change(id, rev, changes: Changes) {
      const { error } = await db.from("purchases")
        .update(columns(changes)).eq("id", id).eq("rev", rev);
      if (error) throw error;
    },
    async useGift(gift, user, ownCode) {
      const { data, error } = await db.rpc("use_gift", { gift, receiver: user, own_code: ownCode });
      if (error) throw error;
      return data;
    },
  });
});
