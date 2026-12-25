# ADR-0045: Bad-air alerts from the server

**Status:** Proposed · 2026-12-25 · Replaces the background task of ADR-0015 · Extends ADR-0038, ADR-0039 and ADR-0041 · Ticket [22](../tickets/22-bad-air-alerts.md)

## Context
ADR-0015 planned a task on the phone that looks at the air while the app is closed. Phones often stop such tasks. A message from the server arrives without the app running, and the server has the air of every place already.

## Decision

**Which day is worth an alert**
- It is a **bad-air day** (a mean PM2.5 above 35.4 µg/m³), and
- its mean is **at least half more than the mean of the 7 days before**. At least 4 of those need data.

The second rule is for places where the air is always bad. This is what the rules would have told in the 83 days before 25 December 2026 (Open-Meteo):

| City | Bad-air days | Half more than the week before | Longest run |
|---|---|---|---|
| Delhi | 82 | 15 | 4 days |
| Lahore | 83 | 14 | 3 |
| Mumbai | 81 | 11 | 4 |
| Jakarta | 79 | 1 | 1 |
| Kraków | 17 | 10 | 3 |
| Bengaluru | 12 | 6 | 2 |
| London | 0 | 0 | 0 |

A smog that stays is told for some days. By then it is part of the week before, and the alerts stop by themselves. A quarter more instead of half would have told 27 days in Delhi, and up to 7 in a row in Kolkata and Lucknow.

**When**
- Once a day at most, between **9:00 and 12:00 by the sun** at the place, which follows from its longitude. No time zone has to be stored. Clocks are seldom behind the sun and up to three hours ahead of it, so it is daytime by them too.
- A phone that is switched off is not told any more after four hours.

**What it says**
- “Today’s air in Delhi is like 6 cigarettes”, for a whole day of it. It names the place, because the app learns of a trip only when it is opened ([ADR-0043](0043-no-background-location.md)). A position from the phone has no name, so there it says “where you last opened FeFu”.
- It never says what to wear. The owner dropped “Mask up”.
- A tap opens the lung with the air of today.

**2 a day at most**
- The alert is the **last in the order** of ADR-0039. The phone tells the server the days on which it already tells two things itself, and the server leaves those alone. So nothing has to be decided on the phone while the app is closed.
- When the app opens, it asks the server whether an alert came that day, and counts it. That day is then full, so switching alerts off and on brings no second one.

**What the server keeps**
- For each phone: its Firebase address, the full days, the last day it was told, and when the app last renewed it. The place is read from the user’s own records, so there is no second copy of it.
- The entry goes when the user turns alerts off, deletes their data, or when Firebase says that the address is gone. An entry that the app has not renewed for 270 days goes too: that is when Firebase gives up an address.
- At most 10 phones for one user.

**What Firebase gets**
- Nothing until the user has allowed notifications and has not switched alerts off. Automatic start is off in the Android manifest and in `Info.plist`.
- Then an address for the phone, and each message with the name of the place. No smoking, no health, no account.
- Turning alerts off, or deleting everything, deletes the address. When Firebase cannot be reached, the app tries again later. An app that was only uninstalled cannot do that, and Google keeps the address.

**Who is asked**
- On by default like the other types, but only after a yes to notifications. During onboarding, people who do not smoke are now asked too, because the air is what the app can tell them.
- **iPhone:** the switch appears once `IPHONE_ALERTS` in `server.json` is true. The owner sets that after uploading the push key (README).

**How it runs**
- The database starts the `alerts` function every hour, with a key that the database makes for itself and nobody sees.
- The function uses the same cache and the same daily limits as the app (ADR-0041). One user of a grid cell pays for its call, about one a day. If that one may ask for no more, the next one pays.
- It sends with a service account that may only send messages. The owner puts its key into Supabase.

## Consequences
- Web, Windows, macOS and Linux get no alerts.
- The phone can plan a second notification for a day while it has no connection. The server then does not know, and that day can have three.
- When a message is lost on the way, there is no second try that day. One alert too few is better than two.
- Where the calendar is a day ahead of the sun (Samoa, Tonga, eastern Kiribati), the days of phone and server do not fit together. The limit of two does not hold there.
- Every phone is looked at each hour. That is fine for thousands, not for hundreds of thousands.
- Android delays messages to phones that some makers put to sleep. An alert can come late, but not after four hours.
