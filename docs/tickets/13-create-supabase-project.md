# 13: Create the Supabase project

**What to build:** The app needs a real Supabase project before it can show real air or back up the lung. Only the owner can make the account and accept the terms.

**Blocked by:** None (can start immediately)

**Status:** done (2026-12-24, not committed)

**Steps for the owner**
1. Create an account and a project at [supabase.com/dashboard](https://supabase.com/dashboard). Choose the exact region: **South Asia (Mumbai)** if the users are mainly in India. The general “APAC” choice means Singapore. The users' records are stored there, and the region **cannot be changed** later. Keep the database password you choose here in a password manager: ticket 14 may need it.
2. Leave **Automatically expose new tables** off, as it is by default. Our own setup gives access table by table.
3. Copy the project address (`https://….supabase.co`) and the key that starts with `sb_publishable_` from the project's **Connect** window into `server.json`. Not the key that starts with `sb_secret_`, and not a long one that starts with `eyJ`: those are the older kind, which Supabase is phasing out from early 2027.

The free plan may pause a project that is hardly used for 7 days. It can be started again from the dashboard, but until then the app gets no new air and backs nothing up.

After that, do the owner’s steps in ticket [14](14-connect-supabase.md). They also turn on anonymous sign-ins.

**Prepared on 2026-12-24**
- `server.json` holds the two settings, and the README says how builds use it. A test fails if a secret key is put there.
- The database setup (`supabase/migrations/`) now says who may use which table. Without that, a project made today would have refused every record and all shared air, and an older kind of project would have given users more rights than they need. Checked on a local Postgres, not on Supabase itself.
- The air server function uses the current kind of secret key, which Supabase gives it by itself.
- No secret key is in the repository.

- [x] A Supabase project exists, in a region chosen with the users' privacy in mind: `hznrrntqvcprcdaxnafj` in Mumbai (`ap-south-1`), on the free plan. The first one, `hefrutebxhedipxzpvop` in Ireland, held only test data and is no longer used
- [x] The project address and the publishable key are available for builds, following the README
- [x] The secret service key is not in the repository or in the app
