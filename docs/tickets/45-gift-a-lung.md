# 45: Gift a lung

**What to build:** Someone buys a lung for another person and sends it as a gift card: a picture with a short message, a link and a code. The other person opens it in FeFu and gets a lung without paying.

**Decisions** ([ADR-0051](../adr/0051-gift-a-lung.md))
- A gift pays only for a first lung: for someone who has not bought a lung or used a gift yet. Being in the trial, or paused after it, is fine.
- It costs the same as a first lung (2 packs), however many lungs the giver has had.
- It works in every country, for now.
- An unused gift does not run out.

**Rules that already apply**
- The gift is sold through the store's own payment, on Android and iPhone only. Google requires this for digital items, and Apple for digital gift cards too ([Google](https://support.google.com/googleplay/android-developer/answer/9858738), [Apple 3.1.1](https://developer.apple.com/app-store/review/guidelines/)).
- Apple allows gifts of items sold in the app. They may only be refunded to the buyer, and not be exchanged. Read the current text again before building; Google's page says nothing about gifts.
- No pressure to buy, and no claim that a gift helps someone quit (ADR-0035).
- The card is made on the phone and sent with the phone's share menu, like the share card ([ADR-0047](../adr/0047-share-card.md)). The app does not ask for the other person's name, number or email address.

**Blocked by:** [41: Set up selling in both stores](41-set-up-selling.md), [42: Try a lung for 7 days, then buy it once](42-buy-first-lung.md), [43: A new lung after a death](43-buy-next-lung.md)

**Status:** ready-for-agent

**Buying and sending**
- [ ] Both stores have a gift item that can be bought again and again, with a price for each launch country
- [ ] Before paying, the giver sees the store's own price, that the gift is only for someone who has not bought a lung or used a gift yet, and that a lung can die
- [ ] The giver picks a design and can write a short message. The preview is the card itself
- [ ] The card shows a healthy sample lung, never the giver's own, and nothing about anyone's smoking
- [ ] The code is made on the server, only after it has checked the purchase with the store. It cannot be guessed, and wrong tries are limited
- [ ] If the app closes or the connection drops after paying, the gift is still there later. Nobody is charged twice
- [ ] The giver finds their gifts in Settings, can send a card again, and sees only "not used yet", "used" or "refunded"

**Receiving**
- [ ] The link opens FeFu, or the store page if it is not installed. Typing the code always works, also after installing
- [ ] In the trial or while paused, the same lung goes on with all its records. A new user can use the gift right after setting up
- [ ] Someone who cannot use it is told why. The code stays unused, so they can pass it on
- [ ] A code works once, also when two phones try it at the same moment
- [ ] A gifted lung counts as the first bought one: it works offline, the free replacement within 30 days counts from the day the gift was used, and the next price is that of the second lung
- [ ] A gift bought on Android works on an iPhone and the other way round
- [ ] A gifted lung comes back after a reinstall. "Restore purchase" cannot find it, because the receiver's store does not know it, so another way is found and explained

**Refunds, privacy and tests**
- [ ] A refund goes only to the giver. An unused code stops working; a used one pauses the lung and says why, without blaming the receiver
- [ ] The giver never learns how the lung is doing, whether it died, or who used the gift
- [ ] An unused gift still works after the giver uses "Delete my data", and the app says so before deleting
- [ ] The message is only in the picture and is not sent to our server
- [ ] The privacy policy (`assets/privacy.md`) and the store forms cover gifts, and what the server keeps about them
- [ ] Tests cover a used, wrong and refunded code, two phones at once, a receiver in the trial, paused, new, and with a bought lung, and no connection
- [ ] Buying, sending, using and refunding a gift is done with two test buyers on real phones
