# 28: Store pictures, texts and forms

**What to build:** Everything both stores ask for is ready and matches the app. The current pictures are from before the look button on Home, and show none of the new features.

**Blocked by:** [01: Four small fixes](01-small-fixes.md), [04: What if I lived in another city?](04-compare-city.md), [09: 30-day milestone and final goal](09-milestone-and-goal.md), [10: Automatic background from your location](10-auto-backdrop.md), [18: Confirm the app ID, name and icon](18-confirm-id-name-icon.md), [25: Privacy policy](25-privacy-policy.md), [43: A new lung after a death](43-buy-next-lung.md)

**Status:** ready-for-human (2026-12-25). Open: the privacy policy on the web, and sending the new limit before the release

- [x] The pictures for both stores are made again, and show the comparison and the weekly step
- [x] The App Store pictures come from a real iPhone and iPad build, or it is written down why not (no Mac yet: `store/listing/app-store.md`)
- [x] The texts describe the new features and make no medical promises
- [x] The texts say that the lung is free for 7 days and then costs money once, that it can die, and what a new one costs (ADR-0035). They can be uploaded once tickets 42 and 43 are built
- [x] The quitline numbers in the app are checked at their official sources (2026-12-25, all correct; the texts name the countries, not the numbers)
- [x] Draft answers are ready for the data safety, privacy and health app forms, for the owner to submit (`store/listing/forms.md`)
- [ ] The privacy policy link works (waits for a name and an address, ticket 25)
- [x] The chosen icon is used everywhere
- [ ] The limit on new hidden accounts from one internet address is raised before the release, in `supabase/config.jsonc` (ADR-0041). It is 300 there, but still 30 on the live server until `npx supabase config push`
