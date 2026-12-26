# ADR-0054: How gifts work

**Status:** Proposed · 2026-12-26 · Carries out ADR-0051 · Extends ADR-0052 and ADR-0047 · Ticket [45](../tickets/45-gift-a-lung.md)

## Context
[ADR-0051](0051-gift-a-lung.md) says who a gift is for and what it costs. This is about how it is paid, how the code works, and how a gifted lung comes back on a new phone.

## Decision

**Paying and the code**
- One more item in both stores, `lung_gift`, that can be bought again and again. It never counts for the lungs of whoever pays. If a store does not have it yet, lungs are still sold.
- **The server makes the code** once the store has confirmed the payment: 12 letters and numbers, without those that look alike. Small letters, spaces, and O for 0 are fine. There are 20 tries a day for each user.
- A gift that was paid when the app closed, or whose code got lost on the way, is found the next time. “Buy” then opens that one and takes no money.
- **Using a code is one step in the database,** so it works once, also when two phones try at the same moment. If only the answer got lost, the same user can try again.
- Before a code is used, the server asks the giver's store whether the money was given back. It also looks for that when the receiver opens the app, because the giver may never open it again.

**The card**
- A picture made on the phone: a healthy sample lung in one of four designs, a message, and the code. The message is not sent to the server and not kept as a record. Like every shared picture (ADR-0047), the last card stays in temporary files on the phone until the next one or “Delete my data”.
- **The link** goes along as text, because nobody can tap it on a picture. It opens a small page of ours (`web/gift/`) with a button that opens FeFu, or Google Play where it is missing. On the iPhone, the link to the App Store is still to be filled in, once FeFu has a page there. The code stands behind a # in the address, so it is not sent to whoever runs that page. Until the owner fills in `WEB_ADDRESS`, cards have only the code.

**Coming back on a new phone**
- The store does not know the receiver, so “Restore purchase” cannot help. The code from the card must not either: the giver and everyone in the chat know it.
- **The receiver gets a second code of their own,** shown when the gift is used and later in Settings. It works like “Restore purchase”: it brings back the right to a lung, and pauses the lung on the other phone. The old records only come back with Google sign-in.

**What each one sees**
- The giver: “Not used yet”, “Used” or “Refunded”, never by whom or how the lung is doing.
- The receiver of a gift that was paid back: that the lung stands still, and that they did nothing wrong.
- Giving is in Settings only, and nothing suggests it anywhere else. Using a code is also offered where a lung has to be bought, and mentioned once during setup.

- **Signing in with Google keeps gifts,** also when the lung on the phone or in the account is given up. No store could bring them back.
- **“Delete my data” is final for the giver:** “Restore purchase” brings back bought lungs, but not given gifts.
- A lung that is free for as long as it lives takes no gift, because that would waste it.

## Consequences
- Whoever loses their own code and never signed in with Google loses the gift when they get a new phone. The app says so when it shows the code.
- After “Delete my data” the giver's unused gifts still work, but cannot be shown again. The app says this first.
- **Apple may ask about the code.** Its rules allow gifts of items sold in the app, and digital gift cards paid through Apple, but forbid unlocking things with codes of one's own ([3.1.1](https://developer.apple.com/app-store/review/guidelines/), read on 2026-12-26). Every code here was paid through a store, and the notes for the reviewers say so. A gift bought on Android and used on an iPhone is the part most likely to be refused.
- On an iPhone, a payment that waits for a parent’s approval is not in Apple's list. Someone who taps “Buy” again in the meantime can pay for two gifts, as with a fifth lung (ADR-0052). Both codes then work, and Apple can refund one.
- Google's payments policy says nothing about gifts (read on the same day).
- The link needs one more tap on the page. Opening FeFu straight from the link would need files on the web address that name the signing keys of both stores.
- Real payments are not tried yet. That needs the owner's store accounts.
