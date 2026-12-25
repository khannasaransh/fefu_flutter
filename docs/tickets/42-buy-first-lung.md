# 42: Try a lung for 7 days, then buy it once

**What to build:** A new user raises their lung for 7 days for free. After that it pauses until they buy it with one payment. It is then theirs for as long as it lives, with no subscription.

**Decisions** ([ADR-0035](../adr/0035-paying-for-a-lung.md))
- A paused lung does not die, get sick or age. The paused days do not count.
- Always free, also while paused: logging, today's air, help with cravings, quitline numbers, the memorial wall, export and delete.
- Lungs born before this version stay free until they die.
- Lungs are sold on Android and iPhone only. Other builds sell and lock nothing, so they are not published until this is decided for them.
- No discount timer, no notification about buying, and no sad lung that asks for money.

**Blocked by:** [14: Connect Supabase](14-connect-supabase.md), [29: Paid air data before earning money](29-paid-air-data.md), [41: Set up selling in both stores](41-set-up-selling.md)

**Decided while building:** [ADR-0052](../adr/0052-how-buying-works.md)

**Status:** ready-for-human. Built on 2026-12-25 and switched off (`SELL_LUNGS` in `server.json`), until tickets 29 and 41 are done

- [x] Before the trial starts, the app says how long it lasts, what pauses afterwards and what the lung costs
- [x] Before paying, the user sees that a lung can die and what the next one would cost
- [x] The price shown is the store's own price in the user's currency, never a number written in the app
- [x] After paying, the same lung goes on with all its records
- [x] The server checks each purchase with the store before the lung is unlocked, and confirms it in time, so that Google does not refund it after 3 days
- [x] A cancelled, failed or slow payment gives a clear message and never charges twice. A payment that arrives after the app was closed still unlocks the lung
- [x] A bought lung works offline
- [x] After a reinstall, "Restore purchase" brings back the right to a lung without paying again. The app says that the old records only come back with Google sign-in ([17](17-phone-sign-in.md))
- [x] The server remembers which purchase belongs to a dead lung, so a reinstall does not bring a free one
- [x] A refunded purchase pauses the lung and says why
- [x] "Delete my data" says that the purchase stays with the store, and what little the server keeps about it
- [ ] Purchase events follow ticket [21](21-usage-analytics.md) and never say which lung it was, because that shows how many have died
- [ ] A full purchase, restore and refund are done with a test buyer on an Android phone, and on an iPhone or it is written down why not
- [x] Tests cover the end of the trial, the pause, an existing lung, restore, refund, and no connection
- [x] The privacy policy (`assets/privacy.md`) covers purchases, and what the server keeps about one after deleting

**Purchase events:** what they may say is in ticket [21](21-usage-analytics.md). They are built with it, because the app has no analytics yet.

**Not tried with a real payment yet.** That needs the items, a test buyer and the server's keys from ticket [41](41-set-up-selling.md), an app in a Google Play test track, and for the iPhone a build made on a Mac ([27](27-iphone-build.md)). Everything else was tested with made-up stores. When it can be tried, do all of these, on Android and iPhone:

- buy in the free days, and with a paused lung
- go back from the payment screen, and use the test card that declines
- use the slow test card, close the app, and open it once the payment arrived
- install the app again and use “Restore purchase”
- refund the payment with the entitlement removed, and see the lung pause within a day
- after 3 days, check that Google Play has not given the money back by itself
