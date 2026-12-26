# To do: what waits for the owner

As of 26 December 2026. These are the things only you can do: accounts, keys, money, real phones and decisions. What can be built without you is in [tickets/](tickets/), marked `ready-for-agent`.

Never put a password or a key file into this folder or a chat. The publishable key and the client ID in `server.json` are the exceptions: they are public.

## Now

- [ ] **Commit the work.** Gifts (ticket 45) and the new Google Play pictures are not in Git yet.
- [ ] **Turn on bad-air alerts:** make a Firebase key and put it into Supabase as `FIREBASE_SERVICE_ACCOUNT`. Until then nobody gets an alert. Steps: [README, Bad-air alerts](../README.md#bad-air-alerts) · Ticket [22](tickets/22-bad-air-alerts.md)
- [ ] After that, run `dart run tool/check_server.dart`. Every line should say “ok”, except those about purchases, which wait for selling to be set up.
- [ ] **Turn on Google sign-in:** make two clients at Google, put the web client ID into `server.json`, and turn Google on in Supabase. Step 4 there is done. Steps: [README, Google sign-in](../README.md#google-sign-in) · Ticket [17](tickets/17-phone-sign-in.md)
- [ ] **Make the signing key,** and keep copies of it and its password in two places that are not this computer. Steps: [README, Sign the Android app](../README.md#sign-the-android-app) · Ticket [23](tickets/23-release-signing.md)
- [ ] Add an Android client at Google for that key too, or Google sign-in fails in release builds.

## Privacy policy

Steps: [README, Privacy policy](../README.md#privacy-policy) · Ticket [25](tickets/25-privacy-policy.md)

- [ ] Choose the name and the contact address it shows. Both become public.
- [ ] Have someone who knows the law read it, then approve it.
- [ ] Put it on the web.

## Google Analytics, before ticket 21 is built

Steps 1 to 4: [README, Firebase](../README.md#firebase) · Ticket [19](tickets/19-create-firebase-project.md)

- [ ] Leave Google signals off, and switch off ads personalisation for all regions.
- [ ] Keep data for 2 months, and switch off “Reset on new activity”.
- [ ] Do not link Google Ads or AdMob.

## Try it on real phones

Ticket [26](tickets/26-android-phone-test.md) has the whole list. It needs the signing key.

- [ ] **Measure first,** before the signed app is on the phone: `flutter run --profile -t tool/phone/smoothness.dart`. It takes about two minutes. Write the phone and the numbers into ticket 26.
- [ ] Use the app for some days on a slow and a newer Android phone. How smoothly the 3D lung moves on a slow one is still unknown. An emulator worked well, but says little about that.
- [ ] Try TalkBack, the screen reader, and note the battery use over a day.
- [ ] Google sign-in with a real account: sign in, reinstall and come back, choose between two lungs, delete.
- [ ] A real bad-air alert with the app closed. It needs a morning with much worse air than the week before.

## iPhone

Ticket [27](tickets/27-iphone-build.md) has the whole list. The paid Apple developer account is there.

- [ ] Get a Mac to build on. Nothing has been built for iPhone yet.
- [ ] Make the push key and upload it to Firebase, then set `IPHONE_ALERTS` in `server.json` to `true`. Steps: [README, Firebase](../README.md#firebase), step 5
- [ ] Decide about signing in: Google, plus what Apple asks for beside it, or none on iPhone.
- [ ] Decide whether iCloud backups may hold the smoking records.

## Before selling

- [ ] **Choose a paid plan for the air data.** The free one is only for apps that earn nothing, and lungs are sold from the first release. Ticket [29](tickets/29-paid-air-data.md)
- [ ] **Set up selling in both stores:** bank and tax details, the lower fee for small developers, the items and their prices, test buyers, and the server's keys. Steps: [README, Selling](../README.md#selling) · Ticket [41](tickets/41-set-up-selling.md)
- [ ] Set `SELL_LUNGS` in `server.json` to `true`. The server's part for purchases was sent on 2026-12-25, and the one for gifts on 2026-12-26; it only needs its keys first. Until then every lung is free, and stays so until it dies.
- [ ] Make the item `lung_gift` in both stores, and fill in `WEB_ADDRESS` in `server.json` for the link on the cards. Steps: [README, Selling](../README.md#selling) and [Links on gift cards](../README.md#links-on-gift-cards) · Once FeFu is in the App Store, put its address into `web/gift/index.html` · Ticket [45](tickets/45-gift-a-lung.md)
- [ ] Try a gift with two test buyers: the list is in ticket [45](tickets/45-gift-a-lung.md)
- [ ] Try real payments with a test buyer: buy, decline, pay slowly, restore, refund. The list is in ticket [42](tickets/42-buy-first-lung.md)
- [ ] Choose the countries for the launch, and check pack prices there again.
- [ ] Have someone who knows tax and consumer law look at the plan, including refunds and gifts that do not run out.
- [ ] Ask a trademark lawyer about “FeFu” before spending money on the name, or launching in China or Germany. [ADR-0027](adr/0027-name-and-icon.md)

## Before the release

- [ ] Upload the first signed build to Google Play and let Google make the app signing key. Then add an Android client at Google for that key as well.
- [ ] Check and submit the data safety, privacy and health app forms. The draft answers are in [store/listing/forms.md](../store/listing/forms.md). They need the privacy policy on the web.
- [ ] Upload the pictures and texts from [store/](../store/README.md), once buying is switched on. The App Store pictures have to be taken again on an iPhone build. Google Play’s are new since 2026-12-26. For the App Store, decide then whether the button “I want to smoke” on Home may be in them: they have to suit age 4.
- [ ] Raise the limit on new hidden accounts on the live server: `npx supabase config push`. [ADR-0041](adr/0041-server-limits.md)
- [ ] Have a doctor or a quit-smoking counsellor read the breathing step (ticket [08](tickets/08-air-steps.md)), the help with a craving ([31](tickets/31-craving-timer.md)), and the steps and if-then plans for what sets off a cigarette ([35](tickets/35-reasons-for-smoking.md)), and later the quit plan ([39](tickets/39-quit-plan-questions.md)).
- [ ] Have a native speaker read the Hindi, once it is there. Tickets [36](tickets/36-hindi-home.md) and [37](tickets/37-hindi-everywhere.md)

## Decisions

- [ ] **Accept or change the proposed decisions:** [0032 comparison](adr/0032-comparison.md), [0034 weekly steps](adr/0034-weekly-steps.md), [0036 final goal](adr/0036-final-goal-and-milestone.md), [0037 automatic backdrop](adr/0037-automatic-backdrop.md), [0038 milestones](adr/0038-reached-milestones.md), [0039 lung notifications](adr/0039-lung-and-step-notifications.md), [0040 widget](adr/0040-home-screen-widget.md), [0041 server limits](adr/0041-server-limits.md), [0042 export and delete](adr/0042-export-and-delete.md), [0043 no background location](adr/0043-no-background-location.md), [0044 Google sign-in](adr/0044-google-sign-in.md), [0045 bad-air alerts](adr/0045-bad-air-alerts.md), [0046 help with a craving](adr/0046-help-with-a-craving.md), [0047 share card](adr/0047-share-card.md), [0048 weekly summary](adr/0048-weekly-summary.md), [0049 money saved](adr/0049-money-saved.md), [0050 what sets it off](adr/0050-what-sets-it-off.md), [0052 how buying works](adr/0052-how-buying-works.md), [0053 calmer screens](adr/0053-calmer-screens.md), [0054 how gifts work](adr/0054-how-gifts-work.md), [0055 the usual day and the air so far](adr/0055-usual-day-and-air-so-far.md). They are built already.
- [ ] Should the app recommend stopping at once? Today it is only listed first. [ADR-0026](adr/0026-personal-plan.md)
- [ ] Should it ask about pregnancy, heart disease and medicines? Today everyone is told to ask a doctor or pharmacist. [ADR-0026](adr/0026-personal-plan.md)
- [ ] Choose a logo from `store/logos/`, or none. [store/README.md](../store/README.md)
- [ ] Should Trends use the path from design F? [ADR-0028](adr/0028-open-air-home.md)

## Good to know

- Supabase may pause the free project when it is hardly used for 7 days. The app then gets no new air and backs nothing up. You start it again in the dashboard.
