# 23: Sign release builds

**What to build:** A release build for Android is signed with a real key, so that it can be uploaded to Google Play. Today it uses the debug key, which the store does not accept.

**Needs from the owner:** create the key with a password only they know, and keep a safe copy. Losing it makes future updates difficult.

**Still to do, by the owner:** make the key (README, “Sign the Android app”). The build was tried with a throwaway key, but nothing was uploaded to Google Play yet.

**Blocked by:** [18: Confirm the app ID, name and icon](18-confirm-id-name-icon.md)

**Status:** ready-for-human (built 2026-12-25, not committed)

- [ ] The release build is signed with the owner's key and produces a file Google Play accepts
- [x] The key and its passwords are not in the repository
- [x] Without the key, a release build stops with a clear message instead of using the debug key
- [x] Development builds work without the key
- [ ] The SHA-1 of the owner's key, and of the key Google Play signs with, have an Android client in Google Cloud, or signing in stops working ([ADR-0044](../adr/0044-google-sign-in.md))
- [x] The README explains the steps, including where to keep the backup
