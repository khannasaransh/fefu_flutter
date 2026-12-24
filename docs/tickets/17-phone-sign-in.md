# 17: Phone number sign-in

**What to build:** The user can sign in with their phone number and a code by SMS, so the lung survives a new phone or a reinstall. It links to the hidden account they already have, so nothing is lost (ADR-0012).

**Needs from the owner:** an SMS provider set up in Supabase. Each message costs money.

**Note:** if the hidden account is ever gone, for example deleted in the dashboard, the app quietly makes a new one. Records that were already sent are not sent again, so that backup is incomplete. This has to be solved before a backup is used to bring a lung back.

**Blocked by:** [14: Connect Supabase](14-connect-supabase.md)

**Status:** ready-for-agent

- [ ] Signing in is optional, and offered in Settings with the reason for it
- [ ] After linking, the same lung is there with all its records
- [ ] After a reinstall, signing in brings the lung back
- [ ] Signing in on a phone that already has another lung asks what to keep, and never silently mixes or drops one
- [ ] A wrong or expired code and a missing connection give clear messages
- [ ] There is a limit on how many codes can be asked for
- [ ] Only the primary phone adds location samples (ADR-0010)
- [ ] Export and delete still cover everything, including the phone number
