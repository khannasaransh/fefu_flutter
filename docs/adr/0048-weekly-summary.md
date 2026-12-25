# ADR-0048: A short look back each week

**Status:** Proposed · 2026-12-25 · Extends ADR-0021, ADR-0032 and ADR-0047 · Ticket [33](../tickets/33-weekly-summary.md)

## Context
The years lost move every day, and nothing said why. After a week of smog a user who had smoked less saw only a worse number, and could take it for their own failure.

## Decision

**Which week**
- **Seven days, counted from the lung's first day.** The years lost go by seven days too (ADR-0033), so two summaries never share a day and their difference is the difference between the two weeks. Nobody gets a half week, as with Monday to Sunday.
- Only finished days. Before the first seven are over, the screen says when the first summary comes.
- Nothing is stored. Each week is worked out again from the records, so a day that is corrected or measured later corrects the summary. Until the phone is online again, a part of the last day can still be a forecast, as in Trends.

**What it says**
- The years lost at the end of the week, always "at this rate", and how much more or less than the week before.
- **Why, in one sentence.** The dose is split into three causes: cigarettes, how dirty the air was, and how much of it reached the lung (N95, purifier, hours outside). The larger ones are named, also when they pull against each other: "You smoked less, but the air was worse." Home and Trends give the reason too.
- **Bad air is never put down to the user.** When only the air made it worse, it says "Bad air is not your doing."
- **More cigarettes are said plainly,** without blame: "You smoked more." They are named however small they are beside the air, and so are fewer. Bad air must not hide them.
- **A first day that was only a part** counts as a usual one in the years lost (ADR-0033). Someone who stopped on that day did not smoke less in the second week, so the reason says that the first day no longer counts. The cigarettes a day are those of the whole days.
- Cigarettes and the dose from the air, with the week before.
- **The one thing that helped most:** not smoking, smoking less, an N95, a purifier or better air, whichever spared the lung the most. Nothing is named when nothing did. In the first week smoking is held against the usual amount, and so is not smoking later on.
- The best day: the smallest dose of all days that are fully known.

**When too little is known**
- At least 5 of the 7 days need a log, and 5 need measured air. Otherwise the screen says how many there are, and nothing else. The week after it has nothing to compare with and says so.
- An answer about days away (ADR-0018) is a rough guess and no log, except "none". Someone who does not smoke has nothing to log.
- With 5 or 6 days, the others count as usual or as answered, as everywhere, and the number says "about".

**Where it is**
- In Trends, as "Your week", with arrows to every earlier week of this lung.
- On Home for up to three days after a week is over, below the questions and the milestones in rank, until it is opened or closed. Not when too little is known.
- **No notification.** Two a day are the most (ADR-0015), and this one can wait until the app is opened.

**To share**
- A week and a comparison (ADR-0032) are two more kinds of card, with the rules of ADR-0047. City, cigarettes and the lung's name are off at first.
- **A week can also be shared when it was worse,** because of the air. Showing what dirty air does is what the app is for. The card says "because the air was worse", or better. It gives no reason that has to do with smoking or protection.
- **Not a week with more cigarettes** than the one before, and not one with too little data.
- The card of a week shows the lung and the air of that week, not of today.
- **The card of a comparison shows both lungs** and asks the question: "What if I smoked less and lived elsewhere?" That says that it is about smoking, and in which direction, but not how much. The user picked that question and sees the picture first. The city that was asked about counts as private too. With an amount and no cigarettes of one's own it asks "What if I smoked?", so that nobody looks like a smoker who is not one.
- Not a comparison in which one of the lungs dies.

## Consequences
- The cards of ADR-0047 show a cigarette beside the number of cigarettes and no longer a falling line, which would be wrong for a comparison.
- A new record, `weekSeen`. An older version of the app ignores it.
- The weeks of a dead lung can't be looked at. The memorial wall has only its whole life.
- A split between three causes is a way of telling, not a measurement: where two change at once, each counts with the mean of the other. Together they always add up to the whole change of the dose.
- A comparison to share is kept only in memory. After a web page is loaded again, the card is gone.
