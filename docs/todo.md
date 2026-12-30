# To do: what stands between FeFu and the launch

As of 27 December 2026, in the order to do it. Most of these are things only you can do: accounts, keys, money, real phones and decisions. What can be built without you is in [tickets/](tickets/), marked `ready-for-agent`.

The order assumes **Android first**, because nothing has been built for iPhone yet.

Never put a password or a key file into this folder or a chat. The publishable key and the client ID in `server.json` are the exceptions: they are public. `upload.jks` lies here too, but Git ignores it.

## 1. Start now, because these take the longest

- [ ] **Choose the kind of Google Play account.** Google wants an [organization account](https://support.google.com/googleplay/android-developer/answer/10788890?hl=en) for “health apps, such as medical apps”. Whether FeFu is one is not clear, so ask Google before you register. An organization needs a D-U-N-S number, which can take weeks.
- [ ] **Find testers.** A personal account made after 13 November 2023 needs a closed test with [at least 12 testers for 14 days in a row](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en) before it may release.
- [ ] **Decide whether to sell from the first release.** [ADR-0035](adr/0035-paying-for-a-lung.md) says yes, and then part 5 comes before the launch. If you start for free instead, change that ADR: lungs born before selling is on stay free until they die.
- [ ] **Decide about the new air source, before the release.** Put aside on 29 December 2026: until then FeFu is tested as a free app, with selling off (`SELL_LUNGS` is `false`) and Open-Meteo’s free service, which is only for apps that earn nothing. The free air files and the list of cities are built, but never sent to the server. They wait in a Git stash on this computer only: “free air files (ADR-0056): decide before release”. To bring them back, commit other work first, find its number with `git stash list`, then `git stash pop`. Ticket [29](tickets/29-paid-air-data.md)
- [ ] **Have a doctor or a quit-smoking counsellor read** the breathing step (ticket [08](tickets/08-air-steps.md)), the help with a craving ([31](tickets/31-craving-timer.md)), and the steps and if-then plans for what sets off a cigarette ([35](tickets/35-reasons-for-smoking.md)).
- [ ] **Find someone who knows the law** for the privacy policy (part 3), and someone who knows tax and consumer law for selling (part 5).
- [ ] Ask a trademark lawyer about “FeFu” before spending money on the name, or launching in China or Germany. [ADR-0027](adr/0027-name-and-icon.md)

## 2. Code, keys and server

- [ ] **Commit the work.** On 27 December about 30 changed files were not in Git yet.
- [ ] **Keep copies of the signing key** `upload.jks` and of its password in two places that are not this computer. The key is made and its passwords are filled in. Steps: [README, Sign the Android app](../README.md#sign-the-android-app) · Ticket [23](tickets/23-release-signing.md)
- [ ] **Turn on bad-air alerts:** make a Firebase key and put it into Supabase as `FIREBASE_SERVICE_ACCOUNT`. Until then nobody gets an alert. Steps: [README, Bad-air alerts](../README.md#bad-air-alerts) · Ticket [22](tickets/22-bad-air-alerts.md)
- [ ] **Turn on Google sign-in:** make two clients at Google, put the web client ID into `server.json`, and turn Google on in Supabase. Step 4 there is done. Steps: [README, Google sign-in](../README.md#google-sign-in) · Ticket [17](tickets/17-phone-sign-in.md)
- [ ] Add an Android client at Google for the signing key too, or Google sign-in fails in release builds.
- [ ] Raise the limit on new hidden accounts on the live server from 30 to 300 an hour: `npx supabase config push`. [ADR-0041](adr/0041-server-limits.md)
- [ ] After all that, run `dart run tool/check_server.dart`. Every line should say “ok”, except those that ask a store about a payment, which wait for part 5.
- [ ] Advised: have crash reports built before the closed test, or you will not see crashes on other phones. They change the privacy policy and the store forms. Ticket [20](tickets/20-crash-reports.md)
- [ ] Advised: decide about a paid Supabase plan. The free one can be paused, and its database holds 500 MB.

## 3. Privacy policy and store page

Steps for the policy: [README, Privacy policy](../README.md#privacy-policy) · Ticket [25](tickets/25-privacy-policy.md)

- [ ] Choose the name and the contact address it shows. Both become public.
- [ ] Have someone who knows the law read it, then approve it.
- [ ] Put it on the web. On 27 December there was nothing at https://fefu-37eaf.web.app/privacy yet.
- [ ] Check and submit the data safety, health, content rating and audience forms. The draft answers are in [store/listing/forms.md](../store/listing/forms.md). They need the privacy policy on the web.
- [ ] Upload the pictures and texts for Google Play from [store/](../store/README.md). The pictures are new since 2026-12-26. While selling is off, leave out “WHAT IT COSTS”. Until alerts are on, leave out the sentence about much worse air.
- [ ] Choose a logo from `store/logos/`, or none. [store/README.md](../store/README.md)

## 4. Try it on real Android phones

Ticket [26](tickets/26-android-phone-test.md) has the whole list.

- [ ] **Measure first,** before the signed app is on the phone: `flutter run --profile -t tool/phone/smoothness.dart`. It takes about two minutes. Write the phone and the numbers into ticket 26.
- [ ] **Build a new signed file.** The one from 26 December is older than gifts. Steps: [README, Sign the Android app](../README.md#sign-the-android-app), step 4
- [ ] Use the app for some days on a slow and a newer Android phone. How smoothly the 3D lung moves on a slow one is still unknown. An emulator worked well, but says little about that.
- [ ] Try TalkBack, the screen reader, and note the battery use over a day.
- [ ] Google sign-in with a real account: sign in, reinstall and come back, choose between two lungs, delete.
- [ ] A real bad-air alert with the app closed. It needs a morning with much worse air than the week before.
- [ ] Upload the signed file to Google Play and let Google make the app signing key. Then add an Android client at Google for that key as well.
- [ ] Run the closed test, mend what it finds, then apply for the release.

## 5. Before selling

- [ ] **Choose the air data.** The free one is only for apps that earn nothing. First ask Open-Meteo whether a paid app may read its public files, which cost nothing. Otherwise its paid plan is about $29 a month, a price we have not confirmed. City search needs a new source too. [Research](research/air-data-providers.md) · Ticket [29](tickets/29-paid-air-data.md)
- [ ] Choose the countries for the launch, and check pack prices there again.
- [ ] Have someone who knows tax and consumer law look at the plan, including refunds and gifts that do not run out.
- [ ] **Set up selling in Google Play:** bank and tax details, the lower fee for small developers, the six items with their prices (`lung_1` to `lung_4`, `lung_more` and `lung_gift`), and test buyers. It needs a signed build in a test track. Steps: [README, Selling](../README.md#selling) · Ticket [41](tickets/41-set-up-selling.md)
- [ ] Put the server's key into Supabase as `GOOGLE_PLAY_SERVICE_ACCOUNT`. It can take a day until Google accepts it.
- [ ] Fill in `WEB_ADDRESS` in `server.json` for the link on gift cards. Steps: [README, Links on gift cards](../README.md#links-on-gift-cards) · Ticket [45](tickets/45-gift-a-lung.md)
- [ ] Set `SELL_LUNGS` in `server.json` to `true`, and build again. The server's part for purchases was sent on 2026-12-25, and the one for gifts on 2026-12-26; it only needs its keys first. Until then every lung is free, and stays so until it dies. **It counts for iPhone too:** make no public release there before the App Store is set up.
- [ ] Try real payments with a test buyer: buy, decline, pay slowly, restore, refund. The list is in ticket [42](tickets/42-buy-first-lung.md)
- [ ] Try a gift with two test buyers: the list is in ticket [45](tickets/45-gift-a-lung.md)
- [ ] Put “WHAT IT COSTS” into the store text, and declare “Purchase history” in the data safety form.

## 6. After the Android launch

### iPhone

Ticket [27](tickets/27-iphone-build.md) has the whole list. The paid Apple developer account is there.

- [ ] Get a Mac to build on. Nothing has been built for iPhone yet.
- [ ] Make the push key and upload it to Firebase, then set `IPHONE_ALERTS` in `server.json` to `true`. Steps: [README, Firebase](../README.md#firebase), step 5
- [ ] Decide about signing in: Google, plus what Apple asks for beside it, or none on iPhone.
- [ ] Decide whether iCloud backups may hold the smoking records.
- [ ] Set up selling in the App Store: the same items, the free “7-day Trial”, test buyers, and the server's three secrets. Steps: [README, Selling](../README.md#selling) · Ticket [41](tickets/41-set-up-selling.md)
- [ ] Take the App Store pictures again on an iPhone build. Decide then whether the button “I want to smoke” on Home may be in them: they have to suit age 4.
- [ ] Once FeFu is in the App Store, put its address into `web/gift/index.html`. Ticket [45](tickets/45-gift-a-lung.md)

### Google Analytics, before ticket 21 is built

Steps 1 to 4: [README, Firebase](../README.md#firebase) · Tickets [19](tickets/19-create-firebase-project.md) and [21](tickets/21-usage-analytics.md)

- [ ] Leave Google signals off, and switch off ads personalisation for all regions.
- [ ] Keep data for 2 months, and switch off “Reset on new activity”.
- [ ] Do not link Google Ads or AdMob.

### New features

- [ ] Choose what is built next: Hindi ([36](tickets/36-hindi-home.md), [37](tickets/37-hindi-everywhere.md)), quitline hours ([38](tickets/38-quitline-hours.md)), the quit plan ([39](tickets/39-quit-plan-questions.md)), the first two weeks ([40](tickets/40-first-two-weeks.md)), or automatic checks on every push ([44](tickets/44-automatic-checks.md)).
- [ ] Have a native speaker read the Hindi, once it is there.
- [ ] Have a doctor or a quit-smoking counsellor read the quit plan, once it is there.

## Decisions

None of these holds up the launch.

- [ ] **Accept or change the proposed decisions:** [0032 comparison](adr/0032-comparison.md), [0034 weekly steps](adr/0034-weekly-steps.md), [0036 final goal](adr/0036-final-goal-and-milestone.md), [0037 automatic backdrop](adr/0037-automatic-backdrop.md), [0038 milestones](adr/0038-reached-milestones.md), [0039 lung notifications](adr/0039-lung-and-step-notifications.md), [0040 widget](adr/0040-home-screen-widget.md), [0041 server limits](adr/0041-server-limits.md), [0042 export and delete](adr/0042-export-and-delete.md), [0043 no background location](adr/0043-no-background-location.md), [0044 Google sign-in](adr/0044-google-sign-in.md), [0045 bad-air alerts](adr/0045-bad-air-alerts.md), [0046 help with a craving](adr/0046-help-with-a-craving.md), [0047 share card](adr/0047-share-card.md), [0048 weekly summary](adr/0048-weekly-summary.md), [0049 money saved](adr/0049-money-saved.md), [0050 what sets it off](adr/0050-what-sets-it-off.md), [0052 how buying works](adr/0052-how-buying-works.md), [0053 calmer screens](adr/0053-calmer-screens.md), [0054 how gifts work](adr/0054-how-gifts-work.md), [0055 the usual day and the air so far](adr/0055-usual-day-and-air-so-far.md). They are built already.
- [ ] Should the app recommend stopping at once? Today it is only listed first. [ADR-0026](adr/0026-personal-plan.md)
- [ ] Should it ask about pregnancy, heart disease and medicines? Today everyone is told to ask a doctor or pharmacist. [ADR-0026](adr/0026-personal-plan.md)
- [ ] Should Trends use the path from design F? [ADR-0028](adr/0028-open-air-home.md)

## Good to know

- Supabase may pause the free project when it is hardly used for 7 days. The app then gets no new air and backs nothing up. You start it again in the dashboard.
