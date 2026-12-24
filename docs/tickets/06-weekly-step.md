# 06: One clear step a week

**What to build:** The Plan gives a smoker one small step for this week, such as "9 or fewer cigarettes on 5 of 7 days", with progress. It is chosen from what they have really been smoking and how their lung is doing now.

**Decisions**
- Goals count **actions** (cigarettes, days), not health points. Smoking one fewer a day for a week adds only about 0.7 health in the model, too little to notice.
- If the lung is in poor health, the kind of step that helps most comes first.
- Stopping at once stays on offer at any time, and is listed first (ADR-0026).
- For someone who is not ready to stop, the app asks again about a stop day after 4 weeks.
- A slip is met with encouragement, never blame.

First kinds of step: a lower daily limit on most days, one smoke-free day, and no cigarette before a set time. This extends ADR-0026, so update it or add a new one.

**Blocked by:** None (can start immediately)

**Status:** done (2026-12-24, not committed)

- [x] A smoker sees one step for the week, why it was chosen, and progress such as "3 of 5 days"
- [x] The step depends on their last days of smoking and on lung health; the same history always gives the same step
- [x] The user can accept the step, swap it for another, choose to stop at once, or pick a stop day
- [x] A day without a log or a smoke-free answer is not counted as a success
- [x] The time-of-day step counts only logged cigarettes that have a time, and is not offered to people who enter daily totals
- [x] The accepted step is stored as a record and survives a restart
- [x] A plan someone already has (stopping, cutting down, N95, purifier) keeps working
- [x] Tests cover light and heavy smokers, poor health, and a day over the limit

**Decided while building:** [ADR-0034](../adr/0034-weekly-steps.md)

**Notes:**
- A stop day can be picked up to 14 days ahead.
- Someone who smokes one a day no longer sees “Cut down over 4 weeks”: it had nothing to cut down to.
- Not tried on a real phone.
