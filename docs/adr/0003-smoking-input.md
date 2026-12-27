# ADR-0003: Smoking input = onboarding baseline + logging

**Status:** Accepted · 2026-12-21 · The home-screen widget got no logging, in ADR-0040 · What smoking less saves: [ADR-0049](0049-money-saved.md) · What set off a cigarette: [ADR-0050](0050-what-sets-it-off.md)

## Context
The lung needs cigarettes/day. Asking only once ignores changes in behaviour. Relying only on logging breaks when users forget to log.

## Decision
- **Onboarding** asks for a **smoking baseline** (cigarettes/day).
- **Smoke log:** one press per cigarette on the home screen (held, since ADR-0028), plus an optional "I smoked N today" catch-up.
- Days with no logged data fall back to the baseline.
- **More than 60 a day is asked about before it is saved** (since 2026-12-27): “200 cigarettes a day? That is an unusually high number.” It can be a typing mistake, which would age the lung by years. 60 is three packs of 20. This holds wherever a number is typed and saved: setup, today’s total, the usual amount in Settings, and the question after days away. Up to the usual amount, or to a total already given for today, nothing is asked. “What if?” saves nothing, so it does not ask.

## Consequences
- "No log" and "smoked zero" are told apart by the evening check-in (ADR-0009).
- A home-screen widget for one-tap logging is a natural later addition.
