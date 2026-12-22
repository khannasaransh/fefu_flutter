# Test cases: Digital Lung on Android

Device: emulator `flutter_x86_64`. Build: debug APK of the current code.

| ID | Title | Goal | Precondition | Expected outcome |
|---|---|---|---|---|
| 01 | First run | Go from a fresh install to a living lung, using the phone's real location and allowing reminders | Fresh install, phone placed in Delhi | Under-18s are stopped, back works, location is found, Home shows local AQI |
| 02 | Home | Log, undo, set today's total, mark an N95 | Case 01 | Every number follows; nothing overlaps |
| 03 | 3D explorer | Turn, zoom, pinch, switch views, tap a part, use the parts list | Case 01 | The lung follows each gesture, and the right part is described |
| 04 | Plan | Choose cutting down, add a purifier, stop the goal | Case 01 | Chart, checklist and Home button follow the choices |
| 05 | Trends and Settings | Read charts and table; change habits, city, AQI scale, reminder | Case 01 | Each change shows up at once and on the other screens |
| 06 | Resilience | Offline start, force stop, rotation, dark theme, large text, back button | Case 01 | Nothing lost, no crash, no clipped text |
| 07 | Time passing | Evening question, the 20:00 notification, 5 days away, a death, a new lung | Fresh install with the phone clock set back | Question, notification, "Welcome back", memorial and new lung each appear when due |

## Not covered (needs input)

- Supabase sync and phone sign-in: no project connected yet.
- Real GPS hardware and speed on a real phone: no phone is plugged in.
