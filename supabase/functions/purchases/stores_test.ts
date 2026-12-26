// Run: node --test supabase/functions/purchases/stores_test.ts
import assert from "node:assert/strict";
import { generateKeyPairSync, verify } from "node:crypto";
import { test } from "node:test";
import { apple } from "./apple.ts";
import { google } from "./google.ts";

const pem = (key: { export(how: object): string | Buffer }) =>
  key.export({ type: "pkcs8", format: "pem" }).toString();
const decode = (part: string) => JSON.parse(Buffer.from(part, "base64url").toString());
const NOW = 1_700_000_000_000;

/** A store that gives these answers, one after the other. */
function store(...answers: [number, unknown?][]) {
  const asked: { url: string; init: RequestInit }[] = [];
  const fetcher = (async (url: string, init: RequestInit) => {
    if (url === "https://oauth2.googleapis.com/token") return Response.json({ access_token: "pass" });
    asked.push({ url, init });
    const [status, body] = answers.shift()!;
    return Response.json(body ?? {}, { status });
  }) as typeof fetch;
  return { asked, fetcher };
}

const googleKeys = generateKeyPairSync("rsa", { modulusLength: 2048 });
const account = { client_email: "shop@x.iam", private_key: pem(googleKeys.privateKey) };
const play = (...answers: [number, unknown?][]) => {
  const { asked, fetcher } = store(...answers);
  return { asked, store: google(account, () => NOW, fetcher) };
};
const TOKENS = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications/" +
  "com.app.fefu/purchases/products";

test("Google Play says whether a payment is real, slow or given back", async () => {
  const found = async (body: object) =>
    play([200, { purchaseTimeMillis: "5", ...body }]).store.find({ item: "lung_1", token: "a/b" });
  assert.deepEqual(await found({ purchaseState: 0, acknowledgementState: 0 }), {
    token: "a/b", boughtAt: 5, refunded: false, confirmed: false,
  });
  assert.deepEqual(await found({ acknowledgementState: 1 }), {
    token: "a/b", boughtAt: 5, refunded: false, confirmed: true,
  });
  assert.equal(await found({ purchaseState: 2 }), "waiting");
  const back = await found({ purchaseState: 1 });
  assert.ok(back && back !== "waiting" && back.refunded);

  const { asked, store } = play([404], [400], [500]);
  assert.equal(await store.find({ item: "lung_1", token: "a/b" }), null);
  assert.equal(asked[0].url, `${TOKENS}/lung_1/tokens/a%2Fb`);
  assert.equal(new Headers(asked[0].init.headers).get("authorization"), "Bearer pass");
  assert.equal(await store.find({ item: "lung_1", token: "x" }), null);
  await assert.rejects(store.find({ item: "lung_1", token: "x" }));
});

test("Google Play is told that a payment arrived, and may sell the last item again", async () => {
  const { asked, store } = play([200], [200], [200], [500]);
  await store.confirm("lung_2", "t");
  await store.confirm("lung_more", "t");
  await store.confirm("lung_gift", "t");
  assert.deepEqual(asked.map((a) => [a.init.method, a.url]), [
    ["POST", `${TOKENS}/lung_2/tokens/t:acknowledge`],
    ["POST", `${TOKENS}/lung_more/tokens/t:consume`],
    ["POST", `${TOKENS}/lung_gift/tokens/t:consume`],
  ]);
  await assert.rejects(store.confirm("lung_2", "t"));
});

const appleKeys = generateKeyPairSync("ec", { namedCurve: "P-256" });
const shop = (...answers: [number, unknown?][]) => {
  const { asked, fetcher } = store(...answers);
  const key = { issuer: "me", id: "K1", key: pem(appleKeys.privateKey) };
  return { asked, store: apple(key, () => NOW, fetcher) };
};
const transaction = (more: object = {}) => ({
  signedTransactionInfo: ["", JSON.stringify({
    transactionId: "20", originalTransactionId: "10", productId: "lung_1",
    bundleId: "com.app.fefu", purchaseDate: 5, ...more,
  }), ""].map((part) => Buffer.from(part).toString("base64url")).join("."),
});

test("the App Store is asked with our key, and then the one for tests", async () => {
  const { asked, store } = shop([404], [200, transaction()]);
  assert.deepEqual(await store.find({ item: "lung_1", token: "20", at: 5 }), {
    token: "10", boughtAt: 5, refunded: false, confirmed: true,
  });
  assert.deepEqual(asked.map((a) => a.url), [
    "https://api.storekit.apple.com/inApps/v1/transactions/20",
    "https://api.storekit-sandbox.apple.com/inApps/v1/transactions/20",
  ]);
  const pass = new Headers(asked[0].init.headers).get("authorization")!.replace("Bearer ", "");
  const [head, claims, signature] = pass.split(".");
  assert.deepEqual(decode(head), { alg: "ES256", kid: "K1", typ: "JWT" });
  assert.deepEqual(decode(claims), {
    iss: "me", iat: 1_700_000_000, exp: 1_700_000_600, aud: "appstoreconnect-v1",
    bid: "com.app.fefu",
  });
  assert.ok(verify(
    "sha256", Buffer.from(`${head}.${claims}`),
    { key: appleKeys.publicKey, dsaEncoding: "ieee-p1363" }, Buffer.from(signature, "base64url"),
  ));
});

test("a payment in the App Store has to match in everything", async () => {
  const found = (body: object, at?: number) =>
    shop([200, transaction(body)]).store.find({ item: "lung_1", token: "20", at });
  const back = await found({ revocationDate: 7 });
  assert.ok(back && back !== "waiting" && back.refunded);
  assert.equal(await found({}, 6), null, "guessed");
  assert.equal(await found({ productId: "lung_2" }, 5), null);
  assert.equal(await found({ bundleId: "another.app" }, 5), null);
  assert.equal(await shop([404], [404]).store.find({ item: "lung_1", token: "9" }), null);
  await assert.rejects(shop([500]).store.find({ item: "lung_1", token: "9" }));
});
