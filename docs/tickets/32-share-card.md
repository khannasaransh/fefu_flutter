# 32: Share card for progress and achievements

**What to build:** The user can share a good-looking picture of their progress ("Day 21: from 6.1 to 2.4 years lost at this rate") or of an achievement ("7 smoke-free days"), with their own lung in its look and backdrop. It opens the phone's normal share menu, so they choose where it goes.

**Decisions**
- Smoking is private. The user sees the picture first, and only what they choose is on it.
- City, number of cigarettes and the lung's name are off until they turn them on.
- There is no card for smoking more, and none that shames anyone.
- The picture is made on the phone. Nothing is uploaded by the app.

**Blocked by:** [11: Milestones and notification switches](11-milestones-and-switches.md)

**Decided:** [ADR-0047](../adr/0047-share-card.md)

**Status:** done (2026-12-25)

- [x] There are two kinds of card: progress over a chosen time, and an achievement from the milestones
- [x] It can be shared from Trends and from a reached milestone
- [x] A preview shows the exact picture before sharing, with switches for city, cigarettes and name, all off at first
- [x] The numbers match those in the app, with "estimate, not medical advice" and the name FeFu on the card
- [x] It is offered in a tall size for stories and a square size, and is readable in both
- [x] All six looks and six backdrops are readable on the card
- [x] If the years lost went up, the app does not suggest sharing it as progress
- [x] Where there is no share menu, as in some browsers, the picture can be saved
- [x] Tests cover the hidden details and the numbers on the card
