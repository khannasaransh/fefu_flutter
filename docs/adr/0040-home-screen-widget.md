# ADR-0040: A home-screen widget on Android

**Status:** Proposed · 2026-12-24 · Extends ADR-0021 · Ticket [30](../tickets/30-home-screen-widget.md)

## Context
The user wants to see the lung and today's dose without opening the app. The app works everything out from its records (ADR-0010) and only fetches air while it is open. A widget stays on the screen for hours or days after that.

## Decision
- **The app makes the words and the picture, Android only shows them.** All sums, words and drawing stay in one place, in Dart. The app sends them after every change and every refresh, also when there is no widget yet.
- **Two pages at once:** one for today, and one for any other day. The phone's own calendar decides, so it is right after a flight, too. An alarm looks again at midnight, or up to 10 minutes later. It never wakes the phone, needs no permission, and starts no Flutter code.
- **Never old air as new:**
  - It always says when it was last updated.
  - When newer air is overdue, for example without a connection, it says "Air from 9:05", or "Latest known air" if that was on an earlier day. Home says so only when a day has no data of its own.
  - After midnight the dose is gone: "How is Puff today?", with the date of the last update.
- **The lung's last picture stays** after midnight, because the date is beside it.
- **After a death** it says so, without a lung or a dose. The memorial is in the app.
- **It only shows.** Every touch opens Home. ADR-0003 had one-tap logging in mind here; a cigarette logged by accident would harm the lung.
- **A critical lung is said in words** in place of "today", as everywhere (ADR-0033). One row has no such line, so there it is said above the dose, without the name.
- **No "estimate, not medical advice":** there is no room for it. The ≈ stays, and the label is on Home, one touch away.
- **Three layouts:** the lung above its words, beside them, or small in one row.
- **Not on the lock screen,** where others could read it. Android 16 and later respect this.

## Consequences
- While the app is closed, the dose stands still until midnight. New air for the last known place would need background work, but no location in the background ([ADR-0043](0043-no-background-location.md)). No ticket plans it yet.
- "Delete my data" has to clear the widget too (ticket [15](../tickets/15-export-and-delete-data.md)). The app without a lung already does that when it opens.
- The iPhone widget needs its own layout in Swift, but can use the same words and picture.
- With the largest text in the smallest size, the words take the place of the lung.
