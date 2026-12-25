# 22: Bad-air alerts

**What to build:** On a bad day the user gets a message such as "Today's air is like 6 cigarettes", even when the app is closed. The server checks the air for the user's last known grid cell and sends the message through Firebase.

**Changes to earlier decisions:** ADR-0015 planned a background task on the phone. A message from the server is more reliable, because phones often stop background tasks. Update that ADR. The owner dropped the words "Mask up", so do not use them.

**Limit:** the phone remembers what it planned itself and counts it ([ADR-0039](../adr/0039-lung-and-step-notifications.md)). An alert from the server has to join that count, and needs its place in the order.

**The place can be old:** the app learns of a trip only when it is opened ([ADR-0043](../adr/0043-no-background-location.md)). So the alert should name the place it is about.

**iPhone:** the owner has a paid Apple developer account. The push key still has to be made and uploaded (ticket [19](19-create-firebase-project.md)).

**Blocked by:** [11: Milestones and notification switches](11-milestones-and-switches.md), [14: Connect Supabase](14-connect-supabase.md), [19: Create the Firebase project](19-create-firebase-project.md)

**Status:** ready-for-agent

- [ ] An alert arrives on an Android phone with the app closed, when the air in its grid cell is bad
- [ ] It has its own switch in Settings, and off means the server stops sending
- [ ] At most one alert a day, in the daytime where the user is, and it counts towards the limit of 2 a day
- [ ] Places where the air is bad every day do not get the same alert daily without end; the rule is written down
- [ ] The server keeps only what it needs to send alerts: the grid cell and the device's message address
- [ ] Message addresses are removed when the user turns alerts off, or when they stop working
- [ ] Tapping the alert shows today's air
- [ ] iPhone works too if its push key is set up; if not, the switch is hidden there
- [ ] Tests cover the rule for bad air, the time of day and the daily limit
