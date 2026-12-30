# FeFu — Context

A cross-platform Flutter app with a **digital lung** avatar that the user tries to keep alive and healthy. The lung reacts to two real-world inputs: the user's **smoking** and the **air quality** where they are. App time runs at **10x** real time, so habits show their long-term effects within weeks.

> Status: first test build working on Android and web; Supabase connected. Each decision links to an ADR in `docs/adr/`.

## Positioning

- Mainly an **air-pollution awareness** app for smokers and non-smokers alike. ([ADR-0001](docs/adr/0001-product-positioning.md))
- For smokers, it doubles as a **quit-smoking** aid: cutting down is their most direct lever.
- **Tamagotchi-style** game mechanics (care, mood, consequences) keep people coming back. Accuracy still beats game feel when the two conflict.
- Every health number is labelled **"estimate, not medical advice"**.

## Glossary

| Term | Meaning |
|---|---|
| **FeFu** | The app. Also its first character: see Look. |
| **Digital Lung** | The user's avatar. Its state is derived entirely from exposure history. |
| **Look** | Which of six characters the lung is drawn as, on the home screen and in 3D: FeFu (the first), Sprout, Duo, Nova, Frost or Bumble. Not its name: the first lung is called FeFu whatever its look, and the user names each later one. It never changes the lung’s health. ([ADR-0029](docs/adr/0029-fefu.md), [ADR-0031](docs/adr/0031-looks-and-motion.md)) |
| **Backdrop** | The land the lung stands in on the home screen: open sky, meadow, mountains, coast, city or aurora. The air in front of it is always today’s PM2.5. ([ADR-0031](docs/adr/0031-looks-and-motion.md)) |
| **Auto backdrop** | The backdrop that suits where the user is, worked out on the phone from a small map that comes with the app. New users start on it; one picked by hand always wins. ([ADR-0037](docs/adr/0037-automatic-backdrop.md)) |
| **Cigarette-equivalent (CE)** | The single damage unit. 1 cigarette = 1 CE. Air: 22 µg/m³ PM2.5 over 24h ≈ 1 CE (Berkeley Earth rule of thumb). ([ADR-0002](docs/adr/0002-cigarette-equivalent-damage-unit.md)) |
| **Daily dose** | Total CE for one real day = cigarettes smoked + CE from air breathed. |
| **Smoking baseline** | The user's typical cigarettes/day, entered at onboarding. The most that a day with no logged data counts. ([ADR-0003](docs/adr/0003-smoking-input.md), [ADR-0055](docs/adr/0055-usual-day-and-air-so-far.md)) |
| **Smoke log** | A record of each cigarette, made by holding the button on the home screen or by the answer “I smoked” during help with a craving, plus an optional "I smoked N today" catch-up. |
| **Trigger** | What set off a cigarette: after waking, tea or coffee, after a meal, stress, friends, alcohol, boredom, travel or other. The user can add one to each cigarette logged by itself. On the screen it is also called a “reason”; why someone wants to stop is something else. ([ADR-0050](docs/adr/0050-what-sets-it-off.md)) |
| **If-then plan** | What the user wants to do instead of smoking when a trigger comes up: “If I have my tea or coffee, then I drink it standing up”. One for each trigger. ([ADR-0050](docs/adr/0050-what-sets-it-off.md)) |
| **Exposure** | Hourly PM2.5 at the user's location, from location samples + an air-quality API. ([ADR-0004](docs/adr/0004-exposure-acquisition.md)) |
| **Location sample** | A coarse (city-level) position, taken only while the app is open. Manual city if location is denied. ([ADR-0043](docs/adr/0043-no-background-location.md)) |
| **Sim time / Lung age** | The lung's simulated clock. 1 real day = 10 sim days, using that real day's dose. Starts at the user's real age ([ADR-0020](docs/adr/0020-starting-age.md)). ([ADR-0005](docs/adr/0005-time-scale.md)) |
| **Reversible damage** | Damage that heals when exposure is low. ([ADR-0007](docs/adr/0007-damage-model-and-lifespan.md)) |
| **Permanent scarring** | Damage that never heals. It lowers the highest health the lung can recover to. |
| **Lung health** | 0–100: 100 minus reversible damage, capped by scarring. ([ADR-0008](docs/adr/0008-metric-set.md)) |
| **Immunity** | 0–100, fast-moving. When low, there is a chance of **infection events** (deterministic, seeded). |
| **Mood** | A label driven by the trend (improving = happy), not by the health level. |
| **Projected lifespan** | The sim age at which the lung would fail if the average dose of the last 7 finished real days continued. |
| **Years lost** | The one headline number for how the lung is doing: a full life in clean air minus the projected lifespan. Always said with "at this rate", and in months below one year. ([ADR-0033](docs/adr/0033-years-lost.md)) |
| **Crisis** | Health staying at 10 or below for 2 real days. It kills the lung. ([ADR-0022](docs/adr/0022-crisis-death.md)) |
| **Death / Memorial** | From reaching the lifespan or from a crisis: a memorial screen with stats, then a new lung. |
| **Bought lung** | A lung paid for once, through Google Play or the App Store. The price goes up after a crisis (2, 4, 7, then always 15 packs of cigarettes), never after old age. Built, but switched off until the stores are set up. ([ADR-0035](docs/adr/0035-paying-for-a-lung.md), [ADR-0052](docs/adr/0052-how-buying-works.md)) |
| **Free days** | The first 7 days of someone's first lung, before it has to be bought. Not for someone who has bought one before. The stores and some decisions say “trial”. |
| **Paused lung** | A lung that is not paid for after its free days, or whose payment was given back or moved. It stands still: it does not age, get sick or die. The user's own days go on. ([ADR-0052](docs/adr/0052-how-buying-works.md)) |
| **Right to a lung** | A payment with no living lung: bought and not used yet, after old age, or once after a crisis within 30 days of buying. The next lung starts without paying. |
| **Restore purchase** | Brings what one store account has paid for to this phone. It gives a right to a lung, never old records. |
| **Gift** | A first lung that someone pays for and sends to another person as a card with a code. It counts as the receiver's first bought lung, from the day the code is used. ([ADR-0051](docs/adr/0051-gift-a-lung.md), [ADR-0054](docs/adr/0054-how-gifts-work.md)) |
| **Gift code** | What the receiver types in. It works once. |
| **Own code** | What the receiver gets for themselves when they use a gift. It brings the right to that lung back on a new phone, where “Restore purchase” cannot. |
| **Without a lung** | After a death and “Not now”. Logging, today's air, help and past lungs go on. |
| **Smoke-free check** | The evening "Smoke-free today?" prompt for smokers. If unanswered and nothing was logged, the day counts the mean of the seven days before it, never more than the baseline. ([ADR-0009](docs/adr/0009-fresh-lung-start-and-smoke-free-check.md), [ADR-0055](docs/adr/0055-usual-day-and-air-so-far.md)) |
| **Record** | An append-only stored row (smoke log, confirmation, location sample, …). Lung state is always recalculated from records. Never changed or deleted, except all at once with “Delete my data”, or when the user gives up a lung for another one while signing in. ([ADR-0010](docs/adr/0010-event-sourced-data-and-sync.md), [ADR-0042](docs/adr/0042-export-and-delete.md), [ADR-0044](docs/adr/0044-google-sign-in.md)) |
| **Plan** | What the user agreed to do: a smoking goal (stop at once or cut down), an N95, a purifier. ([ADR-0026](docs/adr/0026-personal-plan.md)) |
| **Weekly step** | One small thing to do on some days of one week, such as “9 or fewer cigarettes on 5 of 7 days”, one tea or coffee a day without a cigarette, or an N95 on bad-air days. How it went decides the next one. ([ADR-0034](docs/adr/0034-weekly-steps.md)) |
| **Final goal** | Where the user wants to get to in the end. For smokers: smoke-free, from a chosen day or one step at a time, or “no more than 3 a day” as a step on the way. For others: an N95 on every bad-air day, or a purifier. ([ADR-0036](docs/adr/0036-final-goal-and-milestone.md)) |
| **30-day milestone** | The years lost 30 days from now if every weekly step and the plan are kept, beside “if nothing changes”. Worked out again every day. ([ADR-0036](docs/adr/0036-final-goal-and-milestone.md)) |
| **Milestone** | Good news that was reached: smoke-free days in a row, smoke-free days in all, or years won back. Told once and kept in Trends, also after a slip. Not the 30-day milestone. ([ADR-0038](docs/adr/0038-reached-milestones.md)) |
| **Share card** | A picture of progress (“From 6.1 to 2.4 years lost”), a milestone, a weekly summary or a comparison, for other people. City, cigarettes and the lung’s name are on it only when turned on. A comparison also shows its question. ([ADR-0047](docs/adr/0047-share-card.md)) |
| **Weekly summary** | A look back at seven finished days, counted from the lung’s first day: the change in years lost and its cause, the cigarettes, the dose from the air, what helped most and the best day. Not the weekly step. ([ADR-0048](docs/adr/0048-weekly-summary.md)) |
| **Smoke-free day** | A finished day without a cigarette, as the user answered. A day without an answer is not one, unless the usual amount is none. |
| **Money saved** | What a smoker has not spent since the day after they started, for cigarettes fewer than the smoking baseline they started with. A day without an answer does not count, unless the usual amount is none. It needs the price of a pack. ([ADR-0049](docs/adr/0049-money-saved.md)) |
| **Stop day** | A day picked up to 14 days ahead to stop smoking. |
| **Bad-air day** | A day with a mean PM2.5 above 35.4 µg/m³. Only these count for the N95 step. |
| **Bad-air alert** | A morning message from the server on a bad-air day that is also at least half worse than the 7 days before. It names the place. ([ADR-0045](docs/adr/0045-bad-air-alerts.md)) |
| **Slow breathing** | An extra habit beside the weekly step: 5 minutes on 5 of 7 days. It never changes the lung’s health. ([ADR-0034](docs/adr/0034-weekly-steps.md)) |
| **Craving** | One time that the user tapped “I want to smoke”: when it began, the help on the screen, and how it ended (passed, smoked, no answer). It never changes the lung’s health; a cigarette does. ([ADR-0046](docs/adr/0046-help-with-a-craving.md)) |
| **Daily limit** | The most cigarettes for a day under the smoking goal. |
| **Usual day** | How the lung lives now: the mean of its last 7 finished days, with the current hours outside and purifier. On its first day, the usual amount the user gave and today’s air. Plan and the comparison look ahead with it. |
| **Comparison** | “What if?”: the lung’s own days lived again with a different number of cigarettes, in another city’s air, with an N95 or a purifier, or any of these together, beside the days as they were. It can also look 30 days ahead, and does only that on the lung’s first day. No infections, and today is left out until it is over. It is never stored. ([ADR-0032](docs/adr/0032-comparison.md)) |
| **Home-screen widget** | A small view of the lung and today’s cigarettes on the phone’s own home screen, outside the app. Android only for now. It only shows: a touch opens the app. Elsewhere here, “home screen” means the app’s own Lung screen. ([ADR-0040](docs/adr/0040-home-screen-widget.md)) |
| **Primary phone** | The one phone whose location the lung follows: where the user signed in last, or tapped “Follow my location”. No other device adds location samples. ([ADR-0044](docs/adr/0044-google-sign-in.md)) |
| **Grid cell** | A coarse map square. Air quality is fetched and cached per cell by a Supabase server function. ([ADR-0011](docs/adr/0011-air-quality-via-edge-function.md)) |

