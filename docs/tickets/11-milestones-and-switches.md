# 11: Milestones and notification switches

**What to build:** The app tells the user about good news, such as "7 smoke-free days", and lets them switch each type of notification on or off. All types share one limit of 2 a day (ADR-0015).

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Settings has a switch for each type of notification that exists, and a switch only appears once its type works
- [ ] No more than 2 notifications arrive on one day, whatever the types; the more important ones win
- [ ] Milestones cover all smoke-free days, smoke-free days in a row, and fewer years lost (ADR-0033)
- [ ] A slip never takes away the total: the app says "11 smoke-free days this month", not "0 days in a row"
- [ ] No notification mentions a craving or a slip, because others can read it on a locked phone
- [ ] Each milestone is announced once, and is also kept in the app
- [ ] A logged cigarette is never celebrated, and no message makes the user feel guilty
- [ ] The evening check-in keeps working as before
- [ ] If notifications are not allowed on the device, Settings says so and helps to turn them on
- [ ] Tests cover the daily limit, the switches and each milestone
