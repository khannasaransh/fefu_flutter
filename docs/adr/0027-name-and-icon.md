# ADR-0027: Name and icon

**Status:** Name and app ID changed by the owner · 2026-12-23 (first accepted 2026-12-22) · The icon was drawn by Claude and is in use; the owner has not commented on it

## Decision
- The app is called **FeFu**, from *phephda* (फेफड़ा), Hindi for lung. It was called Breathkin until 2026-12-23. "Digital lung" stays the word for the creature itself (see CONTEXT.md).
- The icon is a smiling pair of pink lungs on the app's green. One script, `tool/build_icons.dart`, draws it for every platform, along with the start-up pictures and the one-colour notification icon.
- The app ID is `com.app.fefu` on Android, iOS, macOS and Linux. It was `com.digitallung.airapp_flutter` (`com.digitallung.airappFlutter` on Apple). Phones treat FeFu as a new app, so lungs on test phones stay behind in the old one. It cannot change again after publishing. On 2026-12-23 neither store listed an app with this ID in India, the US, Great Britain, Australia or Russia; only registering it shows whether it is free.
- The Dart package stays `airapp_flutter`. Only the code sees it.

## Why this name
Web searches on 2026-12-23 found no app called exactly Fefu, and no lung, breathing or air-quality app with a similar name. FEFU is also Far Eastern Federal University in Russia, which has a fitness app called fefufit. That is not a trademark search, which is still needed before a store release.

Names that were dropped:
- Lungling: too close to Lungly, an existing quit-smoking app.
- Breathling: too close to the watch brand Breitling.
- Lungo, Lungy: both already in use by breathing or quit-smoking apps.

The owner also looked at Airkin, Tiny Lungs, Bronki, Lungfish, Same Breath, Every Breath, Breathimal and Breathlet, and first chose Breathkin. In the second round, Anapana and Vayoo were dropped because meditation, breathing and air-quality apps already use them or names that sound the same.

## To change the name
`appName` in `lib/ui/words.dart`, then `FeFu` in `web/`, `AndroidManifest.xml`, `android/app/src/main/res/values/widget.xml`, the iOS and macOS `Info.plist`, `linux/runner/my_application.cc`, `windows/runner/main.cpp` and `Runner.rc`.
