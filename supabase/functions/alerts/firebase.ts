import type { Send } from "./handler.ts";

/** The parts of a service account's key file that are needed here. */
export type ServiceAccount = { project_id: string; client_email: string; private_key: string };

const GOOGLE = "https://oauth2.googleapis.com/token";
/** After this many seconds a phone that was off is not told any more. */
const TOO_LATE = 4 * 3600;

/** Signs in to Firebase Cloud Messaging, for an hour at most. */
export async function firebase(
  account: ServiceAccount,
  now: () => number = Date.now,
  fetcher: typeof fetch = fetch,
): Promise<Send> {
  const pass = await signIn(account, now, fetcher);
  return async (address, message) => {
    const res = await fetcher(
      `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,
      {
        method: "POST",
        headers: {
          authorization: `Bearer ${pass}`,
          "content-type": "application/json",
        },
        body: JSON.stringify({
          message: {
            fid: address,
            notification: message,
            // The app opens what this type is about.
            data: { type: "air" },
            android: { ttl: `${TOO_LATE}s`, notification: { channel_id: "air" } },
            apns: {
              headers: { "apns-expiration": String(Math.floor(now() / 1000) + TOO_LATE) },
              payload: { aps: { sound: "default" } },
            },
          },
        }),
      },
    );
    if (res.ok) return "sent";
    const text = await res.text();
    if (res.status === 404 && text.includes("UNREGISTERED")) return "gone";
    console.error(`Firebase replied ${res.status}`);
    return "failed";
  };
}

/** Trades the key for a pass that opens Firebase messaging for an hour. */
async function signIn(
  account: ServiceAccount,
  now: () => number,
  fetcher: typeof fetch,
): Promise<string> {
  const seconds = Math.floor(now() / 1000);
  const unsigned = [{ alg: "RS256", typ: "JWT" }, {
    iss: account.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: GOOGLE,
    iat: seconds,
    exp: seconds + 3600,
  }].map((part) => base64url(new TextEncoder().encode(JSON.stringify(part)))).join(".");
  const der = atob(account.private_key.replace(/-----[^-]+-----|\s/g, ""));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    Uint8Array.from(der, (c) => c.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned),
  );
  const res = await fetcher(GOOGLE, {
    method: "POST",
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${unsigned}.${base64url(new Uint8Array(signature))}`,
    }),
  });
  if (!res.ok) throw new Error(`Google gave no pass: ${res.status}`);
  return (await res.json()).access_token;
}

const base64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
