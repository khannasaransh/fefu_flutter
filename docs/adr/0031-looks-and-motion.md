# ADR-0031: Looks, backdrops and motion

**Status:** Accepted · 2026-12-25 (proposed 2026-12-23) · Adds to ADR-0028 and ADR-0029 · New users start on an automatic backdrop since ADR-0037

## Context
The owner asked for more lungs, more backgrounds, and modern, clean motion, with Awwwards as the inspiration.

## Decision
- **Six looks:** FeFu, Sprout, Duo, Nova, Frost and Bumble. All follow ADR-0013: damage greys the body and leaves soot, and each of the six moods has its own face.
- **Six backdrops:** open sky, meadow, mountains, coast, city and aurora. PM2.5 still decides the colour of the air and the specks. Dirty air also hides the land, far things first.
- **Looks are only looks.** They change no number, all of them are there from the start, and none is a reward.
- They are picked on one screen, shown with the lung's real health and today's air, and kept only after “Use this look”. The start is FeFu in the open sky, as before. (Since [ADR-0037](0037-automatic-backdrop.md), new users start on the backdrop that suits their place.)
- **Motion shows where things come from or go.** Screens opened from a round button grow out of it. Tabs fade through each other. Numbers count, and charts are drawn, from the old to the new.
- **Logging a cigarette is not celebrated.** It gives a cough and grey smoke.
- **Everything stands still** when the device asks for less motion.

## Consequences
- The looks are in `lib/ui/lung_styles.dart`, the backdrops in `lib/ui/backdrops.dart` and the motion in `lib/ui/motion.dart`. All are drawn in code, with no pictures or packages added.
- Words stand straight on the backdrop, so a new one has to pass the contrast test in `test/ui/open_sky_test.dart`.
- Both choices are saved with the other preferences. A name that this version does not know is ignored.
- On iPhones, screens open the usual way, because the swipe back needs it.
