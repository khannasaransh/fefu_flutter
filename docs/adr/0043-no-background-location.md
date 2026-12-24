# ADR-0043: No location while the app is closed

**Status:** Proposed · 2026-12-24 · Replaces the background fetch of ADR-0004 · Ticket [16](../tickets/16-background-location.md)

## Context
ADR-0004 planned to look for the rough position now and then while the app is closed, so that the lung breathes the air of a new place at once. On Android that needs the permission `ACCESS_BACKGROUND_LOCATION`.

**What Google Play asks** (read on 2026-12-24: [background location](https://support.google.com/googleplay/android-developer/answer/9799150), [sensitive permissions](https://support.google.com/googleplay/android-developer/answer/16558241)):
- The app has to be broken or unusable without it. One of the questions is whether it could do the same without it.
- It needs a form, a video, a notice inside the app, and words in the store listing and the privacy policy.
- Apps in closed and open tests are reviewed too. Without approval, updates may be blocked and the app may be removed.
- Google counts health and fitness as a real benefit, so a yes is possible, but not likely: FeFu works without it, and a city can be picked by hand.

**What it would gain.** Without it, the hours between arriving and opening the app count the air of the old place. This is how far apart the air of two places was on average, hour by hour, in the last 90 days (Open-Meteo, a typical day with 22 µg/m³ as one cigarette):

| Trip | Wrong by, for each hour | For a whole day |
|---|---|---|
| Delhi and London | 0.17 cigarettes | 4.1 |
| Delhi and Bengaluru | 0.15 | 3.5 |
| Delhi and Mumbai | 0.10 | 2.4 |
| Mumbai and Goa | 0.05 | 1.3 |
| Goa and Bengaluru | 0.03 | 0.7 |

Opening the app ends the error for the hours to come. The hours before stay wrong, and with them their small part of the lung's scars, which never heal. Somebody who logs cigarettes opens the app on most days, so that is a few hours for each trip. Somebody who does not smoke has less reason to open it, and may miss whole days. That is the real loss, and it is accepted here.

## Decision
- **The app looks up the position only while it is open,** on every platform. It does not ask for the permission to do so in the background, on Android or on the iPhone. (On a Mac the location package asks for “always” by itself. The app looks only while it is open there too.)
- The app says so wherever it offers to use the position. The store listing does too.

## Consequences
- A trip on which the app is never opened counts the air of the last place. A place picked by hand always did.
- Bad-air alerts (ticket [22](../tickets/22-bad-air-alerts.md)) are about the last place the app knew. They use it while the app is closed, so the words say “looks up”, not “uses”.
- The dose on the home-screen widget still stands still while the app is closed (ADR-0040). New air for the last known place would need background work, but not this permission.
- Asking “When did you arrive?” when the app opens in a new place would correct most of the error without any permission. Not planned yet.
- From 27 January 2027, Google wants apps built for Android 17 to use its [location button](https://support.google.com/googleplay/android-developer/answer/17033915) for the exact position. FeFu asks only for the rough one and is built for Android 16. The page does not say clearly whether rough-only apps are free of it, so check before building for Android 17.
- Look at this again if Google's rules change, or if users miss it.
