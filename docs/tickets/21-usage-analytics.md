# 21: Usage analytics

**What to build:** The owner can see how the app is used. Every user action sends an event, and the same action always has the same event name with different details.

First list of events:

| Event | Details |
|---|---|
| `screen_view` | screen |
| `onboarding_step` | step |
| `cigarette_log` | action: add, undo, set |
| `smoke_free_answer` | answer |
| `n95_log` | worn |
| `plan_step` | step, result: started, met, missed, swapped |
| `look_change` | look, backdrop, mode: auto, manual |
| `compare_view` | type: city, smoking, protection |
| `setting_change` | setting |
| `place_change` | method: location, city |
| `notification_open` | type |
| `share_card` | type |
| `lung_life` | event: born, died, reborn |
| `purchase` | action: price_view, start, restore, not_now. With start and restore, the result: done, cancelled, failed, waiting, unchecked, offline, elsewhere, nothing |

Events for features that are not built yet are added when they are. A feature built after this ticket adds its own.

**Decisions**
- It follows the same permission as crash reports.
- Never sent: the lung's name, city, location, exact cigarette counts, health or age, and nothing about cravings, what sets off a cigarette, or if-then plans.
- `purchase` never says which lung it was, its price or its item, because that shows how many have died. Firebase would log purchases in Google Play by itself, with the item and the price: switch that off.
- All events are defined in one place in the code, so that details cannot be made up on the spot.

**Blocked by:** [20: Crash reports, with permission](20-crash-reports.md)

**Status:** ready-for-agent

- [ ] Google's current rules on health data in analytics are checked and noted before building
- [ ] Every action a user can take in the app today sends exactly one event from the list
- [ ] An event that is not on the list, or with an unknown detail, cannot be sent by mistake
- [ ] Without permission nothing is sent
- [ ] The events can be seen arriving in Firebase from a test phone
- [ ] The full list, with the meaning of each event, is in the docs
- [ ] Tests check the events for the main actions, and that no private value is in them
- [ ] The privacy policy (`assets/privacy.md`) says what is measured, and no longer that nothing is
