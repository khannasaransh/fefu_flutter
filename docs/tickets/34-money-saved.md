# 34: Money saved

**What to build:** A smoker who enters the price of a pack sees how much they have saved by smoking less than they used to.

**Blocked by:** None (can start immediately)

**Decided:** [ADR-0049](../adr/0049-money-saved.md)

**Status:** done (2026-12-25)

- [x] Price per pack, cigarettes per pack and currency can be set in Settings, and are optional
- [x] The currency is suggested from the user's country and can be changed
- [x] Savings compare what was smoked with the smoking baseline from the start, not with one lowered later
- [x] Smoking more than before shows no savings, without blame
- [x] Days without an answer do not count as savings
- [x] A new price counts from that day on and does not change the past
- [x] Tests cover fewer, more and missing days, and a price change
