// Run: node --test supabase/functions/alerts/firebase_test.ts
import assert from "node:assert/strict";
import { generateKeyPairSync, verify } from "node:crypto";
import { test } from "node:test";
import { firebase } from "./firebase.ts";

const { publicKey, privateKey } = generateKeyPairSync("rsa", { modulusLength: 2048 });
const account = {
  project_id: "a-project",
  client_email: "alerts@a-project.iam.gserviceaccount.com",
  private_key: privateKey.export({ type: "pkcs8", format: "pem" }).toString(),
};
const message = { title: "Bad air", body: "Really" };

/** Google, which gives a pass and then says this about every message. */
function google(status: number, body: unknown = {}) {
  const asked: { url: string; init: RequestInit }[] = [];
  const fetcher = (async (url: string, init: RequestInit) => {
    asked.push({ url, init });
    return url === "https://oauth2.googleapis.com/token"
      ? Response.json({ access_token: "a pass" })
      : Response.json(body, { status });
  }) as typeof fetch;
  return { asked, fetcher };
}

test("signs in as the service account and sends the message", async () => {
  const { asked, fetcher } = google(200);
  const send = await firebase(account, () => 1_700_000_000_000, fetcher);
  assert.equal(await send("ann's phone", message), "sent");
  assert.equal(await send("bob's phone", message), "sent");
  assert.equal(asked.length, 3, "one pass is enough for all");

  const assertion = (asked[0].init.body as URLSearchParams).get("assertion")!;
  const [head, claims, signature] = assertion.split(".");
  assert.ok(verify(
    "sha256", Buffer.from(`${head}.${claims}`), publicKey, Buffer.from(signature, "base64url"),
  ));
  assert.deepEqual(JSON.parse(Buffer.from(claims, "base64url").toString()), {
    iss: account.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: 1_700_000_000,
    exp: 1_700_003_600,
  });

  assert.equal(asked[1].url, "https://fcm.googleapis.com/v1/projects/a-project/messages:send");
  assert.equal(new Headers(asked[1].init.headers).get("authorization"), "Bearer a pass");
  const sent = JSON.parse(asked[1].init.body as string).message;
  assert.equal(sent.fid, "ann's phone");
  assert.deepEqual(sent.notification, message);
  assert.deepEqual(sent.data, { type: "air" });
  assert.equal(sent.android.notification.channel_id, "air");
  // Not in the evening, for a phone that was switched off.
  assert.equal(sent.android.ttl, "14400s");
  assert.equal(sent.apns.headers["apns-expiration"], "1700014400");
});

test("knows an address that is gone from one that only failed", async () => {
  const says = async (status: number, body?: unknown) =>
    (await firebase(account, Date.now, google(status, body).fetcher))("x", message);
  const unregistered = { error: { details: [{ errorCode: "UNREGISTERED" }] } };
  assert.equal(await says(404, unregistered), "gone");
  assert.equal(await says(404, { error: { message: "no such project" } }), "failed");
  assert.equal(await says(400), "failed");
  assert.equal(await says(503), "failed");
});

test("without a pass from Google there is nothing to send with", async () => {
  const refuse = (async () => Response.json({}, { status: 400 })) as typeof fetch;
  await assert.rejects(firebase(account, Date.now, refuse));
});
