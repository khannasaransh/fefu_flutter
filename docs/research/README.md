# Research: helping people quit smoking

2026-12-23 · Estimates and research notes, not medical advice. Decisions go into an ADR, not here.

| Read | For |
|---|---|
| [lung-facts.md](lung-facts.md) | The 500 facts about lungs in the app, and where each comes from (2026-12-30) |
| [craving-support.md](craving-support.md) | What to do when someone opens the app because they want to smoke now |
| [quit-plan.md](quit-plan.md) | How to build a plan for each user: questions, rules, phases, slips |
| [lung-pricing.md](lung-pricing.md) | Paying once for a lung: first price by country, and what the next one costs (2026-12-24) |
| [air-data-providers.md](air-data-providers.md) | Free air data for an app that earns money: what is allowed, and what it costs otherwise (2026-12-25) |

## The main points

1. **Help on the first tap:** one thing to do and one thing to think.
2. **A calm lung during cravings.** A sick avatar has never been tested with smokers, and a pet in another quit app did not make more people quit.
3. **A plan needs a stop day, reasons, if-then plans, medicine or support, and a way back.** Today it has only a limit.
4. **The first two weeks matter most,** and so does the day of a slip.
5. **An app alone may not be enough.** Medicine with support has the best evidence, so the app should lead people there.

## What this changes

The tickets and ADR-0026 were updated to match on 2026-12-23. Nothing is built yet. ADR-0022 stays as it is: the owner decided on 2026-12-23 to keep the lung's death for everyone, also while quitting.

| Where | Before | Suggested |
|---|---|---|
| [Ticket 31](../tickets/31-craving-timer.md) | A 5-minute timer with breathing | Several kinds of help, no promise of 5 minutes, one tap from Home, and help after a slip |
| [Ticket 35](../tickets/35-reasons-for-smoking.md) | Reasons come after ticket 07 | Ask for the 3 main triggers when the plan is made (new [ticket 39](../tickets/39-quit-plan-questions.md)). The craving screen needs them |
| [Ticket 06](../tickets/06-weekly-step.md), [07](../tickets/07-step-results.md) | Steps get easier after missed weeks | Also offer a stop day after two missed weeks |
| [Ticket 09](../tickets/09-milestone-and-goal.md) | "No more than 3 a day" can be the final goal | Show it as a step, and say that a few a day still harms the heart |
| [Ticket 11](../tickets/11-milestones-and-switches.md) | Smoke-free days in a row | Also count all smoke-free days, so a slip does not wipe out everything |
| [ADR-0022](../adr/0022-crisis-death.md) | The lung can die from a crisis | Test this with smokers, or offer a mode without it. **Decided: kept as it is** |
| [ADR-0026](../adr/0026-personal-plan.md) | Stop at once or cut down, as equals | Keep both, name stopping at once first, and give each a stop day. Built in tickets 39 and [40](../tickets/40-first-two-weeks.md) |
| Quitline text (`lib/ui/words.dart`) | Numbers only | New [ticket 38](../tickets/38-quitline-hours.md). Opening hours: India's line is closed on Mondays and at night. Add Northern Ireland. Scotland's number was confirmed on 2026-12-25 |

A sensible order: the craving screen with help after a slip, then the questions and if-then plans, then the stop day and the first two weeks. The quitline hours are small and can be done at any time.

## For the owner to decide

1. Should stopping at once be recommended, or stay an equal choice?
2. Should the app ask about pregnancy, heart disease and medicines, or show the same advice to everyone? The second stores no health data.

## How this was done

Five research agents worked at the same time on cravings, apps, plans, India, and safety. The numbers that matter most were then compared with the published abstracts or official pages. That check corrected several points, so the marks **[C]**, **[R]** and **[L]** in each document show what was checked and what was not.

**Limits**
- Most studies were read as abstracts, not in full.
- Most were done in the US and UK. We found no finished trial of a quit app in India, and little on cravings in bidi smokers.
- The India survey is from 2016-17. No newer results were found.
- The suggested screens, rules and words are ours and have not been tested with users.
- A quit-smoking counsellor or doctor should read both documents before anything is built from them.
