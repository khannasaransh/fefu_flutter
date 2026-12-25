# ADR-0015: Notifications

**Status:** Accepted · 2026-12-22 · Switches, daily limit and milestones: [ADR-0038](0038-reached-milestones.md) · Lung warnings and the weekly step: [ADR-0039](0039-lung-and-step-notifications.md) · Bad-air alerts: [ADR-0045](0045-bad-air-alerts.md)

## Decision
| Type | Example |
|---|---|
| Smoke-free check-in (smokers only) | "Smoke-free today?" |
| Bad-air alert | "Today's air in Delhi is like 6 cigarettes" |
| Milestones | "Projected lifespan +1 year this week", "7 smoke-free days" |
| Lung-health warnings | Infection started; lung is critical |

- At most **2 per day**, with a switch for each type.
- No guilt-trip pings ("your lung misses you").

## Consequences
- Mobile: local notifications. Bad-air alerts were planned as a background task and come from the server instead (ADR-0045). Desktop and web: only while the app runs.
