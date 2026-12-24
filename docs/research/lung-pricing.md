# Paying once for a lung

**Status:** Research · 2026-12-24 · The owner chose free old age, and steeper steps than suggested here (2, 4, 7, then always 15 packs): [ADR-0035](../adr/0035-paying-for-a-lung.md) · Affects [ADR-0011](../adr/0011-air-quality-via-edge-function.md), [ADR-0018](../adr/0018-absence-and-rebirth.md), [ADR-0022](../adr/0022-crisis-death.md) and ticket [29](../tickets/29-paid-air-data.md)

The owner's idea: a lung is bought once. When it dies the user can buy another, and each one costs exponentially more. The first costs about 2 packs of cigarettes in the user's country.

Marks: **[C]** read on the official page or measured here. **[L]** seen only in a search result.

## Short answer

1. **Two packs is a good first price in most countries:** ₹269 in India, $19.99 in the US. In the UK and Australia it needs a cap.
2. **Count on the first sale only.** Almost no lung dies in its first year, so buying again will bring in very little.
3. **The rising price falls almost only on the heaviest smokers.** Raise it gently (2, 3, 5, 8 packs) and stop there.
4. **Charge again after a crisis, not after old age.** Every lung dies of old age in the end, even in perfectly clean air.
5. **Let people try it first**, and keep help with quitting free.

## How often would someone buy again?

Measured with our own lung model (`packages/lung_model/tool/crisis_rate.dart`, 1,000 lungs per dose, start age 30) and the table in the [model spec](../lung-model.md) [C]:

| Cigarette-equivalents a day | Dead of a crisis within 30 / 90 / 365 days |
|---|---|
| 20 or less | 0% / 0% / 0% |
| 25.7 (20 cigarettes in very bad air) | 0% / 0% / 0.04% |
| 30 | 0.3% / 2% / 42% |
| 35 | 11% / 49% / 100% |
| 40 | 41% / 91% / 100% |

Without a crisis a lung dies of old age, after this many real years:

| User's age | Clean air | 20 a day |
|---|---|---|
| 18 | 6.2 | 4.9 |
| 30 | 5.0 | 3.9 |
| 45 | 3.5 | 2.7 |
| 60 | 2.0 | 1.6 |

What follows:
- **One payment has to cover years** of air data and server costs.
- **Someone at 40 a day could pay four times in a year.** With doubling from $19.99, that is about $300.
- **A 60-year-old in clean air would pay again after 2 years** for doing everything right.
- **Chance plays a part.** Infections are random, and their strength is tuned for the game (ADR-0022). Paying because of bad luck will feel unfair.
- **It rewards lying.** Logging fewer cigarettes keeps the lung alive and saves money. That damages the one thing the app needs, an honest log.

## What a pack costs

| Country | Most sold brand, 20 cigarettes, July 2024 (WHO) [C] | Newer price | Two packs |
|---|---|---|---|
| India | ₹190 | ₹270: a 10-pack of Gold Flake Premium went from ₹95 to ₹135 during 2026 [L] | ₹270 for 10-packs, ₹540 for 20-packs |
| US | $8.91 | $10.15 on average, early 2026 [L] | $20.30 |
| UK | £13.40 | | £26.80 (about US$34) |
| Australia | A$37.56 | | A$75.12 (about US$49) |
| Germany | €8.70 | | €17.40 |
| Japan | ¥600 | | ¥1,200 |
| Brazil | R$8.50 | | R$17.00 |
| Indonesia | Rp 40,000 | | Rp 80,000 |
| Pakistan | Rs 230 | | Rs 460 |
| South Africa | R47.70 | | R95.40 |

India's prices rose a lot after a new tax in February 2026, so the WHO figure is too low there. Marlboro prices on [Numbeo][numbeo] are higher ($5.17 in India, $39.01 in Australia), but it is seldom the most sold brand.

## Is two packs the right price?

- **US:** other quit apps list lifetime prices of about $35 to $80 [L]. $19.99 is below all of those we saw.
- **India:** paying users in India and Southeast Asia bring in about $14 in their first year, against $32 in North America [L]. One guide gives ₹49 as a typical small in-app price in India [L]. ₹269 is a real decision there; ₹540 is a risk. That is why we suggest two 10-packs.
- **UK and Australia:** tobacco tax makes packs very expensive. US$49 for a first lung is hard to justify, so cap it.

### Suggested prices

Each step is the first price times 1.5, 2.5 and 4, rounded to a store price.

| | 1st lung (2 packs) | 2nd (3) | 3rd (5) | 4th (8) |
|---|---|---|---|---|
| India | **₹269** | ₹399 | ₹679 | ₹1,079 |
| US | **$19.99** | $29.99 | $49.99 | $79.99 |
| Germany | **€16.99** | €25.99 | €42.99 | €69.99 |
| UK (capped) | **£22.99** | £34.99 | £57.99 | £91.99 |
| Australia (capped) | **A$44.99** | A$67.99 | A$112.99 | A$179.99 |

After the fourth, every new lung is free. The most anyone can pay is 18 packs.

