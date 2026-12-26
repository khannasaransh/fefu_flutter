# ADR-0053: Calmer screens

**Status:** Proposed · 2026-12-25 · Changes details of ADR-0028, ADR-0030 and ADR-0036

## Context
Features were added one by one, each with a card of its own. The Plan had up to eleven sections on four screens, Trends began with six cards before the first chart, and Settings had six notification switches in a row. Nothing was wrong with any of them, but together they hid what matters.

## Decision
- **Each screen first shows the one thing it is for.** The Plan shows this week's step, Trends the years lost, Home the lung. All else is one line that opens.
- **Home:** a question or some good news leaves out the line about how the lung feels, unless that is urgent, so that the lung keeps its room. “Lung and background” moved from a button beside the lung to the sheet. The sheet's handle says “More”. The system's back button lowers the sheet first, and it is down again after another screen.
- **Plan:** a final goal is one line until the user wants to choose one. Then both ways to stop look the same, as before (ADR-0026). The question about a stop day still comes open. The next 30 days show two figures; the chart is one tap away. When the first small steps make no difference that can be seen, the Plan does not say so. Slow breathing is a line under “Good to know” until it is added. The cleanest hours stand right after what to do today.
- **Trends:** first the years lost, then one panel that leads to the week, “What if?”, money saved and what sets it off, then the latest three milestones, then the other charts. Sharing is a button beside the title.
- **Settings:** the switches for notifications are behind one line that says how many are on. If the phone does not allow any, that is still said openly.

## Consequences
- Nothing was taken away, but a few things need one more tap: choosing a goal, the 30-day chart, switching off a type of notification, and the look.
- The App Store pictures of Home, the Plan and Trends show the screens from before (`docs/todo.md`).
