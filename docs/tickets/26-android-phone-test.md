# 26: Test on real Android phones

**What to build:** The app is used for some days on at least one slow and one newer Android phone, with real air and a signed build. So far it has only been tried on a computer. How smoothly the 3D lung runs on slow phones is still an open question in CONTEXT.md.

**Blocked by:** [14: Connect Supabase](14-connect-supabase.md), [23: Sign release builds](23-release-signing.md)

**Status:** ready-for-human (tried on an emulator on 2026-12-25, which counts for none of the boxes; the results are below)

- [ ] Onboarding, logging, the Plan, Trends, settings and the 3D lung work on both phones
- [ ] The 3D lung and all six looks with all six backdrops move smoothly on the slow phone, with measured numbers
- [ ] Evening check-ins arrive on time, also after a restart of the phone
- [ ] Holding to log works with a real thumb, and is not set off by accident
- [ ] Large text, dark mode and the screen reader are tried
- [ ] Battery use over a day is noted
- [ ] Each problem found has its own ticket

## What to run on the phones

`flutter run --profile -t tool/phone/smoothness.dart` measures all 36 pairs of looks and backdrops and the 3D lung in about two minutes ([README, Test](../../README.md#test)). A picture is late when it takes longer than the screen leaves for it. Note the phone's model with the numbers. Measure before you install the signed app: both have the same app ID.

## Tried on an emulator, 2026-12-25

Android 14 on this computer, with the live server. An emulator has no real thumb, no real battery, and a computer's graphics chip.

| What | Result |
|---|---|
| Onboarding, logging, the Plan, Trends, settings, the 3D lung | Work |
| Smoothness, with the computer's graphics chip | 9 of 10 pictures in 16 to 22 ms for 32 of the 36 pairs, and for the 3D lung 16 to 17.5 ms. A picture has 16.7 ms at 60 a second. The four slowest, 25 to 48 ms, were all among the first five measured, probably because the app was still warming up |
| Smoothness, without any graphics chip | 30 to 57 ms. Meadow and city cost the most, sky the least |
| Evening check-in | Planned for 20:00, and Android may bring it up to an hour later, as Settings says. With the clock set forward it came at 21:01. After a restart all six planned ones were back about a minute later |
| Holding to log | A tap and a short hold log nothing |
| Largest text (200%), dark mode | Everything can be read and reached |
| Screen reader | Buttons, the lung and the numbers have names. TalkBack itself was not on the emulator |

Three small problems were found and fixed at once, so they have no tickets:

- Scrolling with the finger starting on the log button logged a cigarette.
- With the largest text, the top number of a chart was cut off.
- On a day without an entry, Trends said “6.4 smoked” for what was only the usual amount, while Home said 0. The table and the popup now mark it too.
