# ADR-0019: Avatar drawn in code first, Rive before launch

**Status:** Replaced by ADR-0025 · 2026-12-22

## Decision
- The test build uses a **temporary lung drawn in Flutter code**.
- Before launch it is replaced by a **Rive** animation. Who makes the art is decided then.
- Both sit behind one widget, `LungView(state)`, so the swap touches nothing else.

## Consequences
- Testing does not wait for artwork.
- Lottie was rejected because blending between many health states is awkward.
