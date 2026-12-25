# ADR-0026: A personal plan, worked out by the lung model

**Status:** Accepted · 2026-12-22 · Adds a fourth screen to ADR-0021 · Layout changed in ADR-0030 · Gains shown as years in ADR-0033 · Quit plan added 2026-12-23 from the [research](../research/quit-plan.md) · Weekly steps and stop day added in ADR-0034 · Final goal and 30-day milestone in ADR-0036 · Help with a craving in ADR-0046 · If-then plans and what sets off a cigarette in ADR-0050

## Decision
- A **Plan** screen shows what would help this user's lung most. For each action the lung model runs 30 days ahead with the user's own smoking, air and habits, and the actions are ranked by health gained.
- **Actions:** stop smoking at once, cut down over 4 weeks, wear an N95 outside, run an air purifier. These are the ones the model can measure (ADR-0014). Gains below 1 health point are not suggested.
- **Stopping at once and cutting down both stay on offer, with stopping at once listed first.** A [Cochrane review][cochrane] found similar quit rates, but in [one trial][lindson] stopping at once did better.
- **Cutting down** lowers the daily limit each week (10 a day becomes 8, 6, 4, 2, 0). The day it reaches 0 is the stop day.
- What the user picks becomes today's checklist, with progress. A slip is met with encouragement, never blame.
- Forecasts leave out **infections**, because they are chance.
- "If nothing changes" keeps using the habits from before the plan, so progress stays visible.
- **Without a plan it goes on like the last 7 finished days.** That includes the days an N95 was worn, so an N95 is not suggested to someone who already wears one. Today's air counts only until a finished day has data.
- **Cleanest air today** names the three daytime hours with the lowest forecast PM2.5, if they are at least 20% cleaner than the rest of the day. The lung does not react to timing, because the model uses daily averages.
- General tips (exercise, vaccines, smoke-free home, when to see a doctor) are labelled as not affecting the lung. They follow the [American Lung Association][ala].
- Free quitlines are shown for [India][in], the [US][us], and [Great Britain and Australia][who]. Check the numbers before each release.

### The quit plan
A daily limit alone is not a plan, so a smoker's plan also gets:
- **A stop day.** Today, or within 14 days, or the day cutting down reaches 0. Nobody is made to wait.
- **Reasons**, in the user's own words.
- **If-then plans:** one answer, ready in advance, for each of up to 3 triggers. "If I have my tea, then I drink it standing up."
- **Medicine and support**, near the top. Together they have the best evidence. The app sends people to a pharmacist, doctor or quitline, and never picks a product or dose.
- **A way back after a slip**, on the same day: stop again now, change one if-then plan, keep all earlier progress.

The rules behind it:
- About 2 minutes of questions, each can be skipped, and the same answers always give the same plan.
- Most of the help comes in the **first two weeks** after the stop day.
- After two missed weeks the user is offered an easier step **and** a new stop day.
- "A few a day" can be a step but is never shown as a healthy place to stay. [One a day][hackshaw] still carries a large part of the heart risk of 20 a day.
- The lung counts every cigarette the same, but people who cut down often smoke the rest harder. The forecast for cutting down says it may be too hopeful.

### Still open, for the owner
- **Should stopping at once be recommended?** Until decided it is only listed first.
- **Should the app ask about pregnancy, heart disease and medicines?** Until decided everyone sees the same "talk to a doctor or pharmacist first" advice, and no health data is stored.

## Consequences
- Choices are stored as `plan` records like everything else (ADR-0010).
- The quit plan is built in tickets [31](../tickets/31-craving-timer.md) and [38](../tickets/38-quitline-hours.md) to [40](../tickets/40-first-two-weeks.md). A quit-smoking counsellor or doctor should read its words before release.
- The plan promises nothing about the user's own health, and says "estimate, not medical advice".

[cochrane]: https://www.cochrane.org/CD013183/TOBACCO_does-gradually-reducing-smoking-help-people-quit
[lindson]: https://doi.org/10.7326/M14-2805
[hackshaw]: https://doi.org/10.1136/bmj.j5855
[ala]: https://www.lung.org/lung-health-diseases/wellness/protecting-your-lungs
[in]: https://ntcp.mohfw.gov.in/national_tobacco_quit_line_services
[us]: https://www.cdc.gov/tobacco/hcp/patient-care/quitlines-and-other-resources.html
[who]: https://www.who.int/campaigns/world-no-tobacco-day/2021/quitting-toolkit/toll-free-quitlines
