// Run: node --test supabase/functions/purchases/handler_test.ts
import assert from "node:assert/strict";
import { test } from "node:test";
import { type Claim, type Deps, type Found, handle, type Purchase } from "./handler.ts";

const DAY = 86_400_000;

/** The server with its table, and the stores with what was paid there. */
function world() {
  const table: Purchase[] = [];
  const paid = new Map<string, Found | "waiting">();
  const w = {
    table, paid, confirmed: [] as string[], checks: 0, now: 100 * DAY, down: false,
    hasKeys: true, limit: 100, confirms: true,
    pay(token: string, more: Partial<Found> = {}) {
      paid.set(token, { token, boughtAt: w.now, refunded: false, confirmed: false, ...more });
    },
    async ask(
      user: string,
      claims: Claim[] = [],
      { held = [], take = false, payingAt }: {
        held?: unknown[]; take?: boolean; payingAt?: string;
      } = {},
    ) {
      const res = await handle(
        new Request("https://x", {
          method: "POST",
          headers: { authorization: `Bearer ${user}` },
          body: JSON.stringify({ claims, held, take, payingAt }),
        }),
        deps,
      );
      return { status: res.status, ...await res.json() };
    },
  };
  const copy = (list: Purchase[]) => list.map((p) => ({ ...p }));
  const deps: Deps = {
    userOf: async (pass) => pass === "nobody" ? null : pass,
    now: () => w.now,
    store: () => !w.hasKeys ? null : {
      async find({ item, token, at }) {
        w.checks++;
        if (w.down) throw new Error("down");
        const found = paid.get(`${item} ${token}`) ?? paid.get(token) ?? null;
        // Like Apple's, where the number alone proves nothing.
        if (at !== undefined && found !== "waiting" && found?.boughtAt !== at) return null;
        return found && found !== "waiting" ? { ...found } : found;
      },
      async confirm(item, token) {
        if (w.down || !w.confirms) throw new Error("down");
        w.confirmed.push(`${item} ${token}`);
      },
    },
    spend: async (_, checks) => (w.limit -= checks) >= 0,
    byToken: async (store, tokens) =>
      copy(table.filter((p) => p.store === store && tokens.includes(p.token))),
    byId: async (ids) => copy(table.filter((p) => ids.includes(p.id))),
    byBuyer: async (buyers) => copy(table.filter((p) => buyers.includes(p.buyer))),
    ofUser: async (user) => copy(table.filter((p) => p.user === user)),
    async add(p) {
      if (!table.some((q) => q.token === p.token)) table.push({ ...p, id: crypto.randomUUID() });
    },
    async change(id, rev, changes) {
      const p = table.find((p) => p.id === id && p.rev === rev);
      if (p) Object.assign(p, changes);
    },
  };
  return w;
}

const claim = (token: string, item = "lung_1"): Claim => ({ store: "google", item, token });
const held = (p: { id: string; rev: number }, more = {}) => ({
  id: p.id, rev: p.rev, replaced: false, spent: false, ...more,
});

test("a payment counts once the store knows it, and the store is told", async () => {
  const w = world();
  w.pay("t1");
  const { status, purchases } = await w.ask("ann", [claim("t1")]);
  assert.equal(status, 200);
  const [{ id, ...rest }] = purchases;
  assert.match(id, /^[0-9a-f-]{36}$/);
  assert.deepEqual(rest, {
    item: "lung_1", state: "active", boughtAt: w.now, replaced: false, spent: false, rev: 1,
  });
  assert.deepEqual(w.confirmed, ["lung_1 t1"]);
  // Again changes nothing and asks nobody.
  assert.deepEqual((await w.ask("ann", [claim("t1")])).purchases, purchases);
  assert.equal(w.confirmed.length, 1);
  assert.equal(w.checks, 1);
});

