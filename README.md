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
   npx supabase functions deploy air alerts --use-api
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

## Sign the Android app

A release build needs your own key. Without it, the build stops and says so. `flutter run` and `flutter run --profile` need none.

1. Make the key, outside this folder. It asks for a password, twice, and for your name. Pick a long password.

   ```powershell
   keytool -genkeypair -v -keystore "$HOME\fefu-upload.jks" -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Create the file `android/key.properties`. Git ignores it. Use `/` in the path, and the same password twice:

   ```
   storeFile=C:/Users/you/fefu-upload.jks
   storePassword=your password
   keyAlias=upload
   keyPassword=your password
   ```

   If the password has a `\`, write it twice here.

3. **Keep a copy of `fefu-upload.jks` and of the password** in two places that are not this computer, such as a password manager and a USB stick.
4. Build the file for Google Play: `flutter build appbundle --release --dart-define-from-file=server.json`. It is `build/app/outputs/bundle/release/app-release.aab`.
5. On the first upload, let Google Play make the app signing key (Play App Signing). Yours is then only the upload key, and Google can replace it if you lose it.
6. For Google sign-in, add an Android client for each key, as above. The SHA-1 of yours comes from `keytool -list -v -alias upload -keystore "$HOME\fefu-upload.jks"`. Google’s is in the Play Console, under app signing.

A phone that has a test build with the debug key has to uninstall it first, which deletes its lung unless you are signed in.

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
node --test supabase/functions/air/handler_test.ts supabase/functions/air/provider_test.ts supabase/functions/alerts/handler_test.ts supabase/functions/alerts/firebase_test.ts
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
