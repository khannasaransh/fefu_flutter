# 22: Bad-air alerts

**What to build:** On a bad day the user gets a message such as "Today's air is like 6 cigarettes", even when the app is closed. The server checks the air for the user's last known grid cell and sends the message through Firebase.

**Changes to earlier decisions:** ADR-0015 planned a background task on the phone. A message from the server is more reliable, because phones often stop background tasks. Update that ADR. The owner dropped the words "Mask up", so do not use them.

**Limit:** the phone remembers what it planned itself and counts it ([ADR-0039](../adr/0039-lung-and-step-notifications.md)). An alert from the server has to join that count, and needs its place in the order.

**The place can be old:** the app learns of a trip only when it is opened ([ADR-0043](../adr/0043-no-background-location.md)). So the alert should name the place it is about.

**iPhone:** the owner has a paid Apple developer account. The push key still has to be made and uploaded (ticket [19](19-create-firebase-project.md)).

**Built:** [ADR-0045](../adr/0045-bad-air-alerts.md) has the rule and why.

**Still to do, by the owner:** give the server its key for Firebase (README, “Bad-air alerts”). The database change and both functions are on the live server, and the hourly job runs. Until the key is there, it answers “Not set up yet”. Then the first box can be checked with a real phone. So far the message was only handed to an emulator by hand. For the iPhone, see README, “Firebase”, step 5.

**Known limits (ADR-0045):** a plan that changes while the phone is offline can lead to a third notification, and the limit of 2 does not hold in Samoa, Tonga and eastern Kiribati. Beside the address, the server keeps the full days, the last alert day and the last renewal, for the daily limit and for clearing up. The iPhone code was never built, so its box is open; the switch is hidden there.

**Blocked by:** [11: Milestones and notification switches](11-milestones-and-switches.md), [14: Connect Supabase](14-connect-supabase.md), [19: Create the Firebase project](19-create-firebase-project.md)

**Status:** ready-for-human (built 2026-12-25, not committed; sent to the live server 2026-12-25)

- [ ] An alert arrives on an Android phone with the app closed, when the air in its grid cell is bad
- [x] It has its own switch in Settings, and off means the server stops sending
- [x] At most one alert a day, in the daytime where the user is, and it counts towards the limit of 2 a day
- [x] Places where the air is bad every day do not get the same alert daily without end; the rule is written down
- [x] The server keeps only what it needs to send alerts: the grid cell and the device's message address
- [x] Message addresses are removed when the user turns alerts off, or when they stop working
- [x] Tapping the alert shows today's air
- [ ] iPhone works too if its push key is set up; if not, the switch is hidden there
- [x] Tests cover the rule for bad air, the time of day and the daily limit
