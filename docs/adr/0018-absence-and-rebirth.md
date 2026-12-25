# ADR-0018: Catch-up after an absence; what carries over after a death

**Status:** Accepted · 2026-12-22 · A new lung can cost money: [ADR-0035](0035-paying-for-a-lung.md). “Not now” after a death: [ADR-0052](0052-how-buying-works.md)

## Decision
**Absence (smokers):** when the app is opened after **3 or more days** away, one question comes first: "Roughly how many a day while you were away?" The answer is stored as a catch-up record and replaces the baseline for those days. Air quality for those days is backfilled as normal.

**After a death:**
- The baseline and settings carry over.
- The dead lung goes on the **memorial wall** with its name, age reached, cause of death and dates.
- The new lung starts **fully healthy** (ADR-0009) and the user names it again.

## Consequences
- The simulation only counts records from the current lung's birth onward. Every lung birth and death is itself a record (ADR-0010).
