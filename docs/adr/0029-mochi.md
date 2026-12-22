# ADR-0029: Mochi on the home screen

**Status:** Accepted by the owner · 2026-12-22 · Changes what the home screen shows in ADR-0025 and ADR-0028

## Decision
- The home screen shows the lung as **Mochi**, a simple drawn character from the design study, instead of the 3D lung. Mochi is the name of the drawing. The user still names their own lung.
- **Explore in 3D** still opens the detailed 3D lung with all its parts.
- It follows the rules of ADR-0013: damage shows on the body (grey, with soot, shallower breath) and mood in the face. Each of the six moods has its own face. In the study, "uneasy" looked like "sad" and "critical" looked like "sick".
- Dragging sideways turns it, and a double tap turns it back. It coughs when a cigarette is logged.

## Consequences
- The code is in `lib/ui/mochi_lung.dart`. The other characters (Sprout, Duo, Nova) stay in the study.
- The home screen and Explore show the same health and mood on two different-looking lungs.
- It is closer to the app icon than the 3D lung was.
