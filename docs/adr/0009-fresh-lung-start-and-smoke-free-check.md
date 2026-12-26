# ADR-0009: Every lung starts healthy; evening smoke-free check-in

**Status:** Accepted · 2026-12-22 · What a day without an answer counts was changed in [ADR-0055](0055-usual-day-and-air-so-far.md)

## Decision
1. **Starting state:** every new lung starts **fully healthy**, whatever the user's past habits. Onboarding does not ask about smoking history (years smoked, past city).
2. **Zero-tap days:** a smoker (baseline > 0) gets an evening **"Smoke-free today?"** prompt.
   - Confirmed: the day counts as 0 cigarettes.
   - Logged taps: the day counts as the logged number.
   - No taps and no answer by end of day: the day counts at the **baseline**.
   - Non-smokers (baseline 0) never get the prompt.

## Consequences
- The lung shows the effect of habits *from now on*, not past damage. Onboarding is shorter, but the first impression is less dramatic.
- The smoke-free confirmation is a stored record of its own (ADR-0010).
