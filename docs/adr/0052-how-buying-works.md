# ADR-0052: How buying a lung works

**Status:** Proposed · 2026-12-25 · Carries out ADR-0035 · Extends ADR-0010, ADR-0018, ADR-0021 and ADR-0042 · A sixth item, for gifts, in ADR-0054 · Tickets [41](../tickets/41-set-up-selling.md), [42](../tickets/42-buy-first-lung.md) and [43](../tickets/43-buy-next-lung.md)

## Context
[ADR-0035](0035-paying-for-a-lung.md) says what a lung costs and when. This is about how the app takes the money, how it knows what was paid, and what the user sees.

## Decision

**Paying**
- **Only the store on the phone:** Google Play Billing on Android and in-app purchase on iPhone. No other way to pay, and no service in between that would learn who buys.
- Five items: `lung_1` to `lung_4`, each bought once, and `lung_more`, which can be bought again and again. Apple also gets a free `trial_7_days`, because it wants a trial to be an item in its store.
- **Off until the owner switches it on:** `SELL_LUNGS` in `server.json`. While it is off, and always on the web and on computers, a new lung is free for life.
- The price on the screen is always the one from the store. If it cannot be reached, the app says so. The free days may still start then on Android, because nothing has to be paid for them. On iPhone the free item has to come from the store.

**Who owns which lung**
- **The server checks every payment with the store** before it counts, confirms it to Google Play (which gives the money back after 3 days otherwise), and looks for refunds about once a day while the app is used.
- Its answer is kept on the phone as a record. Which payment belongs to which lung is worked out from the records, like everything else (ADR-0010). So a bought lung needs no connection.
- A new lung says in its own record whether it has free days. One without that is free for life: it is older than the prices, or began where none are sold.
- **The free days are 7 times 24 hours.** After them the lung stands still: that time is left out when its life is worked out. It cannot age, get sick or die, and needs no answers. The user's own days go on: cigarettes, smoke-free days, triggers and money saved.
- The app tells the server which payments belong to a lung that died, or that was replaced for free. That cannot be taken back.
- **Before any money moves, the server has to answer, and reach the store itself.** The app first asks what is paid already, and stops if the price is not the one on the button any more. So nobody pays for something it could not unlock, or twice.

**Another phone, or a new install**
- Apple's numbers for payments can be guessed. So the phone also has to know the moment of the payment, each time, or the server gives it nothing.
- The app never takes over a purchase that counts for another account of ours by itself. It says that there is one.
- **"Restore purchase"** moves everything that this store account paid for. The lung on the other phone then pauses and says why.
- It gives the right to a lung, or the right price step. The records only come back with Google sign-in, and the app says so.
- The store forgets a `lung_more` once it is used. The server finds it again through the first four, which the store keeps.

**What the user sees**
- The terms and the price come before the free days, and all that can follow before paying: that a lung can die, and what the next one costs.
- On Home a paused lung looks calm, whatever its health was. A small card says that it is paused. The price is only on the page behind it.
- **Nothing asks for money by itself:** no notification, no countdown, no price on Home, on the memorial or beside a critical lung.
- After a death comes the memorial, and only then, on another page, a new lung with its price and "Not now".
- **After "Not now"** the app goes on without a lung: today's air, logging, help with cravings, slow breathing, if-then plans, Trends with the memorial wall, Settings. Weekly steps, the comparison and sharing need a lung.
- Settings shows until when a lung is free and what the next one costs.

**After "Delete my data"**
- The server keeps a row for each payment without the account: the store's number for it, the item, when it was paid, a random number that ties together what one store account bought, and what became of its lung. Without it a paid lung could not come back, and a dead one could come back for free.

## Consequences
- Someone can delete the app and start again with new free days, without "Restore purchase". The store account then still has its purchases, and the app says so as soon as they want to pay.
- A refund counts only when the payment is taken back as well. In the Play Console, the owner has to choose to remove the entitlement when refunding.
- A refund also takes back its step of the price, also when that lung died before.
- **Old age is free only after a bought lung.** One that was never bought, because it is older than the prices or in its free days, does not count (ticket 43). So after it the first one has to be bought, however it died.
- On iPhone a payment that a parent still has to agree to is not in Apple's list. Whoever taps "Buy" again meanwhile, from the fifth lung on, can pay twice if both are agreed to. The second payment then counts for a later lung.
- Google gives the money back if the app is not opened within 3 days after a slow payment arrived. The app says this when the payment is slow.
- A lung that is paid for later gets the days in between left out for good. Its weekly summary says so.
- An older version of the app ignores the new records and lets a paused lung live on. There is no such version outside: selling comes with the first release.
- Someone who signs in on the web with a paused lung sees it paused there and is sent to their phone to buy.
- Buying early costs the same, and the rest of the free days is gone then.
- Real payments need the owner's store accounts, so they are not tried yet (ticket 42).
