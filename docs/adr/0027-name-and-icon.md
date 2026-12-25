# ADR-0027: Name and icon

**Status:** Accepted · 2026-12-25 · The owner confirmed the name and the app ID, and chose the icon (first accepted 2026-12-22, name and app ID changed 2026-12-23)

## Decision
- The app is called **FeFu**, from *phephda* (फेफड़ा), Hindi for lung. It was called Breathkin until 2026-12-23. "Digital lung" stays the word for the creature itself (see CONTEXT.md).
- The icon is **Open Air**, the first of six options in `store/icons/`: the FeFu look, smiling above the clouds in a blue sky. `tool/build_icons.py` puts it into every platform, along with the start-up pictures and the one-colour notification icon. The stores get the same drawing from `store/icons/1-open-air/`.
- The app ID is `com.app.fefu` on Android, iOS, macOS and Linux. It was `com.digitallung.airapp_flutter` (`com.digitallung.airappFlutter` on Apple). Phones treat FeFu as a new app, so lungs on test phones stay behind in the old one. It cannot change again after publishing. On 2026-12-23 neither store listed an app with this ID in India, the US, Great Britain, Australia or Russia; only registering it shows whether it is free.
- The Dart package stays `airapp_flutter`. Only the code sees it.

## Why this name
Web searches on 2026-12-23 found no lung, breathing or air-quality app with a similar name. FEFU is also Far Eastern Federal University in Russia. It has two apps on the App Store, **FEFU One** (for its students) and **fefufit** (fitness), so a search for FeFu shows those too.

**Trademarks.** Searched on 2026-12-25 in [TMview](https://www.tmdn.org/tmview/), which covers 75 offices, among them India, the US, Great Britain, the EU, China, Japan, Canada, Australia, Brazil and Russia. Apps are in class 9, online services in 42, and health services in 44.

- **Nobody has “FEFU” alone in class 9, 42 or 44** in any of these offices.
- Registered elsewhere: the US (class 16 stationery, class 21 housewares), Great Britain (class 21), and Germany as “fefü” (3 cosmetics, 5 medical products, 21). Applied for in the US: class 3, body care.
- The closest are **飞福 FEFU** in China (class 9, a maker of electrical goods), and FEFUC in the US (class 9). India has only FEFUFA, a medicine (class 5).

What this does not cover: names that only sound alike, unregistered names in use, and countries that are not in TMview, such as Pakistan, Bangladesh, Nepal, Indonesia, Singapore, South Africa and the Gulf states. It is a search, not legal advice. Before spending money on the name, or launching in China or Germany, ask a trademark lawyer.

Names that were dropped:
- Lungling: too close to Lungly, an existing quit-smoking app.
- Breathling: too close to the watch brand Breitling.
- Lungo, Lungy: both already in use by breathing or quit-smoking apps.

The owner also looked at Airkin, Tiny Lungs, Bronki, Lungfish, Same Breath, Every Breath, Breathimal and Breathlet, and first chose Breathkin. In the second round, Anapana and Vayoo were dropped because meditation, breathing and air-quality apps already use them or names that sound the same.

## To change the name
`appName` in `lib/ui/words.dart`, then `FeFu` in `web/`, `AndroidManifest.xml`, `android/app/src/main/res/values/widget.xml`, the iOS and macOS `Info.plist`, `linux/runner/my_application.cc`, `windows/runner/main.cpp` and `Runner.rc`.
