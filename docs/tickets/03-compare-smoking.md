# 03: What if I smoked a different amount?

**What to build:** The user picks another number of cigarettes a day and sees their real Digital Lung beside the lung they would have had. The lung model replays the lung's own days, from its birth, with only the cigarettes changed.

**Decisions**
- Infections are left out on both sides, because they are chance (as in ADR-0026). The "real" health here can therefore differ from Home, and the screen says so.
- A comparison is a question, not something that happened: it adds no records and never changes the lung.
- Neither side is praised for smoking more. It is labelled "estimate, not medical advice".

This ticket sets up the comparison screen that tickets 04 and 05 add to. Record the choices in a new ADR.

**Blocked by:** None (can start immediately)

**Status:** done (2026-12-23)

- [x] The user can open the comparison, pick a number of cigarettes a day (0 included) and change it freely
- [x] Both lungs are shown side by side in the user's own look, each with its health and projected lifespan
- [x] A chart shows both health lines from birth to today
- [x] Picking the amount that was really smoked every day gives two identical lungs
- [x] If the "what if" lung would have died, the screen says so plainly and calmly
- [x] Someone who does not smoke can use it too
- [x] A lung born today gets a clear message instead of an empty chart (since 2026-12-27: the next 30 days)
- [x] Tests cover the replay, and show that no record is added
- [x] The comparison is in the glossary in CONTEXT.md

**Decided while building** (in [ADR-0032](../adr/0032-comparison.md))
- Today is left out until it is over, because part of a day cannot be compared with a daily amount. The chart ends at the start of today.
- It opens from the top of Trends, and starts with none a day, or 5 for someone who has not smoked.
- Without infections there is no crisis, so the "what if" lung can only die by reaching its lifespan.

**Checked by eye:** how the chart is drawn. Charts are painted, so tests can only read the words around them.