**Compared with doubling** (2, 4, 8, 16 packs): the fourth lung would be $159.99 in the US and the sixth $639.99. Google Play stops at $999.99 or ₹84,000 [C].

**What is left for us:** of ₹269, about ₹194 after 18% GST and a 15% store fee. Of $19.99, about $17 before other taxes. Both assume the lower fee for small developers, which has to be applied for.

## What the stores say

| Rule | What it means here |
|---|---|
| Google: digital items, including extra lives, must use [Play billing][gpay] [C] | No own payment page inside the Android app. Apple has the same rule (3.1.1) |
| Google: price and terms must be [clear][gpay] [C] | Say before the first purchase that a lung can die and what the next one costs |
| Google: purchases must be confirmed [within 3 days][gbill] or they are refunded [C] | The server checks and confirms every purchase |
| Apple rejects "irrationally high prices" and "manipulative practices" ([intro to 3, and 5.6][apple]), read in a summary only | No open-ended price rise, no countdown, no sad lung asking for money |
| Apple: a free trial of a one-time purchase is a [free item named "XX-day Trial"][apple] that says what ends and what it will cost, read in a summary only | Build the trial that way |

No rule we found forbids charging again after a death. It is a review risk, not a ban. India's 2023 rules against dark patterns also cover false urgency and shaming people into a purchase [L].

## Does paying help people quit?

Perhaps, but there is no proof for this model. The nearest evidence is a [US trial with 2,538 people][halpern] [L]. When people had to put down their own $150, only 13.7% took part, against 90% when they were simply rewarded. Overall more people quit with rewards (15.7% against 10.2%). There the money was given back to those who quit; here it is not. So **asking for money first turns most people away**, and the app must not claim that paying helps.

One yearly report found that 10.7% of downloads pay when an app asks at once, against 2.1% when most of it is free [L]. Those are subscriptions, and apps that ask at once differ in other ways too.

## Suggested rules

1. **The first 7 days are free.** Then the lung pauses until it is bought. It does not die.
2. **A crisis** moves the next price up one step. **Old age** gives a new lung for free.
3. **A lung that dies of a crisis within 30 days** of being bought is replaced for free, once per purchase.
4. **The next price is always shown** before buying, and in Settings.
5. **Always free:** logging, today's air, help with cravings, quitline numbers, the memorial wall, export and delete.
6. **No pressure:** no discount timer, no notification about buying, no begging lung.
7. **Four separate one-time items**, not one item bought again and again. The store then remembers what the user owns, also after a reinstall. The server has to remember which purchase belongs to a dead lung, or a reinstall would bring a free one.
8. **People who had a lung before prices came** keep it for free until it dies.

Rule 1 matters most for sales and rules 2 and 3 for trust. None has been tested with users.

## Limits

- Prices marked [L] come from search results and news, not from an official list.
- Nobody was asked what they would pay. Try at least two first prices in India before settling.
- The number of people who smoke 30 or more a day in India was not found.
- Tax, consumer law and the refund rules need a person who knows them.
- The app only sells on phones here. Web, Windows and Linux have no store payment in Flutter's own [purchase plugin][iap].

## Sources

- WHO country profiles 2025: [India][who-in], [US](https://cdn.who.int/media/docs/default-source/country-profiles/tobacco/gtrc-2025/tobacco-2025-usa.pdf). The other countries have the same address with their own code
- India 2026: [second price rise][fpj], [the ₹95 starting price](https://indianopinion.org/itc-raises-gold-flake-premium-price-to-rs-135-per-pack/)
- US 2026: [average by state](https://worldpopulationreview.com/state-rankings/cigarette-prices-by-state)
- Other apps: [QuitNow! PRO](https://apps.apple.com/us/app/id483994942), [QuitNow Smoking](https://apps.apple.com/us/app/-/id6768372199), [Smoke Free: Breathe Out](https://apps.apple.com/us/app/smoke-free-breathe-out/id6741939598)
- What users pay: [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps), [₹49 in India](https://regionalpricecalculator.com/blog/google-play-pricing-strategy.html)
- Google: [price limits by country](https://play.google.com/supported-locations?hl=en), [service fees](https://support.google.com/googleplay/android-developer/answer/112622?hl=en)
- India's [rules on dark patterns](https://www.mondaq.com/article/1844140/ccpas-guidelines-on-dark-patterns-an-overview)

[who-in]: https://cdn.who.int/media/docs/default-source/country-profiles/tobacco/gtrc-2025/tobacco-2025-ind.pdf
[fpj]: https://www.freepressjournal.in/business/cigarettes-get-costlier-again-itc-hikes-gold-flake-premium-price-to-135-per-pack-in-second-revision-of-2026
[numbeo]: https://www.numbeo.com/cost-of-living/country_price_rankings?itemId=17&displayCurrency=USD
[gpay]: https://support.google.com/googleplay/android-developer/answer/9858738?hl=en
[gbill]: https://developer.android.com/google/play/billing/integrate
[apple]: https://developer.apple.com/app-store/review/guidelines/
[halpern]: https://pmc.ncbi.nlm.nih.gov/articles/PMC4471993
[iap]: https://pub.dev/documentation/in_app_purchase/latest/
