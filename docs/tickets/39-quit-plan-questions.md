# 39: Questions that make a quit plan

**What to build:** About 2 minutes of questions give a smoker a plan of their own: a stop day, their reasons, an if-then plan for each hard moment, and medicine and support near the top. The questions and rules are in [the research](../research/quit-plan.md#the-questions).

**Decisions** (ADR-0026)
- "Stop now" starts today, with nothing to prepare. "Soon" means a stop day within 14 days, 7 suggested. Cutting down ends on its stop day.
- The app never picks a product or dose, and never comments on a prescription.
- Whether to ask about pregnancy, heart disease and medicines is still open. Until decided, everyone sees "talk to a doctor or pharmacist first", and no health data is stored.

**Already there** from [ticket 35](35-reasons-for-smoking.md) ([ADR-0050](../adr/0050-what-sets-it-off.md)): the list of triggers, and if-then plans that are stored, changed and removed on the Plan. Still to do for them: picking up to 3 triggers by hand, checking them against what really sets off the user's cigarettes, and showing the plan as the thought during a craving.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Each question can be skipped, and only questions that change the plan are asked
- [ ] The same answers always give the same plan
- [ ] The user can pick up to 3 triggers, and choose or write one if-then plan for each
- [ ] The user can write a reason in their own words, and change the stop day, reasons and if-then plans later
- [ ] Someone who smokes within 30 minutes of waking, or 10 or more a day, sees medicine and support first
- [ ] Vapes and heated tobacco are not suggested, and chewing tobacco is not offered as a way out
- [ ] Someone who says "not yet" gets the weekly steps (ticket 06) once those exist, with no pressure
- [ ] A plan someone already has (stopping, cutting down, N95, purifier) keeps working
- [ ] Answers are stored on the phone as records, are part of export and delete, and are never sent to analytics
- [ ] A quit-smoking counsellor or doctor has read the words before release
- [ ] Tests cover stopping now, soon, cutting down, not yet, and all questions skipped
