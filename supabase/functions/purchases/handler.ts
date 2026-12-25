/** The ids of the items are the same in the stores and in the app
 * (lib/data/purchases.dart). */
const ITEMS = ["lung_1", "lung_2", "lung_3", "lung_4", "lung_more"];
/** The one that can be bought again and again. */
export const MANY = "lung_more";

export type StoreName = "google" | "apple";

/** A payment as the app says it was made. Nothing in it is believed. Apple's
 * come with their time, because their numbers alone can be guessed. */
export type Claim = { store: StoreName; item: string; token: string; at?: number };

/** What a store says about a payment. */
export type Found = {
  /** What the payment is always known by, whatever the app called it. */
  token: string;
  boughtAt: number;
  refunded: boolean;
  /** Whether the store knows that we delivered. Google gives the money back
   * after three days otherwise. */
  confirmed: boolean;
};

export type Store = {
  /** "waiting" while the money is not there yet, and null when the store knows
   * no such payment for this item. Throws when it cannot be asked. */
  find(claim: { item: string; token: string; at?: number }): Promise<Found | "waiting" | null>;
  confirm(item: string, token: string): Promise<void>;
};

/** A payment as we remember it, also after the user's account is gone. */
export type Purchase = {
  id: string;
  store: StoreName;
  token: string;
  item: string;
  /** The same for payments that came from one store account. The store forgets
   * a "lung_more", which is found again through the others. */
  buyer: string;
  /** Whose lung it pays for, or null after that account was deleted. */
  user: string | null;
  boughtAt: number;
  refunded: boolean;
  /** Its lung was replaced for free. */
  replaced: boolean;
  /** Its lung died of a crisis for good. */
  spent: boolean;
  /** Goes up when it moves to another account. */
  rev: number;
  confirmed: boolean;
  checkedAt: number;
};

export type Changes = Partial<
  Pick<Purchase, "user" | "refunded" | "replaced" | "spent" | "rev" | "confirmed" | "checkedAt">
>;

export type Deps = {
  /** The id of the signed-in user, or null for any token that is not a user's. */
  userOf(token: string): Promise<string | null>;
  now: () => number;
  /** Null when its keys are not there yet. */
  store(name: StoreName): Store | null;
  /** Counts questions to the stores. False when the user's daily limit is
   * reached, so that nobody can try out tokens. */
  spend(user: string, checks: number): Promise<boolean>;
  byToken(store: StoreName, tokens: string[]): Promise<Purchase[]>;
  byId(ids: string[]): Promise<Purchase[]>;
  byBuyer(buyers: string[]): Promise<Purchase[]>;
  ofUser(user: string): Promise<Purchase[]>;
  /** Does nothing when another call was faster with the same token. */
  add(purchase: Omit<Purchase, "id">): Promise<void>;
  /** Only while it is still as it was at [rev]. */
  change(id: string, rev: number, changes: Changes): Promise<void>;
};

type Held = { id: string; rev: number; replaced: boolean; spent: boolean };

/** Refunds are looked for about once a day. */
const CHECK_AGAIN = 20 * 3_600_000;
const MOST_CLAIMS = 20, MOST_HELD = 200;
const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;

const headers = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers": "authorization, x-client-info, apikey, content-type",
};
const reply = (status: number, body: unknown) => Response.json(body, { status, headers });

/** Checks what a user says they paid, and tells them all that counts for them
 * (ADR-0052). */
export async function handle(req: Request, deps: Deps): Promise<Response> {
  if (req.method === "OPTIONS") return new Response("ok", { headers });
  const pass = req.headers.get("authorization")?.replace(/^Bearer /i, "");
  const user = pass ? await deps.userOf(pass) : null;
  if (!user) return reply(401, { error: "Not signed in" });
  let body;
  try {
    body = await req.json();
  } catch {
    return reply(400, { error: "Body must be JSON" });
  }
  const { claims, held, take, payingAt } = body ?? {};
  if (
    !Array.isArray(claims) || claims.length > MOST_CLAIMS || !claims.every(isClaim) ||
    !Array.isArray(held) || held.length > MOST_HELD || !held.every(isHeld) ||
    ![undefined, "google", "apple"].includes(payingAt)
  ) {
    return reply(400, { error: "Bad claims" });
  }
  const stores = [...claims.map((c) => c.store), ...(payingAt ? [payingAt] : [])];
  if (stores.some((name) => !deps.store(name))) return reply(503, { error: "Not set up yet" });

  const moved = await checkIn(user, held, deps);
  let settled;
  try {
    settled = await claim(user, claims, take === true, deps);
    // Someone is about to pay. If the store does not answer us, for example
    // because a key is wrong, their lung could not be unlocked.
    if (settled && payingAt) {
      if (!await deps.spend(user, 1)) settled = null;
      else await deps.store(payingAt)!.find({ item: ITEMS[0], token: "1", at: 0 });
    }
  } catch (e) {
    // Never a token: whoever has it could claim the payment.
    console.error("A store could not be asked:", e instanceof Error ? e.message : "unknown");
    return reply(502, { error: "The store is unavailable" });
  }
  if (!settled) return reply(429, { error: "Too many requests today" });
  const mine = await deps.ofUser(user);
  await Promise.all(mine.map((purchase) => lookAfter(purchase, deps)));
  return reply(200, {
    ...settled,
    unfinished: mine.some((p) => !p.refunded && !p.confirmed),
    purchases: [
      ...mine.map((p) => answer(p, p.refunded ? "refunded" : "active")),
      ...moved.map((p) => answer(p, "moved")),
    ].sort((a, b) => a.boughtAt - b.boughtAt),
  });
}

