# 04: What if I lived in another city?

**What to build:** The user picks any city and sees how their lung would be if it had breathed that city's air, with their own smoking and habits unchanged.

**Limit:** the air history goes back about 90 days. For an older lung, the earlier days stay as they really were on both sides, and the screen says from which date the comparison starts.

**Blocked by:** [03: What if I smoked a different amount?](03-compare-smoking.md)

**Status:** ready-for-agent

- [ ] The city is picked with the same city search as elsewhere in the app
- [ ] The result names both places and shows their average PM2.5 beside the two lungs
- [ ] City and cigarettes can be changed together, for example "Oslo and 5 a day"
- [ ] Trying a city does not change the user's own location, and adds no records
- [ ] A lung older than the air history shows the date the comparison starts from
- [ ] No connection, or a city with no air data, gives a clear message and a way to try again
- [ ] Tests cover a new lung, a lung older than the air history, and missing air data
