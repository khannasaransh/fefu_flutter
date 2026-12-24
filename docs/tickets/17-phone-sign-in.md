# 17: Google sign-in

**What to build:** The user can sign in with their Google account, so the lung survives a new phone or a reinstall. It links to the hidden account they already have, so nothing is lost (ADR-0012).

**How:** Supabase [links the Google account](https://supabase.com/docs/guides/auth/auth-identity-linking) to the hidden account. After a reinstall, signing in with the same Google account opens that account again. Google is the only way to sign in, and there is no cost per sign-in.

**Done:** built as in [ADR-0044](../adr/0044-google-sign-in.md), on Android. It was tried on an emulator against a local copy of the server, with a pretend Google account. The app does not offer it until the owner's steps are done.

**Needs from the owner:** the steps under [Google sign-in](../../README.md#google-sign-in) in the README, then the last box below.

**Solved:** if the hidden account is ever gone, the new one gets every record again. Before, records that were already sent were missing there.

**Blocked by:** [14: Connect Supabase](14-connect-supabase.md), [18: Confirm the app ID, name and icon](18-confirm-id-name-icon.md)

**Status:** ready-for-human

- [x] Signing in is optional, and offered in Settings with the reason for it
- [x] After linking, the same lung is there with all its records
- [x] After a reinstall, signing in brings the lung back
- [x] Signing in on a phone that already has another lung asks what to keep, and never silently mixes or drops one
- [x] Cancelling changes nothing, and a failed sign-in or a missing connection gives a clear message
- [x] Nothing is sent to Google for signing in until the user chooses to sign in
- [x] Only the primary phone adds location samples (ADR-0010)
- [x] Export and delete still cover everything, including the link to the Google account and the email address and name that come with it
- [ ] On a real phone with a real Google account: signing in, coming back after a reinstall, the question about two lungs, and deleting
