# 16: Background location on Android

**What to build:** When the user travels, the lung breathes the air of the new place even if the app stays closed (ADR-0004). It uses only the rough position, now and then, and never tracks continuously.

**Note:** Android treats location in the background as a sensitive permission, and Google Play reviews apps that ask for it. Check the current rules first. If the gain is not worth the review, close this ticket and write down why.

**Blocked by:** [14: Connect Supabase](14-connect-supabase.md)

**Status:** ready-for-agent

- [ ] It is off until the user turns it on, after a plain explanation of what it does
- [ ] With it on, a trip to another city is picked up while the app stays closed
- [ ] With it off or refused, everything works as it does today
- [ ] It never replaces a city picked by hand
- [ ] Battery use over a day is measured and written down
- [ ] The words about how location is used match what the app does
