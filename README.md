# FeFu

A digital lung that breathes your air and shares your smoking habits. Ten days pass for it every real day. Everything it shows is an estimate, not medical advice.

- [CONTEXT.md](CONTEXT.md): glossary and design summary
- [docs/lung-model.md](docs/lung-model.md): every formula and its source
- [docs/adr/](docs/adr/): decisions
- [docs/todo.md](docs/todo.md): what waits for the owner

## Run

```
flutter pub get
flutter run -d chrome
```

Without server settings, debug builds call Open-Meteo directly and nothing is backed up. Release builds refuse to start without them.

## Connect Supabase

1. Create a project ([ticket 13](docs/tickets/13-create-supabase-project.md) has every step) and put its address and the **publishable** key in `server.json`. Both end up inside the app, so they may be committed. The secret key may not: a test fails if it is there.
2. Send our part to the project, with Node.js 20 or later. `link` asks which project. The last three ask before they change anything: answer `y`, because Enter alone means no. They may ask for the database password.

   ```
   npx supabase login
   npx supabase link
   npx supabase config push
   npx supabase db push --remote
   npx supabase functions deploy air alerts purchases --use-api
   ```

   `supabase/migrations/20261225000001_alerts_schedule.sql` names the project’s address. For another project, change it there first.

3. Check the project from the outside: `dart run tool/check_server.dart`.
4. Add `--dart-define-from-file=server.json` to `flutter run` and `flutter build`.

After a change to the function or the settings, run the matching command of step 2 again. The database is different: `db push` sends each file in `supabase/migrations/` only once. After the first push, make every change in a **new** file there, also a change of the daily limits ([ADR-0041](docs/adr/0041-server-limits.md)).

## Google sign-in

Without these steps the app works, but does not offer to sign in ([ADR-0044](docs/adr/0044-google-sign-in.md)).

