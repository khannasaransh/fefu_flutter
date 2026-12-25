/** The parts of a Google service account's key file that are needed here. */
export type ServiceAccount = { client_email: string; private_key: string };

const GOOGLE = "https://oauth2.googleapis.com/token";

const base64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");

/** A signed statement (JWT), as Google and Apple want it. [pem] is the text of
 * the key file. */
export async function signed(
  head: { alg: "RS256" | "ES256" } & Record<string, string>,
  claims: Record<string, unknown>,
  pem: string,
): Promise<string> {
  const how = head.alg === "RS256"
    ? { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }
    : { name: "ECDSA", namedCurve: "P-256", hash: "SHA-256" };
  const unsigned = [head, claims]
    .map((part) => base64url(new TextEncoder().encode(JSON.stringify(part)))).join(".");
  const der = atob(pem.replace(/-----[^-]+-----|\s/g, ""));
  const key = await crypto.subtle.importKey(
    "pkcs8", Uint8Array.from(der, (c) => c.charCodeAt(0)), how, false, ["sign"],
  );
  const signature = await crypto.subtle.sign(how, key, new TextEncoder().encode(unsigned));
  return `${unsigned}.${base64url(new Uint8Array(signature))}`;
}

/** Trades the key for a pass that opens [scope] for an hour. */
export async function signIn(
  account: ServiceAccount,
  scope: string,
  now: () => number,
  fetcher: typeof fetch,
): Promise<string> {
  const seconds = Math.floor(now() / 1000);
  const assertion = await signed({ alg: "RS256", typ: "JWT" }, {
    iss: account.client_email,
    scope: `https://www.googleapis.com/auth/${scope}`,
    aud: GOOGLE,
    iat: seconds,
    exp: seconds + 3600,
  }, account.private_key);
  const res = await fetcher(GOOGLE, {
    method: "POST",
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!res.ok) throw new Error(`Google gave no pass: ${res.status}`);
  return (await res.json()).access_token;
}
