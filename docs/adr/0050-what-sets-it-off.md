# ADR-0050: What sets off a cigarette

**Status:** Proposed · 2026-12-25 · Extends ADR-0003, ADR-0021, ADR-0026, ADR-0034 and ADR-0046 · Ticket [35](../tickets/35-reasons-for-smoking.md)

## Context
The app knew how many cigarettes and when, but not why. A step such as "9 or fewer" says nothing about the moments that are hard. [Ticket 39](../tickets/39-quit-plan-questions.md) will ask for the hardest moments when a plan is made. This is what really happens.

## Decision

**What is asked**
- "What set it off?", with nine answers: after waking, tea or coffee, after a meal, stress, friends, alcohol, boredom, travel, other. They are the triggers of the [research](../research/quit-plan.md#the-questions). Ticket 39 will use the same list.
- In the code and the glossary it is a **trigger**. A "reason" is there why someone wants to stop. On the screen "reason" is fine.
- **The cigarette is logged first.** Then a card on Home shows all nine at once, so one tap is always enough. It can be closed, blocks nothing, and doesn't come back for that cigarette. It comes first among the cards, because it is about what just happened.
- Help with a craving asks the same after "I smoked", with "You can skip this".
- It can be changed or removed right away, or later under "What sets it off" in Trends.
- A trigger belongs to one cigarette. Undoing that one removes it. Cigarettes that only came with a total have no time and get no trigger.

**What it shows**
- "What sets it off" in Trends: how often each came up, and eight blocks of three hours. Both are from the last 28 days, so that every weekday counts the same. Below them are all cigarettes that were logged one by one, the latest first.
- The times are those of cigarettes logged one by one.

**What is common**
- At least 10 answers in those 28 days, and at least a quarter of the answers. At most three. "Other" is never one. Below that the app says that there are too few and guesses nothing. It doesn't count up to 10, because that would be counting towards cigarettes. The numbers are ours, not from a study.

**A step that fits**
- **Once a day without a cigarette where one usually comes:** "One tea or coffee without a cigarette, on 5 of 7 days". It is the first one offered. When the last step goes on, or health is low (ADR-0034), it is under "Something else".
- It is about the most common trigger that came up on at least 3 of the last 7 days, and asks for no more days than that.
- **The user ticks it,** as with the N95. The app can't see a coffee without a cigarette. A day without a tick is "not logged", not a failure. A whole day without cigarettes counts without a tick.
- After a step that was met it asks for a day more, but not for more days than there were such moments, smoked or not. From there, or after 7 days, it goes on to fewer cigarettes a day, so that it still leads to none.
- It only goes on while it is still about one of the most common triggers.
- The 30-day milestone counts one cigarette fewer on those days, as if it isn't smoked later.
- **After waking** gives the step that was there already, a later first cigarette. It needs no tick.
- **Alcohol gives no step.** One could only tick it after a drink. It still gets an if-then plan.

**If-then plans**
- "If I have my tea or coffee, then I drink it in a different place, standing up." One for each trigger, except "other". Two suggestions, or the user's own words.
- The Plan offers one for the most common trigger that has none, one at a time. Those that are there can be changed and removed.
- This part comes from ticket 39, because this ticket needs it. The questions, up to three triggers picked by hand, and the plan as the thought during a craving are still to come there.

## Consequences
- New records: `trigger` (of one cigarette), `ifThen`, `without` (the tick), and `trigger` in a `step`. An older version of the app ignores them, and shows no step while one of the new kind is running.
- They are in the export, are deleted with everything else, and are backed up like all records. **They never go to analytics,** also not that one was added.
- They never change the lung.
- Someone who often leaves out the answer gets a picture of the ones they did answer.
- For someone who smokes a lot, the card comes often. It takes room from the lung until it is closed. "I want to smoke" makes way for it, and comes back with the answer or the X.
- A counsellor or doctor has to read the steps and the suggestions before release.
