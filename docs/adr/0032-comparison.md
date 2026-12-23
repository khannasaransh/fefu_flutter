# ADR-0032: “What if?”, the comparison

**Status:** Proposed · 2026-12-23 · Adds a screen to ADR-0021 · Follows ADR-0026 on infections

## Context
The owner asked for a way to see how the lung would be with other habits: a different number of cigarettes, another city, an N95 or a purifier. The number of cigarettes comes first, and the others will be added to the same screen.

## Decision
- **The lung lives its own days again**, from its birth, with only the cigarettes changed. The air, the N95 days and the purifier stay as they were.
- **It is shown beside the real lung**, in the user’s own look, with health, projected lifespan and a chart since birth.
- **Infections are left out on both sides.** They are chance, so with them two lungs could differ for no reason. The screen says that health here can differ from the home screen, and that heavy smoking would really do more harm.
- **Today is left out until it is over.** A part of a day cannot be compared with a daily amount. A lung born today is asked to come back tomorrow.
- **Same words whichever way it goes:** points higher or lower, years longer or shorter. Smoking more is never praised, and smoking less is not either.
- **It starts with none a day**, or with 5 for someone who has not smoked, because none would show them nothing.
- **It is a question, not something that happened.** It adds no records and never changes the lung.
- It opens from Trends, which is about the days so far. Plan stays about the days to come.

## Consequences
- The lung model can now run without infections. The living lung always has them, so no numbers change and the model version stays 1.
- Without infections there is no crisis, so a “what if” lung can only die by reaching its lifespan. A dose that would really kill within weeks shows as low health instead.
- The replay is worked out on the screen, in `lib/data/comparison.dart`, from the lung that is already loaded.
