# 30: Home-screen widget

**What to build:** The user sees their lung and today's air on the phone's home screen without opening the app. Android first; iPhone follows once there is a build for it.

**Blocked by:** None (can start immediately)

**Decisions:** [ADR-0040](../adr/0040-home-screen-widget.md). Tried on Android 14 and 11 emulators, not on a real phone.

**Status:** Android done (2026-12-24), checked again on 2026-12-25 on Android 14: one row now says when the lung is critical, and shows the whole dose with the largest text. Air from before a move without a connection is no longer passed off as new. In 2 × 2 with the largest text, a long lung name still cuts off “is critical”. iPhone: with ticket [27](27-iphone-build.md)

- [x] The widget shows the lung in the user's look and mood, with today's dose in cigarettes
- [x] It shows when it was last updated, and never shows old air as if it were new
- [x] It changes after a cigarette is logged in the app
- [x] Tapping it opens Home; a cigarette cannot be logged by touching the widget by accident
- [x] It looks right in light and dark mode and at the sizes Android allows
- [x] Before onboarding and after a death it shows something sensible
