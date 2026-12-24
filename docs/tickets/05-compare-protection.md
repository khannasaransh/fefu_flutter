# 05: What if I used an N95 or a purifier?

**What to build:** The comparison also answers "what if I had worn an N95 outside" and "what if I had an air purifier at home", using the factors the model already has (ADR-0014). Every comparison can also look ahead: the next 30 days, if each side carries on as it is.

**Blocked by:** [03: What if I smoked a different amount?](03-compare-smoking.md)

**Status:** done (2026-12-24, not committed)

- [x] N95 and purifier can be switched on or off in the comparison, alone or together with a different cigarette amount
- [x] A choice that matches what the user already does is shown as making no difference
- [x] The user can switch between "so far" and "the next 30 days"
- [x] The forecast for the real side matches "if nothing changes" on the Plan screen when both use the same habits
- [x] Tests cover each kind of protection and the forecast

**Found in ticket 03:** the forecast on Plan is meant to leave out infections (ADR-0026), but an infection can still kill the lung in it. At 40 a day, the forecast showed 0 health for 17 of 38 test lungs and 42 for the first of the others. Up to 30 a day it never happened. **Settled in [ADR-0033](../adr/0033-years-lost.md):** Plan now leaves infections out completely too, so the two forecasts can match.

**Ready since ticket 04:** each of the lung’s days now also knows its hours outside and whether the purifier was on, so the air dose can be worked out again with other protection.

**Notes:**
- The switches start on for someone who really used the protection every day, and say that it makes no difference. Switching off shows what it has been worth.
- Plan's “if nothing changes” ignored N95s that were already worn, so it could not match. It now counts them, and no longer suggests an N95 to someone who wears one every day.
- With a plan under way the two forecasts can differ: Plan goes on from before the plan, the comparison from the last 7 days. The screen says so.
- Not tried on a real phone.
