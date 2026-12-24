# ADR-0004: Exposure from coarse location + air-quality API

**Status:** Accepted · 2026-12-21

## Context
Exposure should follow the user when they travel. Continuous background GPS is battery-heavy, needs a sensitive permission and gets extra store review.

## Decision
- Take a **coarse (city-level) location sample** when the app opens, plus a **best-effort periodic background fetch** where the platform allows it.
- Fallback: the **user picks a city by hand** if location is denied or unavailable.
- Only a user who asks to be found sees a question about location. The sample when the app opens never shows one: on Android, closing Google's question reopened the app, which asked again, without end.
- Default data source: **Open-Meteo Air Quality API** (hourly PM2.5 per coordinate, no API key). Licensing: see ADR-0011.
- Indoor vs outdoor time: replaced by ADR-0014.

## Consequences
- Web and desktop cannot run background fetches. They update only when the app is open.
- A location holds until the next sample. See the [model spec](../lung-model.md).
