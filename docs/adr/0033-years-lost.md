# ADR-0033: Years lost, the one headline number

**Status:** Accepted · 2026-12-23 · Changes how ADR-0008's metrics are shown, and details of ADR-0026, ADR-0030 and ADR-0032

## Context
Home, Plan, Trends and the comparison showed health and projected lifespan side by side. "73" and "76" say the same thing on two scales that look alike. 73 of 100 is abstract, and an age of 76 sounds fine although it is 4 years short.

## Decision
- **Years lost** says how the lung is doing: a full life in clean air minus the projected lifespan. Zero is perfect.
- **Always "at this rate".** It is a projection, and most of it comes back when the exposure stops. Never "this week cost you 3 years".
- **Only finished days count.** Today joins in at midnight. Before, the number dipped every morning, because an unfinished day has few cigarettes. The price is that a cigarette moves it only the next day; today's headline and the body still react at once.
- **The birth day counts as a usual day**, or as what was smoked if that is more. Otherwise someone who smokes 10 a day and joins at 8:00 would see 2 years, and 6.1 the next morning. The price: someone who stops on the very first day sees that day leave the number only after a week.
- **Below one year it is in months**, so that ordinary city air does not read as "0.7".
- **Health is shown by the lung's body.** Its number stays as a detail: on Home after a tap, or at the side of wide windows, and as the last chart on Trends. A critical lung is still announced in words, because low health can kill it.
- **Plan** says what an action wins back ("Get back 2.3 years") and ranks by it. **The comparison** shows the years lost under each lung, and speaks of health only when the years are the same.
- **Today's headline stays cigarette-equivalents** (ADR-0016). That is what was breathed; years lost is what it leads to.
- **Plan's forecast leaves out infections completely.** Before, one could still kill the lung in it, and chance alone would have turned 18 years lost into almost 50.

## Why not health
It moves slowly after a small change: one cigarette fewer a day adds about 0.7 points in a week. Its curves are also our own judgement, while 20 minutes a cigarette is a published figure ([model spec](../lung-model.md)).

## Consequences
- The projection now skips today, but it does not feed back into damage or death. No lung can die or revive because of it, so the model version stays 1.
- The number follows the last 7 finished days, so a clean week brings it close to zero while health is still healing. The body and the mood show that.
- The store pictures show the old screens until they are made again (`store/README.md`).
