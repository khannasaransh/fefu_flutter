# ADR-0006: All six Flutter platforms, local SQL + Supabase

**Status:** Accepted · 2026-12-21

## Decision
- Targets: **Android, iOS, web, macOS, Windows, Linux.**
- **Local storage:** a SQL database on the device (drift, see ADR-0010).
- **Backend:** Supabase.

## Consequences
- Every platform catches up on places and air when the app is opened. There are no location samples in the background (ADR-0043).
- Location support differs by platform. Linux has the weakest support, so the manual-city fallback (ADR-0004) is essential there.
- Sync and multi-device: ADR-0010. Auth: ADR-0012.
