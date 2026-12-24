# 16: Background location on Android

**What to build:** When the user travels, the lung breathes the air of the new place even if the app stays closed (ADR-0004). It uses only the rough position, now and then, and never tracks continuously.

**Note:** Android treats location in the background as a sensitive permission, and Google Play reviews apps that ask for it. Check the current rules first. If the gain is not worth the review, close this ticket and write down why.

**Blocked by:** [14: Connect Supabase](14-connect-supabase.md)

**Status:** closed without building it (2026-12-24). The gain is not worth the review: Google Play allows this only for apps that do not work without it, and can block the whole app. One hour in the wrong place was 0.03 to 0.17 cigarettes on the trips compared, and opening the app ends it. The rules, the numbers and what would bring this back are in [ADR-0043](../adr/0043-no-background-location.md).

- [ ] It is off until the user turns it on, after a plain explanation of what it does
- [ ] With it on, a trip to another city is picked up while the app stays closed
- [ ] With it off or refused, everything works as it does today
- [ ] It never replaces a city picked by hand
- [ ] Battery use over a day is measured and written down
- [x] The words about how location is used match what the app does
