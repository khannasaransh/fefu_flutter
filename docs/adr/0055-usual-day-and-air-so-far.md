# ADR-0055: A day without an answer goes by the last week, and today's air adds up by the hour

**Status:** Proposed · 2026-12-26 · Changes ADR-0009 · Extends ADR-0016

## Context
Two things looked wrong when the app was used for weeks as a real user would.

- A day without an answer counted at the baseline (ADR-0009), and so did today until the evening. Someone who used to smoke 10 a day and had been smoke-free for six days woke up to a lung that was "getting worse", while Home said "0 smoked".
- Home said "Today Puff has breathed ≈ 4.9 cigarettes" at 00:20. That was the air of the whole day.

## Decision

**A day without an answer**
- It counts **the mean of the seven days before it**. For days before the user gave the baseline, the baseline stands in. So a new lung starts with the baseline, and it fades over a week.
- **Never more than the baseline.** That is also why someone whose baseline is none still has smoke-free days by themselves.
- **A new baseline starts this over,** because the user has just said what is true now.
- **The morning after a smoke-free day, today counts as none** until the day is over. The evening question comes before that. Once the day is over without an answer, it is a day like any other without one.
- **It is never a smoke-free day,** even when it counts as none. The user has to say so (ADR-0038, ADR-0049).

**The air of today**
- Home, the widget and "Today so far" in Trends show the part of the day's air that fits the hour. At midnight that is nothing.
- The lung model still gets the dose of a whole day. It runs only the sim days that have passed, so a smaller dose would count the hour twice.

## Consequences
- This also changes the past of lungs that are alive now. The new amount is never above the old one, so no lung can get worse or die because of it, and the model version stays 1 (ADR-0010). A lung that has died stays dead, because a death is stored.
- Someone who stops answering keeps the habits of their last week for good. Three days away still bring the question about days away (ADR-0018).
- The widget's dose stands still while the app is closed. It says when it was last updated (ADR-0040).
- The part of the day is a share of the day's mean, not a sum of its hours. On a day with very uneven air it is a little off until midnight.
