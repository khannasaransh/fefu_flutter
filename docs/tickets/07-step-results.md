# 07: Steps that follow your results

**What to build:** When the week ends, the user sees how it went and gets the next step. Met: a slightly bigger one. Missed: the same or an easier one, with no blame. Step by step this leads towards no cigarettes at all, at the user's own pace.

**Why a stop day too:** steps that only get easier could let someone drift for months ([research](../research/quit-plan.md#the-rules)).

**Blocked by:** [06: One clear step a week](06-weekly-step.md)

**Status:** done (2026-12-24, not committed)

- [x] At the end of the week the user sees whether the step was met, and the next one
- [x] After a missed step the next is never harder; after two in a row it is easier, and a new stop day is offered beside it
- [x] Saying no to the stop day is fine: the easier step carries on, with no blame
- [x] The user can always ask for an easier or a harder step
- [x] After reaching zero cigarettes, the steps are about staying smoke-free
- [x] Coming back after an absence (ADR-0018) starts a fresh week rather than counting the days away as failed
- [x] Earlier steps and their results can be looked back on
- [x] Tests cover met, missed once, missed twice (with the stop day taken and refused), an absence, and a new lung after a death

**Decided while building:** [ADR-0034](../adr/0034-weekly-steps.md)

**Notes:**
- A step that is swapped or stopped during its week has no result, unless it was already met.
- Not tried on a real phone.
