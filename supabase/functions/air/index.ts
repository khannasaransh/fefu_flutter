import { realAir } from "../_shared/air.ts";
import { db } from "../_shared/db.ts";
import { userOf } from "../_shared/user.ts";
import { handle } from "./handler.ts";

const air = realAir(db);

Deno.serve((req) => handle(req, { ...air, userOf }));
