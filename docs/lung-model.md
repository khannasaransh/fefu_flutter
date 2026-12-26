# Lung model spec, version 1

**Status:** Approved · 2026-12-22

All numbers are estimates, not medical advice. Each one is marked by how well it is supported:

- **[S] Sourced:** taken from a published figure.
- **[J] Judgement:** chosen to fit a published range or direction.
- **[G] Game-tuned:** chosen for feel, with no scientific claim.

## 1. Daily dose

The dose `D` is in cigarette-equivalents (CE) per day.

```
D        = cigarettes + CE_air
CE_air   = (PM / 22) * (E / 0.5625)
E        = out * mask + (1 - out) * 0.5 * purifier
out      = hours outside / 24
```

| Input | Value | Basis |
|---|---|---|
| `PM` | Mean PM2.5 for the local calendar day, µg/m³ | |
| 22 µg/m³ for a day = 1 CE | | [S] [Berkeley Earth][be], a rough conversion |
| Outdoor PM2.5 that gets indoors | 0.5 | [J] Homes measured [0.27 to 0.61][inf] and [0.33 to 0.76][inf2] |
| Default hours outside | 3 | [J] |
| `mask` when an N95 was logged | 0.4 (60% less), otherwise 1 | [J] Lab protection is much higher, but [untrained use and poor fit][n95] reduce it. No single real-world figure found |
| `purifier` when on | 0.5 (50% less), otherwise 1 | [J] Studies report [29 to 66%][hepa] |

**Why divide by 0.5625?** The 22 µg/m³ rule is based on outdoor levels for people living normal, mostly indoor lives. Indoor time is therefore already included. 0.5625 is `E` for the default person (3 hours outside, no protection), so that person gets exactly `PM / 22`. Protection and hours outside only move the result relative to that.

At the default 3 hours outside, an N95 cuts the air dose by about 13% and a purifier by about 39%.

### Choosing the cigarette count for a day

Use the first that applies:

1. Logged cigarettes or an "I smoked N today" entry.
2. A smoke-free confirmation: 0.
3. The catch-up answer after an absence.
4. The mean of the seven days before it, with the baseline for those before the user gave it. Never more than the baseline. ([ADR-0055](adr/0055-usual-day-and-air-so-far.md))

### Part days

- **Today** runs only the sim days that have passed (noon = 5 of 10). It uses the count logged so far or, if nothing is logged, the share of amount 4 above that fits the hour. After a smoke-free day that is 0. The app shows the share of the day's air that fits the hour, but the model gets all of it, because it already runs only part of the day.
- **The birth day** starts at the hour of birth.
- At midnight the day is recalculated in full under the rules above.

### Filling location and air-quality gaps

- A location holds until the next sample. [J]
- If air data is missing for a day, use the latest earlier day's value and mark the day as estimated. Replace it when real data arrives.

## 2. Simulation step

Each real day runs 10 identical sim-day steps with that day's `D`. Every lung starts with `S = R = A = 0` and `I = 100`.

```
Scarring     S += 0.000078 * D
Reversible   target = 70 * D / (D + 10)
             R += (target - R) * (1 - exp(-1 / tau))     tau = 30 if rising, 90 if healing
Immunity     target = 100 * (1 - 0.9 * D / (D + 12))
             I += (target - I) * (1 - exp(-1 / 14))
Weakness     w = max(0, (50 - I) / 50)
Infection    A *= exp(-1 / (14 + 60 * w))
             if w > 0 and 14+ sim days since the last infection:
                 with chance 0.06 * w:  A += 15 + 80 * w * random
Health       H = max(0, 100 - S - R - A)
```

| Part | Basis |
|---|---|
| Scarring rate | [J] In the [Lung Health Study][lhs], continuing smokers lost about 33 to 36 ml of lung function a year more than quitters. Assuming about 4,000 ml of capacity and 30 cigarettes a day, that is roughly 0.85% a year |
| Healing time, 90 sim days | [J] About 95% healed in 270 sim days. The [American Cancer Society][acs] puts cilia recovery and less coughing at 1 to 12 months |
| Damage build-up time, dose curves | [J] |
| Immunity | [J] for direction, [G] for size and speed |
| Infections | [G] |

**Randomness** must match on every device. Use the first 4 bytes of `SHA-256("<lungId>:<simDay>:<purpose>")`, divided by 2^32. Using the lung id means a new lung does not repeat the last one's infections.

## 3. Lifespan and death

Each CE costs **20 minutes** of life [S] ([UCL, 2024][ucl]), or 1/72 of a day.

```
base        = max(80, start age + 15)                       [J]
lost       += D / 72                                        sim days, each step
remaining   = base - lung age - lost                        in years
projected   = lung age + remaining / (1 + D7 / 72)
years lost  = base - projected                              shown as the headline
```

`D7` is the mean dose over the last 7 finished real days, or fewer for a new lung. Today is left out until it is over, because its dose is still growing and would make the projection look better every morning. The birth day is only a part of a day, so in `D7` it counts as a usual day: the cigarettes a day given at the start, or what was smoked if that is more, plus the air. Damage still uses what was really smoked.

