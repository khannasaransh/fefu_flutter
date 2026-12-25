import { signed } from "../_shared/keys.ts";
import type { Store } from "./handler.ts";

const APP = "com.app.fefu";
const REAL = "https://api.storekit.apple.com";
/** Where the payments of test buyers and of Apple's reviewers are. */
const TEST = "https://api.storekit-sandbox.apple.com";

/** A key for the App Store Server API, from App Store Connect. */
export type AppleKey = { issuer: string; id: string; key: string };

/** Asks the App Store about payments.
 * https://developer.apple.com/documentation/appstoreserverapi/get-v1-transactions-_transactionid_ */
export function apple(
  { issuer, id, key }: AppleKey,
  now: () => number = Date.now,
  fetcher: typeof fetch = fetch,
): Store {
  const call = async (host: string, token: string) => {
    const seconds = Math.floor(now() / 1000);
    const pass = await signed({ alg: "ES256", kid: id, typ: "JWT" }, {
      iss: issuer, iat: seconds, exp: seconds + 600, aud: "appstoreconnect-v1", bid: APP,
    }, key);
    return fetcher(`${host}/inApps/v1/transactions/${encodeURIComponent(token)}`, {
      headers: { authorization: `Bearer ${pass}` },
    });
  };
  return {
    async find({ item, token, at }) {
      let res = await call(REAL, token);
      if (res.status === 404) res = await call(TEST, token);
      if ([400, 404].includes(res.status)) return null;
      if (!res.ok) throw new Error(`The App Store replied ${res.status}`);
      // It comes from Apple itself over a safe connection, so its signature
      // adds nothing.
      const [, claims] = (await res.json()).signedTransactionInfo.split(".");
      const p = JSON.parse(atob(claims.replaceAll("-", "+").replaceAll("_", "/")));
      // Apple's numbers follow each other, so someone could try out those of
      // others. Only the buyer's phone also knows the moment.
      if (p.bundleId !== APP || p.productId !== item) return null;
      if (at !== undefined && p.purchaseDate !== at) return null;
      return {
        token: p.originalTransactionId,
        boughtAt: p.purchaseDate,
        refunded: p.revocationDate !== undefined,
        // The phone tells Apple, which has no deadline.
        confirmed: true,
      };
    },
    confirm: async () => {},
  };
}
