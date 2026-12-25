# 18: Confirm the app ID, name and icon

**What to build:** Three choices are hard or impossible to change after publishing, and Firebase and both stores depend on them. The aim is a clear yes or no on each.

- **App ID:** changed to `com.app.fefu` on 2026-12-23 (ADR-0027). After publishing it cannot be changed.
- **Name:** changed to FeFu on 2026-12-23, and confirmed on 2026-12-25. The trademark search found no “FEFU” alone for apps, online services or health. What it did find, and which countries it does not cover, is in [ADR-0027](../adr/0027-name-and-icon.md).
- **Icon:** the owner chose Open Air, the first of the six.

**Blocked by:** None (can start immediately)

**Status:** done (2026-12-25, not committed)

- [x] The app ID is confirmed or changed for every platform, and ADR-0027 says so
- [x] A trademark search for "FeFu" is done in the countries where the app will launch. They are not chosen yet ([41](41-set-up-selling.md)), so it covers 75 offices
- [x] One icon is chosen, and used in the app and in the store pictures
- [x] ADR-0030 and ADR-0031, which were still "Proposed", are accepted or sent back with changes
