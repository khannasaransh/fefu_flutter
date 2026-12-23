# 05: What if I used an N95 or a purifier?

**What to build:** The comparison also answers "what if I had worn an N95 outside" and "what if I had an air purifier at home", using the factors the model already has (ADR-0014). Every comparison can also look ahead: the next 30 days, if each side carries on as it is.

**Blocked by:** [03: What if I smoked a different amount?](03-compare-smoking.md)

**Status:** ready-for-agent

- [ ] N95 and purifier can be switched on or off in the comparison, alone or together with a different cigarette amount
- [ ] A choice that matches what the user already does is shown as making no difference
- [ ] The user can switch between "so far" and "the next 30 days"
- [ ] The forecast for the real side matches "if nothing changes" on the Plan screen when both use the same habits
- [ ] Tests cover each kind of protection and the forecast

**Found in ticket 03:** the forecast on Plan is meant to leave out infections (ADR-0026), but an infection can still kill the lung in it. At 40 a day, the forecast showed 0 health for 17 of 38 test lungs and 42 for the first of the others. Up to 30 a day it never happened. **Settled in [ADR-0033](../adr/0033-years-lost.md):** Plan now leaves infections out completely too, so the two forecasts can match.

**Ready since ticket 04:** each of the lung’s days now also knows its hours outside and whether the purifier was on, so the air dose can be worked out again with other protection.
