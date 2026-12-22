# ADR-0008: Metric set

**Status:** Accepted · 2026-12-22

## Decision
| Metric | Range | Driven by |
|---|---|---|
| **Lung health** | 0–100 | 100 minus reversible damage, capped by permanent scarring |
| **Immunity** | 0–100 | Fast-moving. Follows the dose over the last ~2 sim weeks and recovers quickly once exposure drops |
| **Mood** | label only | The **trend** (improving = happy) plus today's dose. Not the absolute health level |
| **Lung age** | sim years | ADR-0005 |
| **Projected lifespan** | sim years | ADR-0007 |

- When immunity is low there is a chance of **infection events** that add temporary damage.
- Infection randomness must be **deterministic** (seeded from the lung id and sim day). Lung state is recalculated from the records (ADR-0010), so the same history must always give the same result.

## Consequences
- Someone who is quitting sees a happy lung even while it is still damaged. Effort is rewarded.
