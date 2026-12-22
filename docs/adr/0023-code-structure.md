# ADR-0023: Code structure

**Status:** Accepted · 2026-12-22

## Decision
- **Riverpod** for state management and **go_router** for navigation.
- The lung model is a **pure Dart package**, `packages/lung_model`, with no Flutter or database code and full unit tests.
- **drift** for local storage and **supabase_flutter** for the backend.
- The air-quality server function is TypeScript on Supabase Edge Functions.
