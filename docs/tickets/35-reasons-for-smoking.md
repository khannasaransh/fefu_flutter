# 35: Reason for each cigarette

**What to build:** After logging a cigarette the user can add a reason with one tap: stress, coffee, friends, after a meal, boredom or other. The Plan uses the most common ones to suggest a fitting step, such as "one coffee a day without a cigarette".

**Blocked by:** [07: Steps that follow your results](07-step-results.md)

**Status:** ready-for-agent

- [ ] Adding a reason is optional, takes one tap, and never delays the log
- [ ] A reason can be changed or removed, and undoing the cigarette removes it too
- [ ] The user can see their most common reasons and times of day
- [ ] With enough reasons logged, the Plan offers a step that fits; with too few it does not guess
- [ ] Reasons are part of export and delete, and are never sent to analytics
- [ ] Tests cover undo, changing a reason, and choosing a step
