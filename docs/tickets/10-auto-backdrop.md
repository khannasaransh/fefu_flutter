# 10: Automatic background from your location

**What to build:** A new "Auto" choice picks the backdrop that suits where the user is: coast near the sea, mountains on high ground, city in a large city, aurora at night in the far north, meadow elsewhere, and open sky when no location is known.

**Decisions**
- It is worked out on the phone from a small map that comes with the app. No extra location data leaves the phone.
- Auto is the default for new users only. A backdrop picked by hand always wins.
- PM2.5 still decides the colour of the air (ADR-0031).

**Blocked by:** None (can start immediately)

**Status:** done (2026-12-24, not committed)

- [x] "Auto" is the first choice for backgrounds, and shows which one it picks now
- [x] New users start on Auto; people who already use the app keep the backdrop they have
- [x] Moving to another place changes the backdrop at the next location update
- [x] Known places give the expected backdrop, for example Mumbai, Leh, Delhi, Tromsø at night, and a village inland
- [x] It works offline and with a city picked by hand
- [x] The bundled map is small, its source and licence are noted, and home does not open noticeably slower
- [x] Tests cover the rule, including no location and the order when two backdrops fit

**Decided while building:** [ADR-0037](../adr/0037-automatic-backdrop.md)

**Notes:**
- When two backdrops fit, the order is aurora, coast, mountains, city. So Mumbai is coast, and Tromsø is coast by day.
- “At night” goes by the sun over the place, not by the phone's clock or dark mode.
- Not tried on a real phone.