const isText = (value: unknown, most: number) =>
  typeof value === "string" && value.length > 0 && value.length <= most;

const isClaim = (c: Claim) =>
  (c?.store === "google" || c?.store === "apple") && ITEMS.includes(c.item) &&
  isText(c.token, 2000) && (c.store === "google" || Number.isSafeInteger(c.at));

const isHeld = (h: Held) =>
  typeof h?.id === "string" && UUID.test(h.id) && Number.isSafeInteger(h.rev) &&
  typeof h.replaced === "boolean" && typeof h.spent === "boolean";

const answer = (p: Purchase, state: string) => ({
  id: p.id, item: p.item, state, boughtAt: p.boughtAt, replaced: p.replaced, spent: p.spent,
  rev: p.rev,
});

/** Learns what became of the lungs of these payments. Gives those that count
 * for someone else by now. */
async function checkIn(user: string, held: Held[], deps: Deps): Promise<Purchase[]> {
  if (held.length === 0) return [];
  const known = new Map((await deps.byId(held.map((h) => h.id))).map((p) => [p.id, p]));
  const moved = [];
  for (const { id, rev, replaced, spent } of held) {
    const p = known.get(id);
    if (!p) continue;
    // The phone lost its hidden account, or it signed in with Google. Nobody
    // took the payment since, and only its own records name it.
    const isTheirs = p.user === user || p.user === null || p.rev === rev;
    if (!isTheirs) {
      moved.push(p);
      continue;
    }
    const changes: Changes = {
      ...(p.user !== user && { user }),
      // What happened to a lung is never taken back.
      ...(replaced && !p.replaced && { replaced }),
      ...(spent && !p.spent && { spent }),
    };
    if (Object.keys(changes).length > 0) await deps.change(p.id, p.rev, changes);
  }
  return moved;
}

/** Null when the user asked for too many today. */
async function claim(
  user: string,
  claims: Claim[],
  take: boolean,
  deps: Deps,
): Promise<{ elsewhere: boolean; waiting: boolean; known: string[] } | null> {
  const result = { elsewhere: false, waiting: false, known: [] as string[] };
  for (const name of new Set(claims.map((c) => c.store))) {
    const store = deps.store(name)!;
    const here = claims.filter((c) => c.store === name);
    const kept = await deps.byToken(name, here.map((c) => c.token));
    // The store proved these before. The proof has to be the same again, or
    // Apple's numbers, which can be guessed, would give away what others paid.
    const known = here.filter((c) =>
      kept.some((p) =>
        p.token === c.token && p.item === c.item && (name === "google" || p.boughtAt === c.at)
      )
    );
    const unknown = here.filter((c) => !known.includes(c));
    const tokens = known.map((c) => c.token);
    result.known.push(...tokens);
    if (unknown.length > 0 && !await deps.spend(user, unknown.length)) return null;
    const fresh = [];
    for (const c of unknown) {
      const found = await store.find(c);
      if (found === "waiting") result.waiting = true;
      else if (found) {
        fresh.push({ item: c.item, found });
        tokens.push(found.token);
        result.known.push(c.token);
      }
    }

    let rows = await deps.byToken(name, tokens);
    const added = fresh.filter(({ found }) =>
      !found.refunded && !rows.some((p) => p.token === found.token)
    );
    if (added.length > 0) {
      const buyer = rows[0]?.buyer ??
        (await deps.ofUser(user)).find((p) => p.store === name)?.buyer ?? crypto.randomUUID();
      for (const { item, found } of added) {
        const { token, boughtAt, confirmed } = found;
        await deps.add({
          store: name, token, item, buyer, user, boughtAt, refunded: false, replaced: false,
          spent: false, rev: 1, confirmed, checkedAt: deps.now(),
        });
      }
      rows = await deps.byToken(name, tokens);
    }

    // All that the same store account paid for, also what the store forgot.
    const all = rows.length === 0 ? [] : await deps.byBuyer([...new Set(rows.map((p) => p.buyer))]);
    for (const p of all) {
      if (p.user === user) continue;
      if (p.user === null) await deps.change(p.id, p.rev, { user });
      else if (take) await deps.change(p.id, p.rev, { user, rev: p.rev + 1 });
      else if (!p.refunded) result.elsewhere = true;
    }
  }
  return result;
}

/** Tells the store that the payment arrived, and asks it whether the money was
 * given back since. If either fails, the next time tries again. */
async function lookAfter(p: Purchase, deps: Deps): Promise<void> {
  const store = deps.store(p.store);
  if (!store || p.refunded) return;
  const changes: Changes = {};
  // One can fail for good, for example confirming after the money went back.
  const attempt = async (what: () => Promise<void>) => {
    try {
      await what();
    } catch (e) {
      console.error("A payment was not looked after:", e instanceof Error ? e.message : "unknown");
    }
  };
  if (!p.confirmed) {
    await attempt(async () => {
      await store.confirm(p.item, p.token);
      changes.confirmed = true;
    });
  }
  if (deps.now() - p.checkedAt >= CHECK_AGAIN) {
    await attempt(async () => {
      const found = await store.find({ item: p.item, token: p.token });
      changes.checkedAt = deps.now();
      // Stores forget old payments, which says nothing.
      if (found && found !== "waiting" && found.refunded) changes.refunded = true;
    });
  }
  if (Object.keys(changes).length === 0) return;
  await deps.change(p.id, p.rev, changes);
  Object.assign(p, changes);
}
