# 14: Connect Supabase

**What to build:** A release build shows real air for the user's place and quietly backs up their records. This has only run with made-up development air so far.

**Note:** two limits to look at for abuse. Supabase allows 30 anonymous sign-ins an hour from one internet address, and many phones on one mobile network can share an address. The air server function also answers anyone who has the publishable key, even without signing in.

**Blocked by:** [13: Create the Supabase project](13-create-supabase-project.md)

**Status:** ready-for-agent

- [ ] The database tables and the air server function are live in the project
- [ ] A release build starts, finishes onboarding and shows real PM2.5 for the chosen place
- [ ] Records reach the server, and one user cannot read another user's records
- [ ] Offline use works, and records made offline are backed up later
- [ ] A second user in the same grid cell is served from the shared cache
- [ ] Abuse limits for the server function and anonymous sign-ins are checked and written down
- [ ] The status in CONTEXT.md and the README steps are up to date