The lung dies in one of two ways:

- **Lifespan:** `lung age + lost >= base`.
- **Crisis:** health stays at 10 or below for 20 sim days in a row (2 real days). [G] The app shows "critical" as soon as health reaches 10, so the user has time to react.

A habit change moves the *projection*, not years already lost. Text in the app must say "at this rate" and never "this week cost you 3 years".

## 4. Mood

Compare health now with 3 real days ago. First match wins. [G]

| Condition | Mood |
|---|---|
| Health 10 or below | Critical |
| Active infection (`A` above 5) | Sick |
| Up 2 or more points | Happy |
| Down 2 or more points | Sad |
| Steady, today's dose below 3 | Content |
| Steady, today's dose 3 or more | Uneasy |

## 5. What this produces

Simulated with 60 runs per row, using a constant dose and a 30-year-old user. Health is the median.

| Example | Dose | Health at 7 / 30 / 90 / 365 days | Immunity | Projected lifespan |
|---|---|---|---|---|
| Perfectly clean air | 0 | 100 / 100 / 100 / 100 | 100 | 80.0 |
| 22 µg/m³ | 1 | 94 / 94 / 94 / 93 | 93 | 79.3 |
| 5 a day, clean air | 5 | 79 / 77 / 76 / 75 | 74 | 76.8 |
| Non-smoker, US AQI 200 | 5.7 | 77 / 74 / 74 / 73 | 71 | 76.3 |
| **5 a day, US AQI 200** | 10.7 | 67 / 64 / 63 / 61 | 58 | 73.5 |
| 20 a day, clean air | 20 | 58 / 53 / 51 / 47 | 44 | 69.1 |
| 20 a day, US AQI 200 | 25.7 | 54 / 47 / 44 / 38 | 39 | 66.8 |
| Extreme | 40 | 43 / dead by crisis | 31 | 62.1 |

**Recovery:** after 30 days at 10.7, dropping to zero takes health from 64 to 74 in 3 days, 83 in 7 and 92 in 14.

**Crisis deaths**, measured on the real package with 5,000 lungs per dose up to 25.7 and 2,000 above (`packages/lung_model/tool/crisis_rate.dart`):

| Dose | Dead within 30 / 90 / 365 days |
|---|---|
| 20 or less | 0% / 0% / 0% |
| 25.7 | 0% / 0% / 0.04% |
| 30 | 0.3% / 2% / 41% |
| 35 | 11% / 48% / 100% |
| 40 | 40% / 91% / 100% |
| 50 | 81% / 100% / 100% |

## 6. Rules for the code

- Pure Dart in `packages/lung_model`. The same inputs always give the same output.
- Today's result is provisional until the local day ends.
- **Each lung keeps the model version it was born with.** Otherwise a formula change could kill or revive a lung after the fact.
- The [comparison](adr/0032-comparison.md) runs the model without infections. The living lung always has them.
- A recorded death is final, even if older records arrive later.
- Tests reproduce the tables above, within a small tolerance for the infection rows.

## 7. Known limits

- The 22 µg/m³ and 20-minute figures are population averages. Multiplying them is a simplification.
- Only PM2.5 is modelled. Ozone, NO2 and second-hand smoke are not.
- Open-Meteo's worldwide data is [3-hourly at 0.4° (tens of km)][om] from August 2022, so local pollution peaks are smoothed out. Backfill reaches 92 days with `past_days`.

## 8. AQI display scales

US AQI 200 is **125.4 µg/m³**. The [2024 EPA revision][epa] lowered it from about 150. India's PM2.5 bands (30, 60, 90, 120, 250) come from the [Indian Economic Service][naqi], and the European bands (5, 15, 50, 90, 140) from [Open-Meteo][om]. Values cap at 500 for the US and India.

[be]: https://berkeleyearth.org/air-pollution-and-cigarette-equivalence
[inf]: https://www.nature.com/articles/7500640.pdf
[inf2]: https://pmc.ncbi.nlm.nih.gov/articles/PMC8026580
[hepa]: https://pmc.ncbi.nlm.nih.gov/articles/PMC9516965
[n95]: https://digital.lib.washington.edu/researchworks/bitstreams/975964af-7cae-4ca7-9c50-b6ee09735bd7/download
[lhs]: https://mobile.jci.org/references/scholar/32196/B10
[acs]: https://www.cancer.org/content/dam/cancer-org/images/illustrations/events/gaso/health-flyer-2024.pdf
[ucl]: https://discovery.ucl.ac.uk/id/eprint/10203237
[om]: https://open-meteo.com/en/docs/air-quality-api
[naqi]: https://ies.gov.in/index.php/arthapedia/concept/national-air-quality-index
[epa]: https://www.epa.gov/system/files/documents/2024-02/pm-naaqs-air-quality-index-fact-sheet.pdf
