# 14: Connect Supabase

**What to build:** A release build shows real air for the user's place and quietly backs up their records. This has only run with made-up development air so far.

**Blocked by:** [13: Create the Supabase project](13-create-supabase-project.md)

**Status:** done (2026-12-24, not committed)

**Steps for the owner,** after ticket 13. In a terminal in the project folder. Steps 3 to 5 ask before they change anything: answer `y`, because Enter alone means no.
1. `npx supabase login` opens the browser to sign in.
2. `npx supabase link` asks which project it is.
3. `npx supabase config push` turns on anonymous sign-ins.
4. `npx supabase db push --remote` makes the tables.
5. `npx supabase functions deploy air --use-api` sends the air function.
6. `dart run tool/check_server.dart` checks it all and says “All good.”, or what to do.
7. `flutter build apk --release --dart-define-from-file=server.json` makes the app. Then try it on a phone (ticket [26](26-android-phone-test.md)).

**Decided while building:** [ADR-0041](../adr/0041-server-limits.md)

- [x] Anonymous sign-in is turned on (ADR-0012)
- [x] The database tables and the air server function are live in the project
- [x] A release build starts, finishes onboarding and shows real PM2.5 for the chosen place
- [x] Records reach the server, and one user cannot read another user's records
- [x] Offline use works, and records made offline are backed up later
- [x] A second user in the same grid cell is served from the shared cache
- [x] Abuse limits for the server function and anonymous sign-ins are checked and written down
- [x] The status in CONTEXT.md and the README steps are up to date

**Checked on the real project** in Mumbai: `tool/check_server.dart` said “All good.” The release app ran on an Android emulator and in a browser: real air for Mumbai, the second user served from the cache, and cigarettes logged offline sent later. A real phone comes in ticket [26](26-android-phone-test.md).
