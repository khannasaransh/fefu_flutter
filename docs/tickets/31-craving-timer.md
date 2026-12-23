# 31: Craving timer

**What to build:** When a craving comes, the user can start a 5-minute timer with a slow breathing exercise, together with their lung. At the end they say how it went.

**Decisions**
- It does not heal the lung: the lung reacts only to what the model can measure (ADR-0014).
- Smoking anyway gets no blame, and leads to the usual way of logging.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] A smoker can start it from Home or the Plan in one or two taps
- [ ] The lung breathes in and out with the exercise, with words for people who turn motion off
- [ ] It can be stopped at any time, and still counts correctly after leaving the app and coming back
- [ ] At the end the user can say "It passed" or "I smoked"
- [ ] The number of cravings that passed can be seen later
- [ ] The advice shown has a trustworthy source
- [ ] Tests cover finishing, stopping early and coming back
