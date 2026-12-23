# 40: The stop day and the first two weeks

**What to build:** On the stop day the Plan shows one clear page: today's plan, help with a craving, and a number to call. For the next 14 days there is a short check-in every day. After a slip the user gets help the same day.

**Why:** most people who quit without help start again within 8 days, and one slip often leads back to smoking. Sources are in [the research](../research/quit-plan.md#the-phases).

**Decisions**
- "Not one puff today" is said only before a slip, and "one cigarette doesn't erase your days" only after one.
- The daily check-in is the evening question that already exists (ADR-0009).

**Blocked by:** [11: Milestones and notification switches](11-milestones-and-switches.md), [31: Help with a craving](31-craving-timer.md), [39: Questions that make a quit plan](39-quit-plan-questions.md)

**Status:** ready-for-agent

- [ ] Before the stop day there is one small task a day, and all of them can be skipped
- [ ] The stop day page works offline
- [ ] The user can get one message before their hardest time of day. It has its own switch, counts towards the limit of 2 a day, and does not mention smoking
- [ ] After a slip the user can stop again now and change one if-then plan, and all earlier progress stays
- [ ] A slip is noticed however it was logged, not only from the craving screen
- [ ] After day 14 the check-ins become weekly, and after week 4 the app goes quiet except for milestones
- [ ] A day without an answer is never counted as smoke-free
- [ ] Tests cover the stop day, a slip on day 1 and on day 9, a moved stop day, and an absence (ADR-0018)
