# ADR-0046: Help with a craving

**Status:** Proposed · 2026-12-25 · Extends ADR-0021, ADR-0026 and ADR-0028 · Ticket [31](../tickets/31-craving-timer.md) · Asks what set off a cigarette since ADR-0050

## Context
Someone who opens the app because they want to smoke now needs help within minutes. What is known about that, with its sources, is in [the research](../research/craving-support.md). No study shows that a screen like this makes people quit, so the app does not claim it.

## Decision

**Who and where**
- One tap on **"I want to smoke"**, on Home and next to the title of the Plan. It works offline.
- For everyone who ever said that they smoke, also after stopping, and for anyone who logged a cigarette lately. Nobody else sees it.

**The screen**
- It opens with one thing to do and one thing to think. No menu, no question, no countdown, and no promise of how long it lasts. Only "2 minutes so far".
- **Four kinds of help,** always in this order: walk or take the stairs, go somewhere else, breathe slowly, let it pass. "Something else" goes to the next kind, so it never offers more of the same.
- **What comes first** follows from the records alone: moving, which has the best evidence. A kind that was answered at least 5 times comes first if more than half of them ended in "It passed", and more than with the others. Silence teaches nothing.
- **"Take a brisk walk" only when today's air is measured, not hours old, and not a bad-air day.** Otherwise it says indoors.
- **Breathing runs on this screen,** at the pace of pursed lips, without a length or a choice. It does not tick off the day of the breathing habit: only the 5 minutes on its own screen do.
- **The lung looks well and calm here, whatever its health is.** That is not its real state, which is on Home as always. A suffering lung at this moment is a telling-off, and a bad mood raises craving.

**After 3 minutes: "How is it now?"**
- Three answers that look alike, because none is the right one.
- **It passed:** counted as "12 cravings passed", in Trends. Never as something that the app did.
- **Still there:** said to be normal. Brings the next kind of help and a quitline, and asks again after 3 minutes. Here the app also says when to call the emergency number and, in India, Tele-MANAS for low mood ([14416, day and night](https://pib.gov.in/PressReleasePage.aspx?PRID=1866498)).
- **I smoked:** one tap, from the first second on, and only on this screen. Everywhere else a cigarette takes holding (ADR-0028). Logs one cigarette, and never two for one craving: one that was logged on Home since the start is that one. No blame and no cough. It shows the smoke-free days that stay, if there are any, and one thing to do for the rest of the day. It can be undone until midnight, which goes back to the question. After that the day's total is closed.
- **No answer** is never counted as passed. Home asks about the last one, quietly, until midnight: after that a cigarette would count for the wrong day. It does not ask once a cigarette was logged since. "Answer" opens the same three answers, after 30 minutes without the help.

**One craving or two:** coming back goes on where it was, up to 30 minutes after the start or the last other help. The 3 and the 30 minutes are ours, not from a study.

**What is stored**
- Records: `craving` (start and first help), `cravingHelp` (the next help, and "still there"), `cravingEnd` (`passed`, `smoked`, `noAnswer`, or null after an undo; `logged` if it logged the cigarette). Like all records they are backed up on the server, exported and deleted (ADR-0010, ADR-0042).
- They never go to analytics, also not that the screen was opened.
- They never change the lung (ADR-0014). Only the cigarette does.

**No notification,** also not after 3 minutes: others can read it on a locked phone (ADR-0038).

## Consequences
- An older version of the app ignores the new records, but counts the cigarette.
- The numbers cannot prove that the help works, because easy cravings pass anyway.
- Undoing the cigarette with the button on Home leaves the craving as "smoked". It never counts as passed.
- Ticket [35](../tickets/35-reasons-for-smoking.md) added what set it off. Tickets [38](../tickets/38-quitline-hours.md) (opening hours), [39](../tickets/39-quit-plan-questions.md) (the user's own reason and if-then plan as the thought) and [40](../tickets/40-first-two-weeks.md) build on it.
- A quit-smoking counsellor or doctor has to read the words before release.
