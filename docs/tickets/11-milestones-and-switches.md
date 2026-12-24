# 11: Milestones and notification switches

**What to build:** The app tells the user about good news, such as "7 smoke-free days", and lets them switch each type of notification on or off. All types share one limit of 2 a day (ADR-0015).

**Blocked by:** None (can start immediately)

**Status:** done (2026-12-24, not committed)

- [x] Settings has a switch for each type of notification that exists, and a switch only appears once its type works
- [x] No more than 2 notifications arrive on one day, whatever the types; the more important ones win
- [x] Milestones cover all smoke-free days, smoke-free days in a row, and fewer years lost (ADR-0033)
- [x] A slip never takes away the total: the app says "11 smoke-free days this month", not "0 days in a row"
- [x] No notification mentions a craving or a slip, because others can read it on a locked phone
- [x] Each milestone is announced once, and is also kept in the app
- [x] A logged cigarette is never celebrated, and no message makes the user feel guilty
- [x] The evening check-in keeps working as before
- [x] If notifications are not allowed on the device, Settings says so and helps to turn them on
- [x] Tests cover the daily limit, the switches and each milestone

**Decided while building:** [ADR-0038](../adr/0038-reached-milestones.md)

**Notes:**
- The types that work are the evening check-in and milestones. The others get their switch with tickets [12](12-lung-and-step-notifications.md) and [22](22-bad-air-alerts.md).
- Tried on an emulator with Android 14: a milestone arrives after 9:00 with the app closed, the evening question still comes, and “Turn on” asks and then opens the right settings page. Not tried on a real phone or on an iPhone.
