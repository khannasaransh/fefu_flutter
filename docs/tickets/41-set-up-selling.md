# 41: Set up selling in both stores

**What to build:** Google Play and the App Store need payment and tax accounts, and the lungs with a price for each country, before the app can sell anything. Only the owner can accept the terms and enter bank details.

First prices to enter ([ADR-0035](../adr/0035-paying-for-a-lung.md), [research](../research/lung-pricing.md)):

| | 1st lung (2 packs) | 2nd (4) | 3rd (7) | 4th and later (15) |
|---|---|---|---|---|
| India | ₹269 | ₹539 | ₹939 | ₹2,019 |
| US | $19.99 | $39.99 | $69.99 | $149.99 |
| Germany | €16.99 | €33.99 | €59.99 | €127.99 |
| UK | £22.99 | £45.99 | £80.99 | £172.99 |
| Australia | A$44.99 | A$89.99 | A$157.99 | A$337.99 |

**Blocked by:** [18: Confirm the app ID, name and icon](18-confirm-id-name-icon.md), [23: Sign release builds](23-release-signing.md)

**Status:** ready-for-human

- [ ] Payment, bank and tax details are complete in both stores, or it is written down that iPhone sales come later
- [ ] The lower fee for small developers is applied for in both stores
- [ ] Four one-time items exist, one for each of the first four lungs, and one item that can be bought again, for every later lung at the price of the fourth
- [ ] The free "7-day Trial" item that Apple asks for exists
- [ ] The countries for the launch are chosen, and each has its own prices for all five items
- [ ] For countries not in the table, the first price is 2 packs of the most sold brand, no higher than about US$30. The others are 2, 3.5 and 7.5 times that
- [ ] Current pack prices are checked for each launch country, because India's changed several times in 2026
- [ ] Test buyers are set up in both stores
- [ ] The keys that let the server check purchases are on the server only, not in the repository or the app
- [ ] Someone who knows tax and consumer law has looked at the plan, including refunds
