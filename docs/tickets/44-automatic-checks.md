# 44: Automatic checks on every push

**What to build:** Every push runs the checks by itself, so a mistake is noticed before it reaches users. The project has no online repository yet, so the owner first chooses where it lives.

**Blocked by:** None (can start immediately)

**Status:** deferred (2026-12-25)

- [ ] The owner has chosen a host and the project is there as a private repository
- [ ] Each push runs the analyzer, the app tests, the lung model tests and the server function tests
- [ ] Each push also checks that the Android and web builds work
- [ ] A failing check is clearly visible, and a test failure on purpose has shown that it works
- [ ] No secret keys or passwords are in the repository or in the logs
