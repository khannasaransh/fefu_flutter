# ADR-0028: Open Air as the home screen

**Status:** Accepted by the owner · 2026-12-22 · Changes the home screen and the phone tabs of ADR-0021 · Details changed in ADR-0030 · Backdrops added in ADR-0031 · Help with a craving in ADR-0046

## Context
Six home screens were tried in the design study (`docs/prototypes/README.md`). The owner chose D, Open Air.

## Decision
- The **air fills the screen** and the lung stands in it. PM2.5 turns the sky from blue to brown and adds specks. It is a picture, not a measurement. The number is in the AQI label.
- **Cigarette-equivalents** stay the headline (ADR-0016), now as "Puff has breathed ≈ 4 cigarettes".
- **A cigarette is logged by holding the button**, so it never happens by accident. A short tap does nothing. Enter and space work the same way, and a screen reader can press it once.
- **On phones the lung's screen has no tabs.** Plan has a round button; Trends and Settings are in the sheet that slides up. The other screens keep the tabs, and the system's back button returns to the lung.
- **Wide windows** keep the side rail and show the sheet's contents at the side. In low windows the lung stands beside the words.
- The colours are still the app's own green, not the study's blue. Which lung stands in the air is in ADR-0029.

## Not decided
- Whether Trends should use the path from design F.

## Consequences
- The code is in `lib/ui/home_screen.dart`, `open_sky.dart` and `hold_to_log.dart`. The study's own code was removed on 2026-12-23. Its pictures stay in `docs/prototypes`.
- Trends and Settings are one step further away on phones.
