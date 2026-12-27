# ADR-0032: “What if?”, the comparison

**Status:** Proposed · 2026-12-23 · Adds a screen to ADR-0021 · Follows ADR-0026 on infections · It can be shared since ADR-0048

## Context
The owner asked for a way to see how the lung would be with other habits: a different number of cigarettes, another city, an N95 or a purifier. The number of cigarettes came first, then the city, then the protection.

## Decision
- **The lung lives its own days again**, from its birth, with only the cigarettes, the city, the N95 or the purifier changed, alone or together. The hours outside stay as they were.
- **It is shown beside the real lung**, in the user’s own look, with the years lost (ADR-0033) and a chart of them since birth.
- **Infections are left out on both sides.** They are chance, so with them two lungs could differ for no reason. The screen says that it can differ a little from the home screen, and that heavy smoking would really do more harm.
- **Today is left out until it is over.** A part of a day cannot be compared with a daily amount.
- **A lung born today only looks ahead** (since 2026-12-27; before, it was asked to come back tomorrow). There are no days to live again yet, but the next 30 can be shown at once: with the usual amount the user gave and today’s air, exactly as on Plan. The screen says that looking back starts tomorrow.
- **Same words whichever way it goes:** years more or less. When those are the same, health points higher or lower. Smoking more is never praised, and smoking less is not either.
- **It starts with none a day**, or with 5 for someone who has not smoked, because none would show them nothing.
- **Picking a city, an N95 or a purifier keeps the cigarettes as they were smoked**, unless an amount was picked too. Otherwise two things would change when the user asked about one.
- **Life in the city starts on the first day with air data on both sides.** The air history goes back about 90 days. Before that day both lungs breathe the air as it was, and the screen gives the date. Without data of its own, the lung’s air would pass for clean, so the comparison waits for it.
- **An N95 or a purifier is used every day, or never.** Its switch starts on for someone who really had it every day. The screen then says that it makes no difference, and switching it off shows what it has been worth. For someone who had it on some days, off means those days.
- **It can also look 30 days ahead.** Both lungs start from where their own days have brought them, and go on in the same way.
- **The real lung goes on like its last 7 finished days**, with the hours outside and the purifier of today. Plan uses the same usual day (`lib/data/usual_day.dart`), so its “if nothing changes” is the same forecast. With a plan under way they can differ, because Plan goes on from before it (ADR-0026). The screen says so.
- **The average PM2.5 beside each lung counts from that same day**, and a day without data takes the value of the day before, as in the living lung.
- **It is a question, not something that happened.** It adds no records and never changes the lung.
- It opens from Trends, which is about the days so far. Plan stays about the days to come.

## Consequences
- The lung model can now run without infections. The living lung always has them, so no numbers change and the model version stays 1.
- Without infections there is no crisis, so a “what if” lung can only die by reaching its lifespan. A dose that would really kill within weeks shows as low health instead.
- The replay is worked out on the screen, in `lib/data/comparison.dart`, from the lung that is already loaded.
- The city’s air is downloaded once and kept in the air cache, which is not a record and is never backed up. The city itself is not kept, so the choice is gone when the screen closes. A comparison that was put on a share card stays in memory until the next one, a new lung or the end of the app (ADR-0048).
- Ahead, today counts as far as it has come, as on Plan. A death there can come out a day later than under “So far”.
