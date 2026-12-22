# ADR-0022: Honest lifespan numbers, plus death by crisis

**Status:** Accepted · 2026-12-22

## Context
With honest numbers, death from lost lifespan takes years of real time. An openly exaggerated damage factor would break ADR-0002.

## Decision
- Lifespan loss uses published estimates with no exaggeration.
- The lung can also die from a **crisis**: health stays critical for 2 real days because heavy damage and infections stack up.
- Infection strength is tuned for the game, and the model spec says so.

## Consequences
- Extends ADR-0007, which only had death at the end of the lifespan.
- In simulation, 25.7 cigarette-equivalents a day or less almost never caused a crisis death within a year (0.04% of lungs). At 40 a day, 91% died within 90 days. See the [model spec](../lung-model.md).
