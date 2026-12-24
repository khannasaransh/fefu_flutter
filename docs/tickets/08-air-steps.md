# 08: Steps for cleaner air, and breathing exercises

**What to build:** People who do not smoke get weekly steps too, and smokers can choose them: wear an N95 outside on the days the air is bad, or run a purifier at home. Only actions the model can measure count as air steps (ADR-0014). Beside them, everyone can choose a weekly breathing exercise, such as "5 minutes on 5 of 7 days".

**Blocked by:** [06: One clear step a week](06-weekly-step.md)

**Status:** done (2026-12-24, not committed)

## Air steps

- [x] Someone who does not smoke gets an air step when it would make a real difference in the lung model
- [x] The N95 step counts only days with bad air, and is ticked off by the existing N95 log
- [x] In clean air no air step is made up: the Plan says nothing more is needed for the air, and the breathing exercise stays available as an extra
- [x] Someone who already has a purifier is not told to get one
- [x] Tests cover clean air, dirty air, and people with and without a purifier

## Breathing exercises

**Decisions**
- **They do not change the lung's health or the forecast.** The [Cochrane review][cochrane] found that people with COPD could walk further after 4 to 15 weeks, with no consistent effect on breathlessness, and the studies were mostly of low quality. We found no review showing better lung health in healthy people or smokers. So this is a practice habit, labelled like the general tips in ADR-0026.
- **Two exercises,** both from the [American Lung Association][ala]:
  - **Pursed lips:** in through the nose, then out through pursed lips for at least twice as long.
  - **Belly breathing:** a hand on the belly, which rises on the breath in and falls on the breath out.
- The association suggests 5 to 10 minutes a day. The step starts at 5.
- It never replaces an air step or a stop-smoking step, and is never ranked above one.
- Use the same guided breathing screen as [ticket 31](31-craving-timer.md). Whichever ticket is built first makes it.

**Done when**
- [x] Anyone, smoker or not, can add or remove the breathing step beside their main step
- [x] The lung breathes along, with words for people who turn motion off, and it works offline
- [x] The screen says "Stop if you feel dizzy", and not to do it while driving
- [x] The step says it is good practice but does not change FeFu's health, and makes no promise about the user's own lungs
- [x] It tells people with a lung condition, or who are often short of breath, to ask a doctor
- [x] A finished session is stored as a record and ticks off that day; one stopped early does not, and gets no blame
- [x] Sessions are part of export and delete once [ticket 15](15-export-and-delete-data.md) is built
- [x] Tests cover a finished session, one stopped early, two on the same day counting as one day, and the lung's health staying the same after a session

**Decided while building:** [ADR-0034](../adr/0034-weekly-steps.md)

**Notes:**
- A smoker is only offered an N95 step when it would help enough in the model. At 10 cigarettes a day that takes very bad air. A purifier is offered much sooner.
- The breathing step stays at 5 minutes. A longer one can come later if people ask for it.
- The sources say nothing about dizziness, driving or asking a doctor. Those warnings are ours, so a doctor should read the words before release, as in ticket 31.
- Its records are named in ticket 15, which is not built yet.
- Not tried on a real phone.


[cochrane]: https://www.cochrane.org/evidence/CD008250_breathing-exercises-chronic-obstructive-pulmonary-disease
[ala]: https://www.lung.org/lung-health-diseases/wellness/breathing-exercises
