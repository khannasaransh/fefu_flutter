# ADR-0038: Milestones that were reached, and notification switches

**Status:** Proposed · 2026-12-24 · Extends ADR-0015 · Who is asked was changed in ADR-0045 · They can be shared since ADR-0047 · Ticket [11](../tickets/11-milestones-and-switches.md)

## Context
ADR-0015 planned four types of notification with a switch for each. Only the evening check-in existed. Good news was not told anywhere, and a slip left nothing to look back on.

These milestones are not the 30-day milestone of [ADR-0036](0036-final-goal-and-milestone.md). That one looks ahead and changes every day. These were reached, and stay.

## Decision

**What is a milestone**
- **Smoke-free days in a row:** 3, 7, 14, 30, 60, 90, 180 and every 365.
- **Smoke-free days in all:** 1 and the same numbers. A slip ends the row but never the total, because broken streaks make people do less ([research](../research/craving-support.md)). Without a slip both are the same, and only the row is told.
- **Years won back:** 1, 2, 5 and every 5 years fewer lost (ADR-0033) than if the user had gone on as before. "As before" is the usual amount from the start and the air of the first week, protected as on the first day. The first day itself will not do: after one with far more cigarettes or smog, the usual days would look like a gain.
- **Years need a full week,** because one good day would look like years, and it is always said with "at this rate". A week with missing air data has to wait for it. While a day's air is partly a forecast, the gain has to be a quarter of a year above the milestone.

**What counts**
- Only finished days. For smoke-free days they must be answered: a day without a log counts at the usual amount (ADR-0009). Someone who has set their usual amount to none is not asked, so their days count by themselves. Days away count as they were answered (ADR-0018).
- Someone who never entered a usual amount gets no smoke-free days, only the years. The app does not know when they stopped, if they ever smoked.
- Smoke-free days belong to the user and go on after a lung has died. Years belong to one lung, and are no news under the next.

**Told once, and kept**
- A milestone is stored when it is reached, like a death (ADR-0010). Late air data or a changed total never takes it away, and it is never told twice.
- The home screen shows the latest one, in plain words and without a party, until it is closed or a week has passed. Trends keeps all of them, below "11 smoke-free days this month". It never says "0 days in a row". Years that a lung won back stay there after it has died, but without "at this rate", which is over.
- **A logged cigarette is never celebrated:** on a day with one, the news waits, and a notification for it is taken back.

**Notifications**
- A milestone is told between 9:00 and 10:00 on the morning after. Once the app is opened that day, it has told it itself, and the notification is taken back.
- The phone plans them when the app is used, up to a week ahead, as if nothing more were logged. For someone who smokes that is only the next morning, because days without an answer count as usual. Someone who has stopped need not open the app on the right day. Another cigarette changes the plan.
- **2 a day at most, of all types together.** The evening check-in comes before milestones, because the lung goes by its answer. The order of all types is in [ADR-0039](0039-lung-and-step-notifications.md).
- Settings shows a switch only for types that work for this user on this device. When the device does not allow notifications, it says so, asks again, and otherwise opens the device's own settings.
- They never speak of a craving, a slip or a number of cigarettes, because others can read them on a locked phone.

## Consequences
- New records: `milestone` and `milestonesSeen`. An older version of the app ignores them. Export and deletion must include them ([ticket 15](../tickets/15-export-and-delete-data.md)).
- "Not now" during onboarding switches off every type. People who do not smoke are asked there too since [ADR-0045](0045-bad-air-alerts.md), where bad-air alerts can arrive.
- Years can also be won back by the weather or a move. The words say what changed, not who did it.
- With two phones on one account (a later step, [ticket 17](../tickets/17-phone-sign-in.md)), a phone that has not synced yet could store a milestone that a cigarette on the other one rules out. It has to sync first then.
- The app no longer refreshes itself while it is out of sight, because planning again clears notifications that nobody has read yet.
