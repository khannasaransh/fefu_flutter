# ADR-0014: Evidence-based mitigation actions

**Status:** Accepted · 2026-12-22

## Decision
- **Indoor/outdoor split:** a "hours outside on a typical day" setting divides each day's air exposure into outdoor and indoor parts.
- **N95 log:** "Wore an N95 outside today" (a record) reduces that day's **outdoor** air dose by a documented factor.
- **Purifier setting:** "Home has an air purifier" reduces the **indoor** air dose by a documented factor.
- No actions without solid evidence (e.g. no "exercise heals your lung").

## Consequences
- This refines ADR-0004, which modelled no indoor/outdoor difference.
- The reduction factors (and an indoor-vs-outdoor PM2.5 ratio) must be sourced and written into the model spec.
- Mitigation settings live in Settings, not onboarding.
