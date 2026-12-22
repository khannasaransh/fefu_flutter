# ADR-0027: Name and icon

**Status:** Name accepted by the owner · 2026-12-22 · The icon was drawn by Claude and is in use; the owner has not commented on it

## Decision
- The app is called **Breathkin**. "Digital lung" stays the word for the creature itself (see CONTEXT.md).
- The icon is a smiling pair of pink lungs on the app's green. One script, `tool/build_icons.dart`, draws it for every platform, along with the start-up pictures and the one-colour notification icon.
- The internal ids stay as they are (`com.digitallung.airapp_flutter`, the Dart package `airapp_flutter`). Changing them would make phones treat the app as a new one and lose people's lungs.

## Why this name
A web search on 2026-12-22 found no app, brand or product called Breathkin. That is not a trademark search, which is still needed before a store release. Names that were dropped:
- Lungling: too close to Lungly, an existing quit-smoking app.
- Breathling: too close to the watch brand Breitling.
- Lungo, Lungy: both already in use by breathing or quit-smoking apps.

The owner also looked at Airkin, Tiny Lungs, Bronki, Lungfish, Same Breath, Every Breath, Breathimal and Breathlet, and kept Breathkin.

## To change the name
`appName` in `lib/ui/words.dart`, then `Breathkin` in `web/`, `AndroidManifest.xml`, the iOS and macOS `Info.plist`, `linux/runner/my_application.cc`, `windows/runner/main.cpp` and `Runner.rc`.
