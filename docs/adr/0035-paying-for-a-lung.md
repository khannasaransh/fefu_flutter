# ADR-0035: Paying once for a lung

**Status:** Accepted · 2026-12-24 · Changes what ADR-0018 says about a new lung · Tickets [41](../tickets/41-set-up-selling.md), [42](../tickets/42-buy-first-lung.md) and [43](../tickets/43-buy-next-lung.md)

## Context
The owner wants a one-time payment for a lung, about 2 packs of cigarettes in the user's country, and a higher price each time a lung dies. The [research](../research/lung-pricing.md) looked at pack prices, store rules and how often our lungs die.

- Below about 25 cigarette-equivalents a day almost no lung dies in its first year, so buying again brings in little.
- A price that keeps doubling would fall on the heaviest smokers: about $300 in a year for someone at 40 a day.
- Every lung dies of old age in the end, also in clean air.

## Decision

**The price**
- **The price goes up in gentle steps:** 2, 3, 5 and 8 packs. After four bought lungs, new ones are free. Nobody pays more than 18 packs in total.
- **Old age is free.** Only a death by crisis (ADR-0022) leads to the next price.

**The rules around it**
- The first 7 days are free. Then the lung pauses until it is bought.
- A lung that dies of a crisis within 30 days of being bought is replaced for free, once per purchase.
- Help with quitting, logging, today's air, the memorial wall, export and delete are always free.
- Lungs from before the prices stay free until they die.
- The price is a fixed store price for each country. It starts at 2 packs of the most sold brand, no higher than about US$30. India uses packs of 10.
- Lungs are sold on Android and iPhone only. Web and desktop builds are not published until this is decided for them.
- Each of the four lungs is its own one-time item, so the store remembers what was bought.
- No pressure to buy, and no claim that paying helps people quit.

## Consequences
- The first public release costs money, so the paid air data (ADR-0011, ticket [29](../tickets/29-paid-air-data.md)) has to be in place before it.
- One payment has to cover up to 6 years of air data and server costs.
- Logging fewer cigarettes can now save money. That makes honest logs less certain, and the cap and the free old age only soften it.
- Infections are partly chance and tuned for the game (ADR-0022), so a user can pay because of bad luck. The 30 days soften that too.
- The server has to know which purchases belong to dead lungs. The lung's state is still worked out from records (ADR-0010).
- Apple may question the rising price. If it does, the later steps go first.
