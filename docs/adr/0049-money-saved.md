# ADR-0049: What smoking less has saved

**Status:** Proposed · 2026-12-25 · Extends ADR-0003 and ADR-0021 · Ticket [34](../tickets/34-money-saved.md)

## Context
Money is a reason to stop that many people have. The app knows what a smoker smoked before and what they log now. It only lacks the price.

## Decision

**What is asked**
- The price of a pack, how many are in it, and the currency. All of it is optional, in Settings or from the tile in Trends. It can be changed and removed there.
- The currency is suggested from the user's country, which the app has for the AQI scale. Where the country is not known, the user picks one.
- The number of cigarettes in a pack is not filled in. Packs of 10 are common in India, and a wrong 20 would halve the savings without anyone noticing. Single cigarettes are a pack of 1.
- The sheet shows the price of one cigarette, so that "9.500" for "9.50" is noticed.
- No plus and minus buttons (ADR-0030): a price is not reached in steps.
- Only for people who have ever said that they smoke.

**What counts**
- **Against the start.** Each day is held against the first number of cigarettes on a typical day. One that is lowered later changes nothing, or cutting down would erase its own savings. Another number on that same first day corrects the first one, because records can't be deleted.
- **Only days with an answer.** An answer about days away (ADR-0018) is one, too. Someone whose typical day is now none isn't asked in the evening, so their days count as smoke-free, as in ADR-0038.
- **Only finished days,** as with the years lost (ADR-0033). The first day doesn't count: part of it was over.
- **Days with more count against days with fewer.** Otherwise someone who smokes as much as ever, but unevenly, would seem to save money.
- **Through all lungs.** The money is the user's, not the lung's.

**A new price**
- Counts from its day on. What was saved before stays as it was.
- The first price also covers the days before it. Someone who enters it after a smoke-free month sees that month.
- **Removing the price forgets all of them.** The next one is a first price again. That is the way to correct a wrong price for days that are over, and the sheet says so.
- Currencies are never converted or added up: "€4 and ₹50". When more was smoked overall, none of them shows savings.

**What it says**
- One tile in Trends: "₹2,400 saved", since when, and against what. From a hundred on there are no decimals.
- **More cigarettes than before show no savings and no loss.** The tile says what each cigarette fewer saves.
- Not on Home, in a notification or on a share card. There it would compete with the years lost, and it tells others that someone smokes.

## Consequences
- A new record, `packPrice`. An older version of the app ignores it. It is in the export, and the privacy policy names it.
- Days with far more cigarettes hide later savings until those have made up for them. The tile does not say why.
- A wrong number of cigarettes at the start can only be corrected on that first day. After that, all savings are held against it.
- Someone who said they have stopped, starts again and does not say so goes on saving, as with smoke-free days.
- The table of currencies is part of the app. Names, signs and decimals come from the Unicode CLDR 48, countries from Windows. A country that changes its currency needs an update.
- Showing money saved is not the same as paying people to stop, which is what helps in trials ([research](../research/quit-plan.md)).
