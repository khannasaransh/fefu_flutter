# ADR-0051: Gifting a lung

**Status:** Accepted · 2026-12-25 · Extends ADR-0035 · How it works in ADR-0054 · Ticket [45](../tickets/45-gift-a-lung.md)

## Context
The owner wants people to buy a lung for someone else and send it as a gift card. The price of a lung goes up after each crisis (ADR-0035), so a gift at a fixed price could become a way around that.

## Decision
- **A gift pays only for a first lung.** It is for someone who has not bought a lung or used a gift yet. That includes someone in the 7-day trial, or whose lung is paused after it.
- **It costs the same as a first lung,** 2 packs, however many lungs the giver has had.
- **It works in every country, for now.** The price is that of the giver's store.
- **An unused gift does not run out.**
- A used gift counts as the first bought lung. The next one after a crisis has the price of the second.
- It is sold through the store's own payment, as one item that can be bought again and again. The server makes the code and remembers whether it was used.
- The giver sees only whether a gift is unused, used or refunded, never by whom or how the lung is doing.

## Consequences
- Nobody can gift a lung to someone who has already bought one, also not after that lung died. The giver has to know this before paying, and an unused code can be passed on.
- A gift bought where lungs are cheap (₹269 in India) works where they cost more ($19.99 in the US). If codes are resold, this is the first rule to change, for new gifts only.
- Gifts that are never used stay open for good, so the server has to keep their codes, also after the giver deletes their data.
- Someone can start again with a new account to use another gift. The server cannot fully prevent that.
- The legal check in ticket [41](../tickets/41-set-up-selling.md) has to cover gift cards.
