# 18: Confirm the app ID, name and icon

**What to build:** Three choices are hard or impossible to change after publishing, and Firebase and both stores depend on them. The aim is a clear yes or no on each.

- **App ID:** ADR-0027 keeps `com.digitallung.airapp_flutter` (the iPhone one is written slightly differently: `com.digitallung.airappFlutter`). Changing it now makes test phones see a new app and lose their lungs. After publishing it cannot be changed.
- **Name:** a web search found no other Breathkin, but nobody has done a trademark search.
- **Icon:** six options are drawn. The app still uses the first simple one.

**Blocked by:** None (can start immediately)

**Status:** ready-for-human

- [ ] The app ID is confirmed or changed for every platform, and ADR-0027 says so
- [ ] A trademark search for "Breathkin" is done in the countries where the app will launch
- [ ] One icon is chosen, and used in the app and in the store pictures
- [ ] ADR-0030 and ADR-0031, still marked "Proposed", are accepted or sent back with changes
