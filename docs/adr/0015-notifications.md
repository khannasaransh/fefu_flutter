# ADR-0015: Notifications

**Status:** Accepted · 2026-12-22 · Switches, daily limit and milestones: [ADR-0038](0038-reached-milestones.md) · Lung warnings and the weekly step: [ADR-0039](0039-lung-and-step-notifications.md)

## Decision
| Type | Example |
|---|---|
| Smoke-free check-in (smokers only) | "Smoke-free today?" |
| Bad-air alert | "Today's air ≈ 6 cigarettes. Mask up." |
| Milestones | "Projected lifespan +1 year this week", "7 smoke-free days" |
| Lung-health warnings | Infection started; lung is critical |

- At most **2 per day**, with a switch for each type.
- No guilt-trip pings ("your lung misses you").

## Consequences
- Mobile: local notifications, plus a background task for bad-air alerts. Desktop and web: only while the app runs.
