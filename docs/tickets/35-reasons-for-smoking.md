# 35: Reason for each cigarette

**What to build:** After logging a cigarette the user can add a reason with one tap: after waking, tea or coffee, after a meal, stress, friends, alcohol, boredom, travel or other. The Plan uses the most common ones to suggest a fitting step, such as "one coffee a day without a cigarette".

**Decision:** the 3 hardest moments are already asked when the plan is made ([ticket 39](39-quit-plan-questions.md)). This ticket checks them against what really happens, with the same list of triggers.

**Blocked by:** [07: Steps that follow your results](07-step-results.md), [39: Questions that make a quit plan](39-quit-plan-questions.md)

**Status:** ready-for-agent

- [ ] Adding a reason is optional, takes one tap, and never delays the log
- [ ] A reason can be changed or removed, and undoing the cigarette removes it too
- [ ] The user can see their most common reasons and times of day
- [ ] With enough reasons logged, the Plan offers a step that fits; with too few it does not guess
- [ ] If a common reason has no if-then plan yet, the app offers to add one
- [ ] Reasons are part of export and delete, and are never sent to analytics
- [ ] Tests cover undo, changing a reason, and choosing a step
