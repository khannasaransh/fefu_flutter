# ADR-0005: 10x time — the lung ages 10 sim days per real day

**Status:** Accepted · 2026-12-21

## Context
"10x time" could mean (a) the lung has a simulated age that runs 10x faster, or (b) damage is just multiplied by 10.

## Decision
(a). **Each real day advances the lung 10 sim days, each at that real day's daily dose.**
Example: a real week at 5 cigarettes/day and US AQI 200 applies 70 sim days of that exposure.

## Consequences
- The lung has an age that only goes up, so lifespan can be shown against that age.
- 1 real year = 10 sim years. Steady bad habits should cause serious damage within a few real months. That is the intended dramatic arc.
