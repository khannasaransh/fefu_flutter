# 04: What if I lived in another city?

**What to build:** The user picks any city and sees how their lung would be if it had breathed that city's air, with their own smoking and habits unchanged.

**Limit:** the air history goes back about 90 days. For an older lung, the earlier days stay as they really were on both sides, and the screen says from which date the comparison starts.

**Blocked by:** [03: What if I smoked a different amount?](03-compare-smoking.md)

**Status:** done (2026-12-23, not committed)

- [x] The city is picked with the same city search as elsewhere in the app
- [x] The result names both places and shows their average PM2.5 beside the two lungs
- [x] City and cigarettes can be changed together, for example "Oslo and 5 a day"
- [x] Trying a city does not change the user's own location, and adds no records
- [x] A lung older than the air history shows the date the comparison starts from
- [x] No connection, or a city with no air data, gives a clear message and a way to try again
- [x] Tests cover a new lung, a lung older than the air history, and missing air data

**Decided while building** (in [ADR-0032](../adr/0032-comparison.md))
- Picking a city keeps the cigarettes as they were smoked, unless an amount was picked too. “Use what I smoked” goes back to them.
- Life in the city starts on the first day with air data for both places. If the lung’s own air has not been downloaded, the screen says so instead of counting it as clean.
- Someone who moved sees “Delhi and Goa”, the place with the most days first, or “Delhi and elsewhere” for more than two.

**Not tried:** the Supabase server function, because no project is connected yet. The web app was checked with real air data from the development source.
