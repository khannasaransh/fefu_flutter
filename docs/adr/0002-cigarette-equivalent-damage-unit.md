# ADR-0002: Evidence-based model with the cigarette-equivalent unit

**Status:** Accepted · 2026-12-21

## Context
Smoking and air pollution both need to damage the lung, on one scale. The numbers can be grounded in published estimates or tuned freely for game feel.

## Decision
- All exposure converts to **cigarette-equivalents (CE)**.
  - 1 cigarette = 1 CE.
  - Air: **22 µg/m³ PM2.5 averaged over 24h ≈ 1 CE** (Berkeley Earth rule of thumb).
- The model uses **PM2.5 concentration**, not an AQI index. AQI scales differ by country (US EPA, India NAQI, …), so AQI is only a display value.
- Recovery rates follow published timelines where they exist (see the [model spec](../lung-model.md)).
- A visible **"estimate, not medical advice"** disclaimer appears wherever health numbers are shown.

## Consequences
- Messages stay simple: "today's air ≈ 4 cigarettes".
- Example: US AQI 200 ≈ 125 µg/m³ PM2.5 (2024 EPA scale) ≈ 5.7 CE/day, which is more than a 5-a-day smoking habit.
- The model is a heuristic. Its coefficients must be documented and easy to tune.
