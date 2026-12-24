# 41: Set up selling in both stores

**What to build:** Google Play and the App Store need payment and tax accounts, and the four lungs with a price for each country, before the app can sell anything. Only the owner can accept the terms and enter bank details.

First prices to enter ([ADR-0035](../adr/0035-paying-for-a-lung.md), [research](../research/lung-pricing.md)):

| | 1st lung (2 packs) | 2nd (3) | 3rd (5) | 4th (8) |
|---|---|---|---|---|
| India | ₹269 | ₹399 | ₹679 | ₹1,079 |
| US | $19.99 | $29.99 | $49.99 | $79.99 |
| Germany | €16.99 | €25.99 | €42.99 | €69.99 |
| UK | £22.99 | £34.99 | £57.99 | £91.99 |
| Australia | A$44.99 | A$67.99 | A$112.99 | A$179.99 |

**Blocked by:** [18: Confirm the app ID, name and icon](18-confirm-id-name-icon.md), [23: Sign release builds](23-release-signing.md)

**Status:** ready-for-human

- [ ] Payment, bank and tax details are complete in both stores, or it is written down that iPhone sales come later
- [ ] The lower fee for small developers is applied for in both stores
- [ ] Four one-time items exist, one for each lung. None is an item that can be bought again and again
- [ ] The free "7-day Trial" item that Apple asks for exists
- [ ] The countries for the launch are chosen, and each has its own prices for all four lungs
- [ ] For countries not in the table, the first price is 2 packs of the most sold brand, no higher than about US$30. The others are 1.5, 2.5 and 4 times that
- [ ] Current pack prices are checked for each launch country, because India's changed several times in 2026
- [ ] Test buyers are set up in both stores
- [ ] The keys that let the server check purchases are on the server only, not in the repository or the app
- [ ] Someone who knows tax and consumer law has looked at the plan, including refunds
