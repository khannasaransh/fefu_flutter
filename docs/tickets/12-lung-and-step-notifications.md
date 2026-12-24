# 12: Lung-health and plan-step notifications

**What to build:** The user hears when an infection starts, when the lung is critical, and when a new weekly step is ready. These are planned on the phone and need no server.

**Limit:** the phone can only plan ahead from what it knew when the app was last open. The words must stay true if things have changed since.

**Blocked by:** [06: One clear step a week](06-weekly-step.md), [11: Milestones and notification switches](11-milestones-and-switches.md)

**Status:** done (2026-12-24, not committed)

- [x] Infection, critical lung and new weekly step each have their own switch
- [x] They count towards the limit of 2 a day, and a critical lung comes before the others. With more than two types, what already arrived today has to be remembered and counted
- [x] A planned message is cancelled or changed when new records make it untrue
- [x] The messages are about the Digital Lung, never the user's own health
- [x] Tapping a notification opens the screen it is about
- [x] Tests cover planning, cancelling and priority

**Decided while building:** [ADR-0039](../adr/0039-lung-and-step-notifications.md)

**Notes:**
- The step notification asks “How did your weekly step go?”, because that stays true whatever happened since. It opens the Plan, where the next step is.
