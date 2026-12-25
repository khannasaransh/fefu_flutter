# 31: Help with a craving

**What to build:** One tap on "I want to smoke" opens help that has already started: one thing to do and one thing to think, together with a calm lung. After about 3 minutes the app asks "How is it now?" If the user smoked, it helps with the rest of the day.

**Why this and not a 5-minute timer:** no solid measurement says a craving ends in 5 minutes, and people who do something during a craving smoke less often than people who only wait. Screens, words and sources are in [the research](../research/craving-support.md).

**Decisions**
- It does not heal the lung: the lung reacts only to what the model can measure (ADR-0014).
- No promise of how long a craving lasts, and no countdown.
- The lung is awake and calm here whatever its health is. No coughing, crying, dying, cigarettes or smoke.
- **What to do:** walk or take the stairs (indoors when the air is bad), leave the spot, breathe slowly, or let it pass. "Something else" gives a different kind of help.
- **What to think:** the user's if-then plan or own reason once [ticket 39](39-quit-plan-questions.md) is built. Until then, a general one.
- Smoking anyway gets no blame. "I smoked" logs one cigarette without holding the button, only on this screen, and can be undone.

**Ready since ticket 08:** a guided breathing screen, with the lung breathing along, words, counting and a pause (`lib/ui/breathe_screen.dart`). A session there also ticks off the day of the breathing step.

**Blocked by:** None (can start immediately)

**Decided:** [ADR-0046](../adr/0046-help-with-a-craving.md)

**Status:** ready-for-human. Built on 2026-12-25; the words still have to be read by a counsellor or doctor

- [x] A smoker can start it from Home or the Plan with one tap, offline, with or without a plan
- [x] Help is on the screen at once, with no menu or question first
- [x] In the breathing exercise the lung breathes in and out too, with words for people who turn motion off, and "Stop if you feel dizzy"
- [x] The same situation always gives the same first help
- [x] It can be stopped at any time, and carries on correctly after leaving the app and coming back
- [x] After about 3 minutes the user can say "It passed", "Still there" or "I smoked"
- [x] "Still there" is treated as normal, and offers another kind of help and then a person to talk to
- [x] No answer is never counted as a success
- [x] After "I smoked" the user sees that earlier smoke-free days are kept, and one small thing to do for the rest of the day
- [x] The number of cravings that passed can be seen later, written as "12 cravings passed" and never as the app's success
- [x] Each craving is stored as a record on the phone (start, help tried, how it ended), is part of export and delete, and is never sent to analytics
- [x] The advice shown has a trustworthy source
- [ ] A quit-smoking counsellor or doctor has read the words before release
- [x] Tests cover each of the three answers, no answer, stopping early, coming back, and undoing the cigarette
