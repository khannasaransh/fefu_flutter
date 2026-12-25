# 27: iPhone build and test

**What to build:** FeFu runs on a real iPhone with real air. This needs a Mac, and an Apple developer account to share test builds.

**Blocked by:** [14: Connect Supabase](14-connect-supabase.md), [18: Confirm the app ID, name and icon](18-confirm-id-name-icon.md)

**Status:** ready-for-human

- [ ] The app builds on a Mac and runs on a real iPhone
- [ ] Firebase’s settings file is in the app. It was added to the Xcode project by hand, and never built. Its package needs iOS 15, so older iPhones are left out (and macOS 11)
- [ ] Onboarding, location, logging, the 3D lung and evening check-ins work
- [ ] The permission questions are in plain words, and match what the app does
- [ ] Swiping back works on every screen
- [ ] Exporting saves the file. Decide whether iCloud backups may hold the records, as Android’s may not ([ADR-0042](../adr/0042-export-and-delete.md))
- [ ] It is possible to share a test build with others
- [ ] Each problem found has its own ticket
- [ ] The home-screen widget (ADR-0040) exists on iPhone too, or has a ticket of its own
- [ ] Signing in is decided: with Google and what Apple asks for beside it, or not on iPhone ([ADR-0044](../adr/0044-google-sign-in.md))