## Platforms & data

- Android, iOS, web, macOS, Windows, Linux. ([ADR-0006](docs/adr/0006-platforms-and-storage.md))
- Local storage: **drift** (SQLite). Backend: **Supabase**, with custom append-only sync. ([ADR-0010](docs/adr/0010-event-sourced-data-and-sync.md))
- Every lung starts **fully healthy**. Onboarding does not ask about smoking history. ([ADR-0009](docs/adr/0009-fresh-lung-start-and-smoke-free-check.md))
- Air quality comes only through a Supabase server function. Free Open-Meteo until the app makes money, then a commercial plan. ([ADR-0011](docs/adr/0011-air-quality-via-edge-function.md)) Daily limits per user and for everyone protect it. ([ADR-0041](docs/adr/0041-server-limits.md))

- **Auth:** no login screen during testing; a hidden anonymous Supabase session, called the **hidden account**. On Android the user can link a **Google account** to it, so that the lung survives a new phone. ([ADR-0012](docs/adr/0012-auth.md), [ADR-0044](docs/adr/0044-google-sign-in.md))
- **Your data:** Settings can export everything as one CSV file, and delete it from the phone and the server. ([ADR-0042](docs/adr/0042-export-and-delete.md))

## Experience

- **Avatar:** a cute but honest cartoon lung with a face. Damage shows on the body, mood in the face. ([ADR-0013](docs/adr/0013-avatar-style.md))
- **Mitigations:** an N95 log reduces the outdoor dose; an air-purifier setting reduces the indoor dose; a "hours outside" setting splits each day between the two. ([ADR-0014](docs/adr/0014-mitigation-actions.md))
- **Notifications:** check-in, bad-air alerts, milestones, lung-health warnings, and one for the weekly step, each with a switch. At most 2 a day. ([ADR-0015](docs/adr/0015-notifications.md), [ADR-0038](docs/adr/0038-reached-milestones.md), [ADR-0039](docs/adr/0039-lung-and-step-notifications.md), [ADR-0045](docs/adr/0045-bad-air-alerts.md))
- **Display:** cigarette-equivalents as today's headline, with the air so far ([ADR-0055](docs/adr/0055-usual-day-and-air-so-far.md)); local AQI (US / European / India scale) shown smaller. ([ADR-0016](docs/adr/0016-aqi-display.md)) How the lung is doing is one number, the years lost. ([ADR-0033](docs/adr/0033-years-lost.md))
- **Onboarding:** disclaimer → age (18+) → smoking baseline → location → notifications → the lung is born. ([ADR-0017](docs/adr/0017-onboarding.md))
- **Absence and death:** after 3+ days away, one catch-up question. Dead lungs go on the **memorial wall**; the new lung starts fresh, now or later. ([ADR-0018](docs/adr/0018-absence-and-rebirth.md), [ADR-0052](docs/adr/0052-how-buying-works.md))