test("a made-up payment, a waiting one and one given back count for nothing", async () => {
  const w = world();
  w.paid.set("slow", "waiting");
  w.pay("back", { refunded: true });
  const answer = await w.ask("ann", [claim("made up"), claim("slow"), claim("back")]);
  assert.deepEqual(answer.purchases, []);
  assert.equal(answer.waiting, true);
  assert.deepEqual(w.confirmed, []);
  w.pay("slow");
  const later = await w.ask("ann", [claim("slow")]);
  assert.equal(later.purchases.length, 1);
  assert.equal(later.waiting, false);
});

test("when a store cannot be asked, nothing is lost", async () => {
  const w = world();
  w.pay("t1");
  w.down = true;
  assert.equal((await w.ask("ann", [claim("t1")])).status, 502);
  w.down = false;
  assert.equal((await w.ask("ann", [claim("t1")])).purchases.length, 1);
});

test("a payment that could not be confirmed is confirmed the next time", async () => {
  const w = world();
  w.pay("t1");
  await w.ask("ann", [claim("t1")]);
  w.table[0].confirmed = false;
  w.confirmed.length = 0;
  w.down = true;
  assert.equal((await w.ask("ann")).purchases.length, 1);
  assert.equal(w.table[0].confirmed, false);
  w.down = false;
  await w.ask("ann");
  assert.deepEqual(w.confirmed, ["lung_1 t1"]);
  assert.equal(w.table[0].confirmed, true);
});

test("a refund is noticed within a day, and an old payment is not one", async () => {
  const w = world();
  w.pay("t1");
  await w.ask("ann", [claim("t1")]);
  w.pay("t1", { refunded: true });
  assert.equal((await w.ask("ann")).purchases[0].state, "active");
  w.now += DAY;
  assert.equal((await w.ask("ann")).purchases[0].state, "refunded");
  assert.equal((await w.ask("ann", [claim("t1")])).purchases[0].state, "refunded");

  w.pay("t2");
  await w.ask("bob", [claim("t2")]);
  w.paid.delete("t2");
  w.now += DAY;
  assert.equal((await w.ask("bob")).purchases[0].state, "active");
});

test("nobody gets the payment of another account without asking for it", async () => {
  const w = world();
  w.pay("t1");
  const [mine] = (await w.ask("ann", [claim("t1")])).purchases;
  const other = await w.ask("bob", [claim("t1")]);
  assert.deepEqual([other.purchases, other.elsewhere], [[], true]);

  // "Restore purchase".
  const taken = await w.ask("bob", [claim("t1")], { take: true });
  assert.equal(taken.elsewhere, false);
  assert.deepEqual([taken.purchases[0].id, taken.purchases[0].rev], [mine.id, 2]);
  const lost = await w.ask("ann", [], { held: [held(mine)] });
  assert.deepEqual([lost.purchases[0].state, lost.purchases[0].rev], ["moved", 2]);
});

test("whoever only guesses Apple's number gets nothing", async () => {
  const w = world();
  w.pay("7");
  const real: Claim = { store: "apple", item: "lung_1", token: "7", at: w.now };
  assert.deepEqual((await w.ask("ann", [real])).known, ["7"]);
  const checks = w.checks, bad = { ...real, at: 999 };
  const answer = await w.ask("bob", [bad], { take: true });
  assert.deepEqual([answer.purchases, answer.known, answer.elsewhere], [[], [], false]);
  // Guessing uses up the questions of the day.
  assert.equal(w.checks, checks + 1);
  // Also once nobody owns it.
  w.table[0].user = null;
  assert.deepEqual((await w.ask("bob", [bad])).purchases, []);
  assert.equal((await w.ask("bob", [real])).purchases.length, 1);
});

test("a refund is noticed, also when the store no longer takes a confirmation", async () => {
  const w = world();
  w.pay("t1");
  w.confirms = false;
  assert.equal((await w.ask("ann", [claim("t1")])).unfinished, true);
  w.now += 3 * DAY;
  w.pay("t1", { refunded: true });
  const { purchases, unfinished } = await w.ask("ann", [claim("t1")]);
  assert.equal(purchases[0].state, "refunded");
  assert.equal(unfinished, false);
});

