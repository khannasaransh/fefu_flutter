# 20: Crash reports, with permission

**What to build:** When the app crashes on a user's phone, the owner can see what went wrong, but only if that user agreed. One plain question asks for permission, and Settings has a switch.

**Decisions**
- Nothing is sent until the user says yes. Smoking is health information.
- Reports never hold the lung's name, city, location or number of cigarettes.
- Crash reports cover Android and iPhone. Everywhere else the app runs as before, without them.

**Already there:** the package `firebase_core` and the settings files (see Firebase in the README). The package starts by itself with the app and sends nothing. The packages for reports and analytics may send as soon as they are added, so switch their automatic collection off in the Android manifest and `Info.plist` first. On Windows the package downloads Google’s own library while building, and that has not been tried.

**Blocked by:** [19: Create the Firebase project](19-create-firebase-project.md)

**Status:** ready-for-agent

- [ ] New and existing users are asked once, with yes and no given equal weight
- [ ] Without a yes, no Firebase traffic leaves the phone; this is checked, not assumed
- [ ] Turning the switch off stops reports straight away
- [ ] A test crash in a release build shows up in Firebase with readable code locations
- [ ] Errors the app already handles quietly, such as a failed load or reminder, are reported too
- [ ] The app still builds and runs on the web, Windows and Linux
- [ ] The choices are recorded in a new ADR, and tests cover consent
- [ ] The privacy policy (`assets/privacy.md`) says what is sent, to whom and for how long, and no longer that there are no crash reports
