import { realAir } from "../_shared/air.ts";
import { db } from "../_shared/db.ts";
import { firebase } from "./firebase.ts";
import { handle, type Phone } from "./handler.ts";

// The key file of a service account that may only send messages. The owner puts
// it in the dashboard (README.md).
const account = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");

async function call<T>(name: string, args: Record<string, unknown>): Promise<T> {
  const { data, error } = await db.rpc(name, args);
  if (error) throw error;
  return data;
}

Deno.serve((req) => {
  if (!account) {
    console.error("There is no FIREBASE_SERVICE_ACCOUNT, so nobody gets an alert.");
    return Response.json({ error: "Not set up yet" }, { status: 503 });
  }
  return handle(req, {
    ...realAir(db),
    isScheduler: (key) => call<boolean>("is_alerts_key", { given: key }),
    async phones() {
      const phones: Phone[] = [];
      // The API returns at most 1,000 rows per request.
      while (true) {
        const { data, error } = await db.rpc("alert_phones_now")
          .order("address").range(phones.length, phones.length + 999);
        if (error) throw error;
        phones.push(...data.map((p: Record<string, never>): Phone => ({
          address: p.address, user: p.user_id, lat: p.lat, lon: p.lon, place: p.place,
          fullDays: p.full_days, toldOn: p.told_on,
        })));
        if (data.length < 1000) return phones;
      }
    },
    claim: (address, day) => call<boolean>("claim_alert", { phone: address, day }),
    connect: () => firebase(JSON.parse(account)),
    async forget(address) {
      const { error } = await db.from("alert_phones").delete().eq("address", address);
      if (error) throw error;
    },
  });
});
