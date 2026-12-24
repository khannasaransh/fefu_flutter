# ADR-0036: A final goal and a 30-day milestone

**Status:** Proposed · 2026-12-24 · Extends ADR-0026 and ADR-0034 · Changes when ADR-0030 draws the forecast · Ticket [09](../tickets/09-milestone-and-goal.md)

## Context
The weekly step said what to do now, but not what it leads to. The forecast was only there for people who had already decided to stop or cut down.

## Decision

**Three levels, the step first**
- The Plan shows the **weekly step**, then the **final goal**, then the **30-day milestone**.
- The step can be seen on a small phone without scrolling. So it now comes before the ways to stop, which ADR-0034 had above it. Those come right after it, before the chart, so stopping today is still easy to find. Once a smoking goal has begun, its limit for today is the step, and comes first.

**The final goal**
- **For smokers:** smoke-free from a chosen day (today, up to 14 days ahead, or after cutting down for 4 weeks), smoke-free one step at a time without a day, or no more than a few a day.
- **A few a day is a step on the way.** The card says that even a few a day still harm the heart ([research](../research/quit-plan.md#stop-at-once-or-cut-down-first)). Once it is reached, it names none at all as the next goal, and the weekly steps go on.
- **For people who do not smoke:** an N95 on every bad-air day, or a purifier, when the lung model shows that it helps. In clean air there is no goal to choose. Someone who has stopped can aim to stay smoke-free.
- There is one final goal at a time. One without a day does not change the steps, except that a purifier goal brings the purifier step first. The question about a stop day still comes.
- It is reached after 7 finished days that were all as the goal wants, or as soon as there is a purifier. A day without a log does not count, except for people who do not smoke, because nobody asks them. Bad-air days without data do not hold up the N95 goal.
- After a week without a cigarette, cutting down and a few a day are no longer offered.

**The milestone**
- It shows the **years lost** (ADR-0033) 30 days from now, beside “if nothing changes”.
- It assumes that every weekly step is met and the next asks for one notch more. **Only the days a step asks for get better;** the others stay as they are now, and what one step has brought stays with the next. Before a step is taken, it goes on from the suggested one.
- A later first cigarette changes nothing in it, because later is not fewer.
- It always looks 30 days ahead from today, and assumes that the plan is kept from now on. So it says what is still possible, also after days over the limit. How those went is said under “Today” and “This week”.
- **It is worked out again every day.** When the number shown differs from the one a week ago, the Plan says what it was. That one is worked out from the records up to then, not stored.
- With fewer cigarettes but not none, it says that it **may be too hopeful**, because people often smoke the remaining ones harder.

## Consequences
- The forecast is now drawn for a step that is only suggested, too. It is not drawn when there is nothing to do.
- The rest of a birth day now counts as a usual day in every look ahead (ADR-0033). Before, a lung born in the evening looked far too good for a week.
- A final goal without a day is an `aim` in the `plan` record. An older version of the app ignores it.
- The earlier milestone uses the air data known now. If some arrived late, it can differ slightly from what was on the screen that day.
- For heavy smokers it can move a little even when nothing changes, because the damage of the past week stays.
