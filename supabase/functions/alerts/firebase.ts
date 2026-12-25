import { type ServiceAccount, signIn } from "../_shared/keys.ts";
import type { Send } from "./handler.ts";

/** After this many seconds a phone that was off is not told any more. */
const TOO_LATE = 4 * 3600;

/** Signs in to Firebase Cloud Messaging, for an hour at most. */
export async function firebase(
  account: ServiceAccount & { project_id: string },
  now: () => number = Date.now,
  fetcher: typeof fetch = fetch,
): Promise<Send> {
  const pass = await signIn(account, "firebase.messaging", now, fetcher);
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
