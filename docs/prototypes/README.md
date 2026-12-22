# Breathkin design study

What should come first when you open the app: the lung, today's exposure, the daily plan, the air, a chat or time?

![Meadow, Pulse and Daybook displayed on phones](digital-lung.png)

**Answer (2026-12-22):** the air. The owner chose [Open Air](../adr/0028-open-air-home.md), and it is now the home screen of the app, with [Mochi](../adr/0029-mochi.md) as the lung.

From the project root, run the separate Flutter entry point.

```sh
flutter run -d chrome -t lib/ui/prototype/main.dart
```

Use the left and right arrow keys or the bottom switcher. Changes carry across designs and reset on reload. The preview uses a fictional two-week history, city readings and forecast. It runs the existing simulation, plan calculations and 3D renderer without accessing your location, storage or notifications.

| Design | URL suffix | Try it |
| --- | --- | --- |
| Meadow | `/#/?variant=A` | Drag Pip to rotate, then open 3D to look inside. |
| Pulse | `/#/?variant=B` | Tap a point on the exposure chart and compare it with health and lifespan in Trends. |
| Daybook | `/#/?variant=C` | Log an N95 and a purifier, then check the updated exposure and plan progress. |
| Open Air | `/#/?variant=D` | Hold the round button to log a cigarette, switch the city to New Delhi, and pull up the sheet. |
| Chat | `/#/?variant=E` | Answer the lung: "I smoked one", then "What would help?". |
| Trail | `/#/?variant=F` | Scroll up to where this pace leads and down to the day the lung was born. Tap a day. |

![Open Air, Chat and Trail displayed on phones](more-designs.png)

For a clean screenshot, add `&preview=1` to the URL. Narrow the window to see the phone layout.

## Lung characters

Open **Lungs** in the bottom bar or visit `/#/?gallery=1`. Try **Happy**, **Strained** and **Sick** to compare the [three sample states](lung-moods.png). Drag to rotate a character and double-tap to face forward. Tap its name to bring it into the app, where the simulation controls the expression and tissue colour.

![Mochi, Sprout, Duo and Nova](lung-characters.png)

Add `&lung=mochi`, `&lung=sprout`, `&lung=duo` or `&lung=nova` to a design URL to open that pairing directly. The characters are alternate exteriors for the home screen. The **3D** button opens the original anatomical model for all four.

## Game concept

Mochi could earn a daisy pin after the first daily check-in and a star crown after seven. Count days checked in even when the air is bad or the player misses a goal. The accessories would leave the simulation unchanged. This illustration explores the idea separately from the interactive gallery.

![Mochi with a daisy pin and star crown](mochi-rewards.png)

The study focuses on everyday use after onboarding. It draws on [the screen map](../adr/0021-screens.md), [air quality display](../adr/0016-aqi-display.md), [the 3D lung](../adr/0025-3d-lung.md) and [personal plan](../adr/0026-personal-plan.md).
