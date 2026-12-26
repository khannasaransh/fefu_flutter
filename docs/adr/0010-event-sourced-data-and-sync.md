# ADR-0010: Append-only records; lung state recalculated; phone is the location source

**Status:** Accepted · 2026-12-22 · Reached milestones are stored too: [ADR-0038](0038-reached-milestones.md) · Two exceptions, deleting everything: [ADR-0042](0042-export-and-delete.md), and giving up a lung for another one when signing in: [ADR-0044](0044-google-sign-in.md), which also has the rules for several phones

## Decision
- Only **raw, append-only records** are stored: smoke logs, smoke-free confirmations, catch-up counts, location samples, onboarding/settings changes, lung starts and deaths.
- **Lung state is never stored as the source of truth.** It is recalculated the same way every time from the records plus air-quality history. It may be cached locally for speed.
- **Local database: drift** (SQLite; also runs on web).
- **Sync:** custom push/pull of append-only rows to Supabase Postgres. Rows are never edited, so devices cannot conflict. Some rows are written by themselves and have the same id on every phone: a payment, a death, a milestone. Two phones can note the same one at different times, before either has sent it. Then the one that reached the server first counts everywhere (2026-12-26).
- **Location source:** the **phone** is the primary device. Only mobile devices add location samples; desktop and web use the latest synced location.

## Consequences
- Changing the damage formulas never needs a data migration. Each lung keeps the model version it was born with, so a change cannot kill or revive an existing lung.
- Each record needs a stable id (UUID) and a device timestamp, plus the time zone for working out which day it belongs to.
- Recalculation has to stay fast over years of records. Periodic snapshots (checkpoints) can be added later without changing this design.
