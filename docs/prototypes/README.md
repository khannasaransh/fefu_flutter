# FeFu design study

What should come first when you open the app: the lung, today's exposure, the daily plan, the air, a chat or time?

**Answer (2026-12-22):** the air. The owner chose [Open Air](../adr/0028-open-air-home.md), and it is now the home screen of the app, with [FeFu](../adr/0029-fefu.md) as the lung.

The study's code was removed on 2026-12-23, once nothing in it was needed. These pictures stay as a record of the choice. The code is still in git, in `lib/ui/prototype` at commit `a939e1e`.

## The six designs

![Meadow, Pulse and Daybook displayed on phones](digital-lung.png)

![Open Air, Chat and Trail displayed on phones](more-designs.png)

| Design | What came first |
| --- | --- |
| Meadow | The lung, in a meadow. |
| Pulse | Today's exposure, as a chart to tap. |
| Daybook | The daily plan, with an N95 and a purifier to tick off. |
| **Open Air** | The air, with a button to hold for each cigarette. **Chosen.** |
| Chat | A conversation with the lung. |
| Trail | Time: a path from the day the lung was born to where this pace leads. |

## Lung characters

![FeFu, Sprout, Duo and Nova](lung-characters.png)

The pictures still call FeFu by its first name, Mochi.

![The four characters happy, strained and sick](lung-moods.png)

All four are now looks in the app, together with Frost and Bumble ([ADR-0031](../adr/0031-looks-and-motion.md)).

## Game concept

FeFu could earn a daisy pin after the first daily check-in and a star crown after seven. Count days checked in even when the air is bad or the player misses a goal. The accessories would leave the simulation unchanged. This is only an idea: nothing of it is in the app.

![FeFu with a daisy pin and star crown](mochi-rewards.png)
