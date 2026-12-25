# ADR-0030: Simpler screens

**Status:** Accepted · 2026-12-25 (proposed 2026-12-23) · Changes details of ADR-0026 and ADR-0028. Open Air, FeFu, holding to log and the phone's home without tabs all stay. · The forecast is also drawn for a weekly step since ADR-0036

## Context
On small phones, and with large text, the sheet covered the log button. Plan opened with a flat chart, and listed each chosen action twice. The purifier switch was on three screens.

## Decision
- **The home buttons never scroll away.** What is above them scrolls when there is no room. On small screens the sheet shows only its handle, so the figures and their disclaimer are one tap away.
- **Home shows each thing once.** The air and the smoked count are side by side, and the smoked count is the button that corrects it. The purifier is in Settings and Plan only. Projected lifespan is now one of the four figures, and tapping them explains them.
- **Letting go of the log button too soon** says to keep holding. It still logs nothing.
- **Plan starts with what to do.** A chosen action moves from the suggestions to Today. The forecast chart is drawn only when there is a plan to compare with. General tips are folded away; the quitline is not.
- **Number questions** start from the current value and have plus and minus buttons.
- **Cities** are found while typing.
- Settings, Plan and Trends group their contents on plain panels.

## Consequences
- The store pictures show the old screens until they are made again (`store/README.md`).
