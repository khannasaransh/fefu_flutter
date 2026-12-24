# 09: 30-day milestone and final goal

**What to build:** The Plan shows three levels: this week's step, where the lung could be in 30 days, and the user's final goal (such as smoke-free from a chosen day). The weekly step stays the main thing on the screen.

**Decision:** "No more than 3 a day" can be chosen, but as a step on the way and not as the end. One cigarette a day still carries a large part of the heart risk of 20 a day ([research](../research/quit-plan.md#stop-at-once-or-cut-down-first)).

**Blocked by:** [07: Steps that follow your results](07-step-results.md)

**Status:** done (2026-12-24, not committed)

- [x] The user can choose and change a final goal
- [x] A goal above zero is shown as a step, with one plain line saying that a few a day still harms the heart
- [x] The forecast for cutting down says it may be too hopeful, because people often smoke the remaining ones harder
- [x] The 30-day milestone shows the expected years lost (ADR-0033) if the steps are kept, next to "if nothing changes"
- [x] The milestone is worked out again as real days come in, and says so when it has moved
- [x] Health numbers are labelled "estimate, not medical advice"
- [x] On a small phone the weekly step can be seen without scrolling
- [x] Tests cover smokers and non-smokers

**Decided while building:** [ADR-0036](../adr/0036-final-goal-and-milestone.md)

**Notes:**
- The step now comes before the ways to stop, which changes the order from ADR-0034.
- A few a day can be reached, but the steps then go on towards none.
- Not tried on a real phone.
