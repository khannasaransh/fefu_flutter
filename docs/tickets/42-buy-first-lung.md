# 42: Try a lung for 7 days, then buy it once

**What to build:** A new user raises their lung for 7 days for free. After that it pauses until they buy it with one payment. It is then theirs for as long as it lives, with no subscription.

**Decisions** ([ADR-0035](../adr/0035-paying-for-a-lung.md))
- A paused lung does not die, get sick or age. The paused days do not count.
- Always free, also while paused: logging, today's air, help with cravings, quitline numbers, the memorial wall, export and delete.
- Lungs born before this version stay free until they die.
- Lungs are sold on Android and iPhone only. Other builds sell and lock nothing, so they are not published until this is decided for them.
- No discount timer, no notification about buying, and no sad lung that asks for money.

**Blocked by:** [14: Connect Supabase](14-connect-supabase.md), [29: Paid air data before earning money](29-paid-air-data.md), [41: Set up selling in both stores](41-set-up-selling.md)

**Status:** ready-for-agent

- [ ] Before the trial starts, the app says how long it lasts, what pauses afterwards and what the lung costs
- [ ] Before paying, the user sees that a lung can die and what the next one would cost
- [ ] The price shown is the store's own price in the user's currency, never a number written in the app
- [ ] After paying, the same lung goes on with all its records
- [ ] The server checks each purchase with the store before the lung is unlocked, and confirms it in time, so that Google does not refund it after 3 days
- [ ] A cancelled, failed or slow payment gives a clear message and never charges twice. A payment that arrives after the app was closed still unlocks the lung
- [ ] A bought lung works offline
- [ ] After a reinstall, "Restore purchase" brings back the right to a lung without paying again. The app says that the old records only come back with Google sign-in ([17](17-phone-sign-in.md))
- [ ] The server remembers which purchase belongs to a dead lung, so a reinstall does not bring a free one
- [ ] A refunded purchase pauses the lung and says why
- [ ] "Delete my data" says that the purchase stays with the store, and what little the server keeps about it
- [ ] Purchase events follow ticket [21](21-usage-analytics.md) and never say which lung it was, because that shows how many have died
- [ ] A full purchase, restore and refund are done with a test buyer on an Android phone, and on an iPhone or it is written down why not
- [ ] Tests cover the end of the trial, the pause, an existing lung, restore, refund, and no connection
- [ ] The privacy policy (`assets/privacy.md`) covers purchases, and what the server keeps about one after deleting
