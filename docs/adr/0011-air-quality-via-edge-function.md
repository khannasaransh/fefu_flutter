# ADR-0011: Air quality fetched through a Supabase server function

**Status:** Accepted · 2026-12-22 · Daily limits: [ADR-0041](0041-server-limits.md)

## Context
The app will earn money later. The free tiers of Open-Meteo and WAQI are **non-commercial only**.

## Decision
- The app never calls the air-quality provider directly. It calls a **Supabase server function (Edge Function)** that:
  - fetches hourly PM2.5 for each **map grid cell** (coarse location) and caches it in Postgres, shared by all users in that cell;
  - backfills past hours for gaps (when the app was closed);
  - hides which provider is used, so providers can be switched without an app update.
- Provider for now: **Open-Meteo** (free tier while the app makes no money).
- **Before any monetization**, switch to a commercial plan or provider.

## Consequences
- Supabase is needed from the start, even before user accounts exist (see ADR-0012).
- Grid-cell caching keeps provider calls low as the user count grows.
