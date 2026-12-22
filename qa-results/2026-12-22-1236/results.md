# Digital Lung on Android: test results

App 1.0.0 (debug), emulator `flutter_x86_64` (Android 14), 22 December 2026.
Verdicts are for the final build, after the fixes below. No crashes in any case.

| # | Case | Verdict | Evidence |
|---|---|---|---|
| 01 | First run | PASS after 2 fixes | [steps](case-01-first-run/steps.md) |
| 02 | Home | PASS | [steps](case-02-home/steps.md) |
| 03 | 3D explorer | PASS after 2 fixes | [steps](case-03-explorer/steps.md) |
| 04 | Plan | PASS | [steps](case-04-plan/steps.md) |
| 05 | Trends and Settings | PASS after 1 fix | [steps](case-05-trends-settings/steps.md) |
| 06 | Resilience | PASS after 4 fixes | [steps](case-06-resilience/steps.md) |
| 07 | Time passing | PASS after 2 fixes | [steps](case-07-time/steps.md) |

## Fixed

1. Location gave up without trying GPS, and never said why. (01)
2. The keyboard's confirm button did nothing on forms. (01)
3. Seen from below, the diaphragm hid the inside of the lung. (03)
4. Heart, picked from the list, stayed hidden behind the lobes. (03)
5. Explorer in landscape: tiny lung, Zoom in cut off. (06)
6. At 200% text, chart labels broke and some rows could run off the edge. (06)
7. Black strip behind Android's navigation bar. (06)
8. Values in Settings were too small to read easily. (06)
9. Reopening after days away waited up to 10 seconds for a location. (07)
10. Settings promised the reminder "at 20:00"; Android may delay it by up to an hour. (07)
11. With "Use my location", the country came from the phone's language, so a phone in Delhi set to
    English (US) got the US AQI scale and quitline. It is now looked up from the position. (05,
    [checked separately](after-country-fix/steps.md): Delhi, London, Paris, and a move with no internet)
    Browsers, Windows and Linux have no such lookup and go by the device's time zone
    (checked in a browser with a simulated position; not on Windows or Linux).

## Open

- The app icon, start-up picture and notification icon are still Flutter's logo.

## Not covered

- A real phone: speed, GPS hardware, reminders under the maker's battery saving.
- The country lookup on an iPhone or Mac: it needs a Mac to build.
- Supabase sync and phone sign-in: no project connected.

## Notes

- Case 07 used a changed phone clock. The reminder set for 20:00 was not there at 20:30 and was there at 21:01.
- Case 07 has no recording: it would have shown other apps' messages.
- Screenshots taken before a fix are kept, so some steps show the old behaviour.
- Fixes 1, 7 and 8, and the lookup itself in 11, were checked on the emulator only; the others that change behaviour or layout have automated tests.
