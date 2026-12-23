# 03: What if I smoked a different amount?

**What to build:** The user picks another number of cigarettes a day and sees their real Digital Lung beside the lung they would have had. The lung model replays the lung's own days, from its birth, with only the cigarettes changed.

**Decisions**
- Infections are left out on both sides, because they are chance (as in ADR-0026). The "real" health here can therefore differ from Home, and the screen says so.
- A comparison is a question, not something that happened: it adds no records and never changes the lung.
- Neither side is praised for smoking more. It is labelled "estimate, not medical advice".

This ticket sets up the comparison screen that tickets 04 and 05 add to. Record the choices in a new ADR.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] The user can open the comparison, pick a number of cigarettes a day (0 included) and change it freely
- [ ] Both lungs are shown side by side in the user's own look, each with its health and projected lifespan
- [ ] A chart shows both health lines from birth to today
- [ ] Picking the amount that was really smoked every day gives two identical lungs
- [ ] If the "what if" lung would have died, the screen says so plainly and calmly
- [ ] Someone who does not smoke can use it too
- [ ] A lung born today gets a clear message instead of an empty chart
- [ ] Tests cover the replay, and show that no record is added
- [ ] The comparison is in the glossary in CONTEXT.md
