# 33: Weekly summary

**What to build:** Once a week the user gets a short look back: how the lung changed, how much came from smoking and how much from the air, and one thing that helped. It can be shared with the share card, and so can a comparison.

**Blocked by:** [03: What if I smoked a different amount?](03-compare-smoking.md), [32: Share card for progress and achievements](32-share-card.md)

**Decided:** [ADR-0048](../adr/0048-weekly-summary.md)

**Status:** done (2026-12-25)

- [x] The summary shows the change in years lost (ADR-0033), cigarettes smoked, the dose from the air, and the best day
- [x] It says fairly what caused a change, so a week of bad air is not blamed on the user
- [x] A week with too little data says so instead of guessing
- [x] Earlier weeks can be looked back on
- [x] The summary and a comparison can both be shared, with the same privacy switches as other cards
- [x] Tests cover a better week, a worse week and a first, incomplete week
