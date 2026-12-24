# 15: Export and delete my data

**What to build:** In Settings the user can save a copy of everything the app holds about them, or delete it all from the phone and the server. App stores and privacy laws expect this.

**Note:** records are append-only and the server has no way to delete them (ADR-0010). Deleting everything on the user's request is a deliberate exception; record it in an ADR.

**Blocked by:** [14: Connect Supabase](14-connect-supabase.md)

**Status:** done (2026-12-24, not committed). Decisions: [ADR-0042](../adr/0042-export-and-delete.md)

- [x] "Export my data" gives one readable file with all of the user's records
- [x] Weekly steps, days away and breathing sessions (ADR-0034) are included in both
- [x] "Delete my data" says exactly what will be lost, and asks once more before doing it
- [x] After deleting, the user's records and hidden account are gone from the server, and the app is back at onboarding (checked on the real project with `tool/check_server.dart`)
- [x] Planned notifications are cancelled too, and the home-screen widget (ADR-0040) is cleared
- [x] Without a connection nothing is half deleted: the app says it could not finish and what to do
- [x] A user can never delete someone else's data
- [x] Tests cover export, delete, and delete without a connection
