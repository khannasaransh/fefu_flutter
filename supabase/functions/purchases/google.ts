import { type ServiceAccount, signIn } from "../_shared/keys.ts";
import { MANY, type Store } from "./handler.ts";

const APP = "com.app.fefu";

/** Asks Google Play about payments.
 * https://developers.google.com/android-publisher/api-ref/rest/v3/purchases.products */
export function google(
  account: ServiceAccount,
  now: () => number = Date.now,
  fetcher: typeof fetch = fetch,
): Store {
  let pass: Promise<string> | undefined;
  const call = async (item: string, token: string, action = "") => {
    pass ??= signIn(account, "androidpublisher", now, fetcher);
    return fetcher(
      "https://androidpublisher.googleapis.com/androidpublisher/v3/applications/" +
        `${APP}/purchases/products/${item}/tokens/${encodeURIComponent(token)}${action}`,
      { method: action ? "POST" : "GET", headers: { authorization: `Bearer ${await pass}` } },
    );
  };
  return {
    async find({ item, token }) {
      const res = await call(item, token);
      // Not a token of this item, or one that Google has forgotten.
      if ([400, 404, 410].includes(res.status)) return null;
      if (!res.ok) throw new Error(`Google Play replied ${res.status}`);
      const p = await res.json();
      // Google leaves out a zero in some of its answers.
      const state = p.purchaseState ?? 0;
      if (state === 2) return "waiting";
      return {
        token,
        boughtAt: Number(p.purchaseTimeMillis),
        refunded: state === 1,
        confirmed: (MANY.includes(item) ? p.consumptionState : p.acknowledgementState) === 1,
      };
    },
    async confirm(item, token) {
      // Using it up also says that it arrived, and lets it be bought again.
      const res = await call(item, token, MANY.includes(item) ? ":consume" : ":acknowledge");
      if (!res.ok) throw new Error(`Google Play replied ${res.status} to a confirmation`);
    },
  };
}
