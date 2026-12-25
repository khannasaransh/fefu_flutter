# 19: Create the Firebase project

**What to build:** Crash reports, analytics and alerts need a Firebase project. Only the owner can create it and accept Google's terms.

**Needs from the owner:** the numbered steps under [Firebase](../../README.md#firebase) in the README. Only the push key holds anything up: alerts on iPhone in [22](22-bad-air-alerts.md). The Google Analytics steps should be done before [21](21-usage-analytics.md) sends its first event.

**Blocked by:** [18: Confirm the app ID, name and icon](18-confirm-id-name-icon.md)

**Status:** ready-for-human

- [x] A Firebase project exists (`fefu-37eaf`), with the Android and iPhone apps registered under the confirmed app IDs
- [x] The app reads no advertising ID, and does not ask for the permission
- [ ] Advertising features are turned off in Google Analytics too
- [ ] How long analytics data is kept is set to the shortest period that is still useful: 2 months
- [x] The settings files for each app are handed over for the build
- [ ] For alerts on iPhone: the push key is made and added. The paid Apple developer account is there
