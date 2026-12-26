# ADR-0047: A card to share

**Status:** Proposed · 2026-12-25 · Extends ADR-0021 and ADR-0038 · Two more kinds of card in ADR-0048 · The gift card in ADR-0054 · Ticket [32](../tickets/32-share-card.md)

## Context
People who cut down, or win back years, may want to show it. But how much someone smokes, and where they live, is private, and a picture that was sent cannot be taken back.

## Decision

**Two kinds of card**
- **Progress:** "Day 21. From 6.1 to 2.4 years lost, at this rate", since the start, in 30 days or in 7 days. From Trends.
- **An achievement:** a milestone that was reached (ADR-0038), such as "7 smoke-free days in a row", with its day. From the list in Trends, and from the news on Home where there is room for the button.

**What is on it**
- Always: that sentence, the lung as it is now in its look and backdrop with today's air, "FeFu", and "Estimate, not medical advice".
- **The city, the cigarettes and the lung's name only when turned on.** They are off each time, and no choice is remembered: another card goes to other people. The name is also left out of "won back 2 years".
- Someone who follows their location has no city in the app, only a rough area (ADR-0043). They pick one for the picture, and it is not kept.
- The numbers are those in Trends. Cigarettes are the mean of the same week that the years lost go by, and "about" stands before a usual amount that nobody logged.
- **The lung is not made to look better.** Someone who does not like how it looks today sees that before they share it.

**What is not offered**
- **Progress only when it is some:** at least a quarter of a year fewer lost than before, and visibly so. Less can be the weather or a wrong forecast. Otherwise there is no button.
- **Since the start only if it also beats going on as before** (ADR-0038). Otherwise someone who smoked 20 on the first day, 5 usually and 8 now would get a card for smoking more.
- **Nothing about a time with more cigarettes,** also when better air won back more years than they cost.
- Nothing before the first full week, and nothing from air that is a guess. Both could look like progress (ADR-0038). Until the phone is online again, a part of yesterday can still be a forecast, as in Trends.
- Not the years that a dead lung won back: "at this rate" is over for them. Smoke-free days belong to the user and can always be shared.

**The picture**
- Tall for stories (1080 by 1920) and square (1080 by 1080). The tall one leaves the top and the bottom free, where other apps put their own buttons.
- **The preview is the picture itself,** made smaller. The phone's text size does not change it.
- It has no sun or moon, because the words stand there. Day or night follows the phone, as on Home.
- It is made on the phone. The app sends it nowhere: the phone's own share menu opens, and the user picks. Where it does not open, as in some browsers and on Linux, the picture is saved.
- Nothing is recorded, not even that something was shared. The file is called `FeFu.png`.

## Consequences
- A new package, `share_plus`, for the share menu, and `path_provider` for the place of the file.
- The share menu needs the picture as a file. The last one stays in the app's temporary folder until the next one, or until the system or "Delete my data" removes it. What was sent already stays with whoever got it.
- Progress since the start begins with the first day, like the chart. Who really cut down, but smoked far more than usual on that day, sees a bigger step than ADR-0038 would count.
- Ticket [21](../tickets/21-usage-analytics.md) (counting which kind was shared) builds on it. A week and a comparison can be shared since [ADR-0048](0048-weekly-summary.md).
