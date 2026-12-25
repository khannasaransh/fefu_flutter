# ADR-0039: Notifications about the lung and the weekly step

**Status:** Proposed · 2026-12-24 · Extends ADR-0015 and ADR-0038 · Bad-air alerts were added in ADR-0045 · Ticket [12](../tickets/12-lung-and-step-notifications.md)

## Context
ADR-0015 planned warnings about the lung. The phone has to plan them while the app is open, without a server, from what it knows then. Afterwards the air can change, and a day without an answer counts as a usual day until the user says otherwise.

## Decision

**What is told, and when**
| Type | When | Opens |
|---|---|---|
| Critical lung | The first 9:00 or 18:00 at which the app would show it | Lung |
| Infection | The same | Lung |
| Weekly step | 9:00 on the morning after its week | Plan |

- **The lung lives ahead.** Infections follow from the lung's id (ADR-0007), so the app can work out the coming week as if nothing more were logged. Every record plans it all again, which changes or cancels what is no longer true.
- **Only what the app does not show yet.** A lung that is critical while the app is open needs no notification, and is not mentioned again the next day.
- **Twice a day,** because a critical lung can die within two days. Never at night.
- **An infection that makes the lung critical** is told once, as critical. After that warning, no infection is told.
- **Nothing about a lung that will have died** by then. Warnings still come while the user stays away, for up to a week. Once the app asks about those days, no more warnings are planned until there is an answer.
- **The step** is told only if there is a next one to take, and at most 2 days ahead unless it is met: after 3 days without the app, its week starts again.

**Words**
- Lung warnings say **"may"**, because they were planned earlier. The step asks "How did your weekly step go?", which is true whatever the result.
- They say **"Your digital lung"**, not only its name. On a locked phone, "Your lung" or "Puff may be critical" could be read as news about a person.

**2 a day at most**
- The order is critical lung, evening check-in, infection, milestone, weekly step, and last a bad-air alert ([ADR-0045](0045-bad-air-alerts.md)). A lung in danger cannot wait, and the lung goes by the evening's answer. Milestones happen once, and the step waits on the Plan.
- **The phone remembers what it planned.** What was due before the app was opened again counts as arrived. This is not a record (ADR-0010), because each phone has its own notifications.
- A lung warning that finds the day full, also with more important ones still to come, waits for the next time, if it is still true then.
- No type comes twice on one day.

## Consequences
- A warning can be wrong, for example when the air got better. Opening the app shows how the lung really is.
- Someone who opens the app less than once a week gets no warnings after that week.
- A notification that was due but not allowed, or that Android was still holding back when the app was opened, counts as arrived. Nobody saw it, but only that day has one fewer.
- After a phone was switched off for some days, Android shows what it missed all at once, which can be more than 2. A plan made for one time zone keeps its moments in another until the app is opened there.
- Each type has its own switch, on by default. "Not now" during onboarding switches off all of them, also those that come with a later version. Before milestones existed, it was stored like switching off only the evening check-in, so those users get the new types.
- Loading the app after two years of data takes about a quarter longer.
