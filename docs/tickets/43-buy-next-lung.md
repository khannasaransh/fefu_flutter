# 43: A new lung after a death

**What to build:** When a lung dies of a crisis, the user can buy a new one at the next price. When it dies of old age, the new one is free. From the fourth bought lung on, the price stays the same.

| Bought lung | Price in packs |
|---|---|
| 1st | 2 |
| 2nd | 4 |
| 3rd | 7 |
| 4th | 15 |
| Every one after that | 15 |

**Decisions** ([ADR-0035](../adr/0035-paying-for-a-lung.md))
- A bought lung that dies of a crisis within 30 days of being bought is replaced for free, once per purchase. The next price does not go up.
- A lung that was never bought, because it was in its trial or older than the prices, does not count. The next one is the first bought lung.
- A new lung has no second trial. It starts when it is bought.
- The memorial comes first and the price after it. The two are never on the same page.

**Blocked by:** [42: Try a lung for 7 days, then buy it once](42-buy-first-lung.md)

**Decided while building:** [ADR-0052](../adr/0052-how-buying-works.md)

**Status:** ready-for-human. Built on 2026-12-25 and switched off with ticket 42. A real payment is still to be tried, also of a fifth and a sixth lung

- [x] After a crisis the user sees the next price, and can also choose "Not now"
- [x] After "Not now", everything that is always free still works, and a lung can be bought later at the same price
- [x] Without a living lung, the user can still export and delete their data ([ADR-0042](../adr/0042-export-and-delete.md))
- [x] After old age, or as a free replacement, the new lung starts without the store
- [x] The next price can be seen in Settings at any time
- [x] From the fourth lung on, the app says that the price no longer goes up
- [x] A fifth and a sixth lung can be bought. The server remembers each one, because the store does not
- [x] When a lung is critical, the app talks about health and help, never about money
- [x] No text suggests logging fewer cigarettes, or says that paying helps people quit
- [x] The price step is the same after a reinstall and on a new phone with the same store account
- [x] The new lung starts healthy, and the settings carry over (ADR-0018)
- [x] Time without a lung does not count as an absence
- [x] Tests cover each step, old age, a death on day 30 and day 31, a second death after a free replacement, and a death during the trial
