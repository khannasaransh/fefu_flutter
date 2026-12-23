# ADR-0026: A personal plan, worked out by the lung model

**Status:** Accepted · 2026-12-22 · Adds a fourth screen to ADR-0021 · Layout changed in ADR-0030

## Decision
- A **Plan** screen shows what would help this user's lung most. For each action the lung model runs 30 days ahead with the user's own smoking, air and habits, and the actions are ranked by health gained.
- **Actions:** stop smoking at once, cut down over 4 weeks, wear an N95 outside, run an air purifier. These are the ones the model can measure (ADR-0014). Gains below 1 health point are not suggested.
- **Stopping at once and cutting down are offered as equals.** A [Cochrane review][cochrane] found similar quit rates.
- **Cutting down** lowers the daily limit each week (10 a day becomes 8, 6, 4, 2, 0).
- What the user picks becomes today's checklist, with progress. A slip is met with encouragement, never blame.
- Forecasts leave out **infections**, because they are chance.
- "If nothing changes" keeps using the habits from before the plan, so progress stays visible.
- **Cleanest air today** names the three daytime hours with the lowest forecast PM2.5, if they are at least 20% cleaner than the rest of the day. The lung does not react to timing, because the model uses daily averages.
- General tips (exercise, vaccines, smoke-free home, when to see a doctor) are labelled as not affecting the lung. They follow the [American Lung Association][ala].
- Free quitlines are shown for [India][in], the [US][us], and [Great Britain and Australia][who]. Check the numbers before each release.

## Consequences
- Choices are stored as `plan` records like everything else (ADR-0010).
- The plan promises nothing about the user's own health, and says "estimate, not medical advice".

[cochrane]: https://www.cochrane.org/CD013183/TOBACCO_does-gradually-reducing-smoking-help-people-quit
[ala]: https://www.lung.org/lung-health-diseases/wellness/protecting-your-lungs
[in]: https://ntcp.mohfw.gov.in/national_tobacco_quit_line_services
[us]: https://www.cdc.gov/tobacco/hcp/patient-care/quitlines-and-other-resources.html
[who]: https://www.who.int/campaigns/world-no-tobacco-day/2021/quitting-toolkit/toll-free-quitlines
