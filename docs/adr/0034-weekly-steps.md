# ADR-0034: One small step a week

**Status:** Proposed · 2026-12-24 · Extends ADR-0026 · Order on the Plan changed in ADR-0036 · A step for what sets off a cigarette in ADR-0050 · Tickets [06](../tickets/06-weekly-step.md), [07](../tickets/07-step-results.md) and [08](../tickets/08-air-steps.md)

## Context
Stopping, or cutting down to zero, is a big decision. Someone who was not ready for it had nothing to do on the Plan. The [research](../research/quit-plan.md#the-rules) suggests small steps for them, and asking about a stop day again from time to time. People who do not smoke had no weekly goal at all.

## Decision

**The step**
- The Plan offers **one step for 7 days**, counted in actions and days, never in health points. The first ones ask for 5 of 7 days, so that one bad day does not end it.
- **For smokers:** a daily limit a tenth below what they smoke on most days (at least one fewer), a first cigarette half an hour later, or one more day without any.
- **Against bad air:** an N95 on bad-air days, or a purifier at home. They are offered only when the lung model shows a gain of at least 1 health point (ADR-0026). A purifier has to be bought, so it is suggested only where the usual air is above 15 µg/m³ of PM2.5, the WHO’s limit for a day. Smokers find them under “Something else”.
- **The easiest comes first.** Below 60 health, what saves most in that week comes first, measured in cigarette-equivalents so that smoking and air can be compared. The same history always gives the same step.
- **A later first cigarette** is only for people who log each one as they smoke it. Totals have no times.
- **A day without a log is not a success**, and it is not called a failure either: it is shown as “not logged”.
- **Stopping at once stays on offer.** A **stop day** can also be picked up to 14 days ahead; the step carries on until then. The question comes back after 4 weeks. The Plan shows the result of a week first, then the next step, then stopping (ADR-0036).

**After the week**
- **Met:** a notch more, or further if the days went better than that. **Missed:** the same again. **Missed twice in a row:** a notch less, with a stop day beside it. “Not yet” is fine, and the easier step stays.
- “Easier” and “Harder” are always there.
- After 7 days without a cigarette the step is to stay smoke-free.
- **Days away do not count as missed** (ADR-0018): the week starts again on the day the user comes back. Someone who does not smoke gets no catch-up question, so the app notes the days itself.
  A log on one of those days means that another phone was in use, and then the week goes on.
- A step that was swapped or stopped has no result, unless it was met by then. A new lung starts without the old one’s steps.

**Bad air**
- A day is bad when its mean PM2.5 is **above 35.4 µg/m³**, where the US index starts to say “Unhealthy for some”. It is the same for everyone, whatever index they see.
- Other days, and days without air data, do not count for or against the N95 step. With fewer bad days than the step asks for, wearing it on those is enough. A week without any is neither met nor missed.
- The purifier step is done as soon as there is a purifier.

**Slow breathing**
- An extra beside the step, never above it: 5 minutes on 5 of 7 days. Anyone can add or remove it.
- **It never changes the lung or a forecast**, and the app says so. A [Cochrane review][cochrane] found that people with COPD could walk further, with no steady effect on breathlessness, in studies that were mostly of low quality.
- Two exercises from the [American Lung Association][ala]: pursed lips (2 seconds in, 4 out) and belly breathing (3 in, 6 out). It asks for a breath out at least twice as long; the seconds for belly breathing are ours.
- The lung breathes along, calm whatever its health. The words and the counting are enough without it, for people who turn motion off.
- Its weeks follow each other by themselves, and are not judged, so days away need no special care.
- Only a session that goes on to its end is stored. It waits while the app is out of sight.

## Consequences
- New records: `step`, `away`, `breathStep` and `breath`, and a day (`on`) or `postponed` in `plan`. An older version of the app ignores the new kinds. Export and deletion must include them ([ticket 15](../tickets/15-export-and-delete-data.md)).
- Everything is worked out again from the records (`lib/data/steps.dart`). When late air data turns a day into a bad one, the result of that week can still change.
- The model gives a smoker’s mask little weight: at 10 a day it is only worth a step above roughly 200 µg/m³. For someone who does not smoke, a purifier reaches that from about 10 µg/m³ on, where it wins about two months. That is why cleaner air than the WHO’s limit is left alone (since 2026-12-27).
- `wakelock_plus` is a new dependency. Without it the screen would turn off during a session.

[cochrane]: https://www.cochrane.org/evidence/CD008250_breathing-exercises-chronic-obstructive-pulmonary-disease
[ala]: https://www.lung.org/lung-health-diseases/wellness/breathing-exercises
