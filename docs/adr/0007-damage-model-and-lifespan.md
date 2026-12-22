# ADR-0007: Two-layer damage, projected lifespan, death leads to a memorial

**Status:** Accepted · 2026-12-22

## Context
The lung needs stakes without being so harsh that users uninstall, and it should match the science: some lung damage heals and some doesn't.

## Decision
- **Reversible damage** (inflammation, mucus, cilia loss) builds up from the daily dose and heals when exposure is low.
- **Permanent scarring** builds up slowly in proportion to the dose. It never heals, and it lowers the **highest health** the lung can recover to.
- **Projected lifespan** = the sim age at which the lung would fail if the **last 7 real days'** average dose continued. It is recalculated every day and shown next to **Lung age**.
- When Lung age reaches the lifespan the lung **dies**. It can also die from a crisis (ADR-0022). A **memorial** screen shows stats and the cause of death, then the user gets a new lung.

## Consequences
- The everyday hook is watching the projected lifespan rise or fall.
- Healing and scarring rates are in the [model spec](../lung-model.md).