1. In the [Google Cloud console](https://console.cloud.google.com/auth/clients), open the project `fefu-37eaf`, which Firebase made, and fill in the consent screen: the name, your email address, and who may use it. While it is in testing, only the accounts you list there may be able to sign in.
2. Create two OAuth clients in it:
   - **Web application**. It needs no addresses. Its client ID goes into `server.json` as `GOOGLE_CLIENT_ID`. Its secret does not.
   - **Android**, with the package name `com.app.fefu` and the SHA-1 of the key that signs the app. For test builds from this computer, this shows it:

     ```
     keytool -list -v -alias androiddebugkey -storepass android -keystore %USERPROFILE%\.android\debug.keystore
     ```

     Each signing key needs an Android client of its own: later also the release key, and the one Google Play signs with.
3. In Supabase, under Authentication, Sign In / Providers, turn on **Google** and paste the web client ID under Client IDs. Leave the nonce check on.
4. Turn on manual linking with `npx supabase config push`, and send the air function again with `npx supabase functions deploy air --use-api`.

If the account chooser closes and nothing happens, the setup at Google is usually wrong: Android reports that like a cancelled sign-in.

## Firebase

Bad-air alerts use the Firebase project **`fefu-37eaf`** ([ADR-0045](docs/adr/0045-bad-air-alerts.md)). Crash reports and analytics will too. On Android and iPhone Firebase starts by itself with the app, but sends nothing until alerts are on.

| File | For |
|---|---|
| `android/app/google-services.json` | Android build |
| `ios/Runner/GoogleService-Info.plist` | iPhone build |
| `lib/firebase_options.dart` | the app itself |

These name the project and hold no secret. To make them again, run `flutterfire configure`. `test/services/firebase_settings_test.dart` checks that Android and iPhone name the same project, and that the app reads no advertising ID.

Only the owner can set these, once Google Analytics is on for the project:

1. In [Google Analytics](https://analytics.google.com/), Admin, Data collection and modification, Data collection: leave **Google signals** off.
2. On the same page, under the advanced settings for ads personalisation, switch it off for **all regions**.
3. Under Data retention, choose **2 months** for events and for users, and switch off “Reset on new activity”. It is the shortest period there is, and long enough to see whether people come back after a month.
4. In the Firebase console, do not link Google Ads or AdMob.
5. For alerts on iPhones, make a push key: in the [Apple developer account](https://developer.apple.com/account/resources/authkeys/list), Keys, add one with **Apple Push Notifications service (APNs)**. Apple lets you download it only once, so keep a safe copy. Then upload it in the Firebase console under Project settings, Cloud Messaging, at the iPhone app, with its Key ID and your Team ID. The key is a secret: never put it in this folder. Alerts on Android need no key. Then set `IPHONE_ALERTS` in `server.json` to `true`.

### Bad-air alerts

The server needs permission to send them. Until then nobody gets one.

1. In the [Google Cloud console](https://console.cloud.google.com/iam-admin/serviceaccounts?project=fefu-37eaf), create a service account named `alerts`. Give it only the role **Firebase Cloud Messaging API Admin**.
2. Open it, then Keys, Add key, Create new key, JSON. A file is downloaded.
3. In the Supabase dashboard, under Edge Functions, Secrets, add `FIREBASE_SERVICE_ACCOUNT` and paste the whole content of the file.
4. Delete the file. It is a secret: never put it in this folder. If you lose it, make a new key.

The database starts the `alerts` function at 7 minutes past every hour. What it did is in the dashboard under Edge Functions, alerts, Logs.

## Selling

Lungs are paid for through Google Play and the App Store only ([ADR-0052](docs/adr/0052-how-buying-works.md)). It is built and switched off: until the last step, every lung is free. Ticket [41](docs/tickets/41-set-up-selling.md) has the item IDs, the first prices and what else to think of. Google and Apple rename their menus now and then, so a name below may differ a little.

First choose a paid plan for the air data (ticket [29](docs/tickets/29-paid-air-data.md)): the free one is only for apps that earn nothing.

### Google Play

1. In the [Play Console](https://play.google.com/console/), open Settings, Payments profile, and fill in your bank and tax details. Apply for the 15% service fee.
2. Upload a signed build to a test track, such as internal testing. Items can only be made after that.
3. Under Monetize with Play, Products, One-time products, make `lung_1`, `lung_2`, `lung_3`, `lung_4`, `lung_more` and `lung_gift`, which costs the same as `lung_1`. Copy the IDs exactly: they can never be changed. Give each one way to buy it, its price for each country, and activate it. The app shows no price until the five lungs are active, and sells gifts once the last one is.
4. Under Settings, License testing, add the Google accounts of your test buyers. They pay nothing.
5. Make the server's key:
   - In the [Google Cloud console](https://console.cloud.google.com/iam-admin/serviceaccounts?project=fefu-37eaf), turn on the **Google Play Android Developer API** and create a service account named `purchases`, without any role.
   - In the Play Console, under Users and permissions, invite its email address. For this app only, allow it to view financial data and orders, and to manage orders and subscriptions.
   - Back in the Google Cloud console, open it, then Keys, Add key, JSON.
   - In the Supabase dashboard, under Edge Functions, Secrets, add `GOOGLE_PLAY_SERVICE_ACCOUNT` and paste the whole content of the file. Then delete the file.

   It can take a day until Google accepts a new key.

**To give someone their money back,** find the order under Order management, choose Refund, and also choose to **remove the entitlement**. Without that the lung goes on.

### App Store

1. In [App Store Connect](https://appstoreconnect.apple.com/), under Business, accept the Paid Apps agreement and fill in your bank and tax details. Apply for the [Small Business Program](https://developer.apple.com/app-store/small-business-program/).
2. In the app, under In-App Purchases, make the same items: `lung_1` to `lung_4` as **Non-Consumable**, `lung_more` and `lung_gift` as **Consumable**. Then `trial_7_days` as Non-Consumable, free, with the name **7-day Trial**.
3. Under Users and Access, Integrations, In-App Purchase, make a key. Apple lets you download it only once. In Supabase, add three secrets: `APPLE_PURCHASE_ISSUER_ID`, `APPLE_PURCHASE_KEY_ID`, and `APPLE_PURCHASE_KEY` with the whole content of the `.p8` file. Then delete the file.
4. Under Users and Access, Sandbox, add test buyers.
5. On the Mac, add the capability **In-App Purchase** to the app in Xcode.

### Switch it on

1. Send the server's part: `npx supabase db push --remote`, then `npx supabase functions deploy purchases --use-api`. Then `dart run tool/check_server.dart`.
2. Set `SELL_LUNGS` in `server.json` to `true` and build the app. **It counts for both phones at once:** while a store is not ready, the app there shows no price and nobody can buy. So make no public release for that phone before.
3. Try it with a test buyer: the list is in ticket [42](docs/tickets/42-buy-first-lung.md).

A lung that starts while selling is off stays free until it dies.

### Links on gift cards

A gift is sent as a card with a code, and with a link if you fill in `WEB_ADDRESS` in `server.json`: where `scripts/deploy.sh web` puts the web app, such as `https://example.com`, without a slash at the end. The page behind the link is `web/gift/index.html` and goes online with the web app. Open the address followed by `/gift/#K7QD-4MXP-9TRA` to see it ([ADR-0054](docs/adr/0054-how-gifts-work.md)).

## Sign the Android app

A release build needs your own key. Without it, the build stops and says so. `flutter run` and `flutter run --profile` need none.

1. Make the key, in this folder. Git ignores it. It asks for a password, twice, and for your name. Pick a long password.

   ```powershell
   keytool -genkeypair -v -keystore upload.jks -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Add these lines at the end of `android/local.properties`, each on its own line. Git ignores that file too. Use the same password twice:

   ```
   KEYSTORE_PASSWORD=your password
   KEY_ALIAS=upload
   KEY_PASSWORD=your password
   ```

   If the password has a `\`, write it twice here.

3. **Keep a copy of `upload.jks` and of the password** in two places that are not this computer, such as a password manager and a USB stick.
4. Build the file for Google Play: `flutter build appbundle --release --dart-define-from-file=server.json`. It is `build/app/outputs/bundle/release/app-release.aab`.
5. On the first upload, let Google Play make the app signing key (Play App Signing). Yours is then only the upload key, and Google can replace it if you lose it.
6. For Google sign-in, add an Android client for each key, as above. The SHA-1 of yours comes from `keytool -list -v -alias upload -keystore upload.jks`. Google’s is in the Play Console, under app signing.

A phone that has a test build with the debug key has to uninstall it first, which deletes its lung unless you are signed in.

## Deploy test versions

`scripts/deploy.sh` puts the web app on Vercel, and a signed APK on Firebase App Distribution for testers. `ANDROID_FORMAT=aab scripts/deploy.sh distribute` sends an app bundle instead, which Firebase takes only when the app is linked to Google Play. Run it in Git Bash:

```
scripts/deploy.sh              # web and Android (on a Mac also the iPhone)
scripts/deploy.sh web          # only Vercel
scripts/deploy.sh distribute   # only Firebase App Distribution
```

Each run raises the version in `pubspec.yaml`. Commit that yourself: the script stages and commits nothing. Settings that differ go into `scripts/deploy.env`, see `scripts/deploy.env.example`.

Once, before the first run:

1. **Vercel:** in this folder, run `vercel project add fefu`, then `vercel link --project fefu`. The link is kept in `.vercel`, which Git ignores. Do not connect a Git repository in Vercel: it cannot build Flutter by itself.
2. **Firebase:** in the [console](https://console.firebase.google.com/project/fefu-37eaf/appdistribution), open App Distribution, choose the Android app and press **Get started**. Under Testers & Groups, make a group with the alias `fefu` and add the testers.
3. **Android:** make the signing key, as above.

The web address is public. No lungs are sold on the web, so they are free there ([ADR-0035](docs/adr/0035-paying-for-a-lung.md)).

## Privacy policy

The app shows `assets/privacy.md`, in Settings and on the first screen. Both stores also need it as a web page.

1. In `assets/privacy.md`, write your name and an address for questions where it says “to be added”. Both become public. Change the date at the top.
2. Let somebody who knows the law read it.
3. Make the page: `dart run tool/build_privacy_page.dart`. It refuses while something is missing.
4. Put it on the web. Firebase Hosting is free for this: `npx firebase-tools login`, then `npx firebase-tools deploy --only hosting --project fefu-37eaf`. The address is then https://fefu-37eaf.web.app/privacy, for both stores.

Whoever adds a feature that uses data in a new way changes the text first, and makes the page again.

## Test

```
flutter test
cd packages/lung_model && dart test
node --test supabase/functions/air/handler_test.ts supabase/functions/air/provider_test.ts supabase/functions/alerts/handler_test.ts supabase/functions/alerts/firebase_test.ts supabase/functions/purchases/handler_test.ts supabase/functions/purchases/stores_test.ts
```

How smoothly the lung moves on a phone, for all looks and backdrops and the 3D lung. Connect a phone with USB debugging on, then run this. It takes about two minutes, uses a made-up lung, and shows the slowest ones first:

```
flutter run --profile -t tool/phone/smoothness.dart
```

It has the app ID of the real app. If a signed FeFu is on that phone, Android refuses to put this one over it. Removing the signed one deletes its lung, so measure before you install it.

The app icon and start-up pictures are generated too, from the option chosen in `tool/build_icons.py`. After changing it, or its drawing in `tool/store/icons.py`, run this (it needs Chrome and Pillow):

```
python tool/store/icons.py
python tool/build_icons.py
```

Pictures and words for Google Play and the App Store, and other icon options, are in [store/](store/README.md).

The 3D lung is generated. After changing its shape in `tool/build_lung.dart`, run:

```
dart run tool/build_lung.dart
```

The map behind the automatic backdrop is generated from public data. `tool/build_land.dart` says what to download and how to run it.

After changing a table in `lib/data/database.dart`: `dart run build_runner build`.
After upgrading drift or sqlite3, rebuild `web/drift_worker.js` (see `web/drift_worker.dart`) and replace `web/sqlite3.wasm` with the one from the matching [sqlite3.dart release](https://github.com/simolus3/sqlite3.dart/releases). The wrong version stops the web app from loading.
