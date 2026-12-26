# Draft answers for the store forms

Drafts for the owner to check and submit. They are made from [the privacy policy](../../assets/privacy.md) and the stores' help pages as of 26 December 2026. The words in quotes are the stores' own. This is not legal advice.

**Change them when the app changes:**

| When this is built | Also declare |
|---|---|
| Crash reports ([20](../../docs/tickets/20-crash-reports.md)) | Google: “Crash logs”, “Diagnostics”. Apple: “Crash Data” |
| Usage analytics ([21](../../docs/tickets/21-usage-analytics.md)) | Google: “App interactions”. Apple: “Product Interaction”. Purpose “Analytics” |

## Google Play: Data safety

| Question | Answer |
|---|---|
| Does the app collect or share data? | Yes |
| Is all of it encrypted in transit? | Yes |
| Can users ask for their data to be deleted? | Yes. In the app: Settings, Your data, Delete my data |
| Web address for deletion | The privacy policy on the web, at “Take a copy, or delete everything”. **Not there yet** (ticket [25](../../docs/tickets/25-privacy-policy.md)) |
| How accounts are made | A hidden account for everyone, without a name or password. Google sign-in is optional. Google's exact choices could not be read outside the Play Console: pick the ones that come closest |

Everything below is **collected**, **not shared**, and **stored** (so not “processed ephemerally”). Supabase and Firebase work for us as service providers. Open-Meteo gets a square of about 11 km, or the name of a city, but nothing about who asked. A picture that the user sends through the phone's share menu is not “shared” by the app: the user starts it and picks who gets it.

| Google's data type | What it is here | Required? | Purpose |
|---|---|---|---|
| “Approximate location” | The square of about 11 km, or the city picked by hand | Required | “App functionality” |
| “Health info” | Cigarettes, what set them off, what a pack costs, smoke-free answers, cravings, hours outside, air purifier, N95 days, breathing sessions, plan and goals | Required | “App functionality” |
| “Other info” | Age. With Google sign-in, also the web address of the profile picture | Required | “App functionality”, “Account management” |
| “User IDs” | The number of the hidden account. With Google sign-in, also that of the Google account | Required | “App functionality”, “Account management” |
| “Device or other IDs” | A random number for each device. With alerts on, also Firebase's address for the phone | Required | “App functionality” |
| “Name” and “Email address” | Only with Google sign-in | Optional | “Account management” |
| “Purchase history” | Which lungs and gifts were paid for and when, and which gift was used. Only once buying is switched on (`SELL_LUNGS`) | Optional | “App functionality” |
| “Other user-generated content” | The names of the lungs, and if-then plans in the user's own words | Optional | “App functionality” |

To decide yourself:

- Supabase notes with each account when it connected, from which internet address and with what kind of device. Its technical logs keep addresses too, for about a day. Neither store has a type of its own for that. The careful answer at Google is to add “Fraud prevention, security, and compliance” as a purpose for “Device or other IDs”.
- Not collected: precise location, photos, contacts, messages, crash logs, how the app is used, and an advertising ID.

## Google Play: other forms

**Health apps.** Say that the app has health features. Google's list has nothing for air quality. The closest are “Mental and Behavioral Health”, which names recovery from addiction, and “Disease Prevention and Public Health”. It is **not** a medical device and takes part in no research. The description says that it is not medical advice.

**Content rating.** Say that the app refers to tobacco. It asks people to log cigarettes, and never sells tobacco or makes it look good. No violence, sex, gambling, bad language, or contact between users. A digital lung can fall ill and die.

**Target audience.** 18 and over only.

**Ads.** None.

**App access.** All of it works without signing in. Tell the reviewers that the lung is only a few minutes old at first, so Trends and “What if?” show little until the next day.

## App Store: App Privacy

**Tracking:** no. Everything below is “linked to the user”, and the purpose is “App Functionality”.

| Apple's data type | What it is here |
|---|---|
| “Health” | Cigarettes, what set them off, what a pack costs, smoke-free answers, cravings, hours outside, air purifier, N95 days, breathing sessions, plan and goals |
| “Coarse Location” | The square of about 11 km, or the city picked by hand |
| “User ID” | The number of the hidden account |
| “Device ID” | A random number for each device, and the address for alerts once they work on iPhone |
| “Purchase History” | Which lungs and gifts were paid for and when, and which gift was used. Only once buying is switched on (`SELL_LUNGS`) |
| “Other User Content” | The names of the lungs, and if-then plans in the user's own words |
| “Other Data Types” | Age |
| “Name”, “Email Address” | Only if signing in is offered on iPhone. Not decided (ticket [27](../../docs/tickets/27-iphone-build.md)) |

## App Store: age rating

| Question | Answer |
|---|---|
| “Alcohol, Tobacco, or Drug Use or References” | Frequent. This alone gives 18+ |
| “Medical or Treatment Information” | Infrequent. The Plan speaks of medicines, and sends people to a doctor or pharmacist |
| “Health or Wellness Topics” | Yes |
| Everything else | None or no |

If the result is lower than 18+, set it higher by hand: the policy says the app is for adults.

## App Store: notes for the reviewers

```
FeFu is a digital lung for adults. It shows air pollution and smoking as an estimate, and does not measure the user’s body. No sign-in is needed.
It does not encourage smoking: logging a cigarette harms the lung, and the Plan helps people stop or cut down. The Plan shows quitline numbers to people who smoke: enter some cigarettes a day at the start to see them.
All data can be exported and deleted in Settings, Your data. Health data is never used for ads.
The first 7 days are free (“7-day Trial”). Then the lung pauses until it is bought. A lung can die of a crisis after heavy exposure, and a new one costs more then; after old age it is free. “Restore purchase” is in Settings, Your lung. A first lung can also be bought as a gift there (Settings, Your lung, Gift a lung), always through in-app purchase. The buyer gets a card with a code to send, and only the buyer can get a refund. Help with quitting is always free.
The lung is a few minutes old at first, so Trends and the comparison fill up from the next day on.
```

## Before you submit

- [ ] The privacy policy is on the web, with a name and an address, and its link opens without signing in
- [ ] The answers above still match the policy and the app
- [ ] Buying is switched on, and “Purchase history” is declared. A test version before that is submitted without both, and without the sentences about it in the notes