## Build

- **Model numbers:** [docs/lung-model.md](docs/lung-model.md).
- **Avatar:** a drawn character on Home. In Explore the same character is 3D and can be turned, zoomed and looked into, drawn by our own renderer. ([ADR-0025](docs/adr/0025-3d-lung.md), [ADR-0057](docs/adr/0057-the-3d-lung-is-the-avatar.md))
- **Facts:** 500 facts about lungs, air quality and smoking, each with a source: a light one a day on Home, all of them in Explore. ([ADR-0057](docs/adr/0057-the-3d-lung-is-the-avatar.md), [list](docs/research/lung-facts.md))
- **Plan:** actions ranked by what the lung model says they would do for this user, one small step a week, a final goal and a 30-day milestone. ([ADR-0026](docs/adr/0026-personal-plan.md), [ADR-0034](docs/adr/0034-weekly-steps.md), [ADR-0036](docs/adr/0036-final-goal-and-milestone.md))
- **Screens:** Lung, Plan, Trends, Settings, plus the 3D explorer, the comparison, the weekly summary, what sets off a cigarette, help with a craving and the share card, a page to buy or start a lung, and the pages to give one and to use a code. ([ADR-0021](docs/adr/0021-screens.md), [ADR-0030](docs/adr/0030-simpler-screens.md), [ADR-0053](docs/adr/0053-calmer-screens.md), [ADR-0032](docs/adr/0032-comparison.md), [ADR-0046](docs/adr/0046-help-with-a-craving.md), [ADR-0047](docs/adr/0047-share-card.md), [ADR-0048](docs/adr/0048-weekly-summary.md), [ADR-0050](docs/adr/0050-what-sets-it-off.md), [ADR-0054](docs/adr/0054-how-gifts-work.md))
- **Code:** Riverpod, go_router, and a pure Dart `lung_model` package. ([ADR-0023](docs/adr/0023-code-structure.md))
- **First test build:** Android and web. ([ADR-0024](docs/adr/0024-first-test-build.md))

## Open questions

- Before earning money: air-quality provider's commercial terms. Lungs are to be sold from the first public release ([ADR-0035](docs/adr/0035-paying-for-a-lung.md)), and `SELL_LUNGS` stays off until then
- Before launch: how smoothly the 3D lung runs on slow phones. `tool/phone/smoothness.dart` measures it (README, Test)