test("before someone pays, the store has to answer us", async () => {
  const w = world();
  const about = { payingAt: "google" };
  assert.equal((await w.ask("ann", [], about)).status, 200);
  w.down = true;
  assert.equal((await w.ask("ann", [], about)).status, 502);
  w.hasKeys = false;
  assert.equal((await w.ask("ann", [], about)).status, 503);
  assert.equal((await w.ask("ann", [], { payingAt: "other" })).status, 400);
});

test("a dead lung does not come back, however the app is installed", async () => {
  const w = world();
  w.pay("t1");
  const [p] = (await w.ask("ann", [claim("t1")])).purchases;
  await w.ask("ann", [], { held: [held(p, { replaced: true })] });
  await w.ask("ann", [], { held: [held(p, { spent: true })] });
  // An older phone does not know it yet.
  await w.ask("ann", [], { held: [held(p)] });
  const { purchases } = await w.ask("ann again", [claim("t1")], { take: true });
  assert.deepEqual([purchases[0].replaced, purchases[0].spent], [true, true]);
});

test("one that the store forgot comes back with the others", async () => {
  const w = world();
  const all = ["lung_1", "lung_2", "lung_3", "lung_4"].map((item, i) => {
    w.pay(`t${i}`, { boughtAt: w.now + i });
    return claim(`t${i}`, item);
  });
  await w.ask("ann", all);
  for (const token of ["fifth", "sixth"]) {
    w.pay(token, { boughtAt: w.now + 10 });
    await w.ask("ann", [claim(token, "lung_more")]);
  }
  assert.ok(w.confirmed.includes("lung_more sixth"));
  const { purchases } = await w.ask("new phone", all, { take: true });
  assert.equal(purchases.length, 6);
  assert.deepEqual(purchases.slice(4).map((p: Purchase) => p.item), ["lung_more", "lung_more"]);
});

test("a payment without an account goes to whoever knows it", async () => {
  const w = world();
  w.pay("t1");
  w.pay("t5");
  const [a, b] = (await w.ask("ann", [claim("t1"), claim("t5", "lung_more")])).purchases;
  // Ann deletes her account, for example to sign in with Google.
  for (const p of w.table) p.user = null;
  const { purchases } = await w.ask("ann@google", [], { held: [held(a), held(b)] });
  assert.deepEqual(purchases.map((p: Purchase) => p.rev), [1, 1]);
  for (const p of w.table) p.user = null;
  assert.equal((await w.ask("reinstalled", [claim("t1")])).purchases.length, 2);
});

test("a phone that lost its hidden account keeps its lung", async () => {
  const w = world();
  w.pay("t1");
  const [p] = (await w.ask("ann", [claim("t1")])).purchases;
  const { purchases } = await w.ask("ann's new account", [], { held: [held(p)] });
  assert.equal(purchases[0].state, "active");
  assert.equal(purchases[0].rev, 1);
});

test("refuses strangers, nonsense, too many questions, and work without keys", async () => {
  const w = world();
  assert.equal((await w.ask("nobody")).status, 401);
  for (
    const bad of [
      { ...claim("t"), item: "gold" },
      { ...claim("t"), store: "steam" },
      claim(""),
      // Without its time, a number from Apple proves nothing.
      { ...claim("1"), store: "apple" },
    ]
  ) {
    assert.equal((await w.ask("ann", [bad as Claim])).status, 400);
  }
  assert.equal((await w.ask("ann", [], { held: [{ id: "x", rev: 1 }] })).status, 400);
  assert.equal((await w.ask("ann", Array(21).fill(claim("t")))).status, 400);
  w.limit = 1;
  assert.equal((await w.ask("ann", [claim("a"), claim("b")])).status, 429);
  w.hasKeys = false;
  assert.equal((await w.ask("ann", [claim("a")])).status, 503);
  assert.equal((await w.ask("ann")).status, 200, "without a claim there is nobody to ask");
});
