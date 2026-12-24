# 15: Export and delete my data

**What to build:** In Settings the user can save a copy of everything the app holds about them, or delete it all from the phone and the server. App stores and privacy laws expect this.

**Note:** records are append-only and the server has no way to delete them (ADR-0010). Deleting everything on the user's request is a deliberate exception; record it in an ADR.

**Blocked by:** [14: Connect Supabase](14-connect-supabase.md)

**Status:** ready-for-agent

- [ ] "Export my data" gives one readable file with all of the user's records
- [ ] Weekly steps, days away and breathing sessions (ADR-0034) are included in both
- [ ] "Delete my data" says exactly what will be lost, and asks once more before doing it
- [ ] After deleting, the user's records and hidden account are gone from the server, and the app is back at onboarding
- [ ] Planned notifications are cancelled too, and the home-screen widget (ADR-0040) is cleared
- [ ] Without a connection nothing is half deleted: the app says it could not finish and what to do
- [ ] A user can never delete someone else's data
- [ ] Tests cover export, delete, and delete without a connection
