# FeFu

A digital lung that breathes your air and shares your smoking habits. Ten days pass for it every real day. Everything it shows is an estimate, not medical advice.

- [CONTEXT.md](CONTEXT.md): glossary and design summary
- [docs/lung-model.md](docs/lung-model.md): every formula and its source
- [docs/adr/](docs/adr/): decisions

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
   npx supabase functions deploy air --use-api
   ```

3. Check the project from the outside: `dart run tool/check_server.dart`.
4. Add `--dart-define-from-file=server.json` to `flutter run` and `flutter build`.

After a change to the function or the settings, run the matching command of step 2 again. The database is different: `db push` sends each file in `supabase/migrations/` only once. After the first push, make every change in a **new** file there, also a change of the daily limits ([ADR-0041](docs/adr/0041-server-limits.md)).

## Google sign-in

Without these steps the app works, but does not offer to sign in ([ADR-0044](docs/adr/0044-google-sign-in.md)).

1. In the [Google Cloud console](https://console.cloud.google.com/auth/clients), make a project for FeFu and fill in the consent screen: the name, your email address, and who may use it. While it is in testing, only the accounts you list there may be able to sign in.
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

## Test

```
flutter test
cd packages/lung_model && dart test
node --test supabase/functions/air/handler_test.ts supabase/functions/air/provider_test.ts
```

The app icon and start-up pictures are generated too. After changing the drawing in `tool/build_icons.dart`, run:

```
flutter test tool/build_icons.dart
```

Pictures and words for Google Play and the App Store, and other icon options, are in [store/](store/README.md).

The 3D lung is generated. After changing its shape in `tool/build_lung.dart`, run:

```
dart run tool/build_lung.dart
```

The map behind the automatic backdrop is generated from public data. `tool/build_land.dart` says what to download and how to run it.

After changing a table in `lib/data/database.dart`: `dart run build_runner build`.
After upgrading drift or sqlite3, rebuild `web/drift_worker.js` (see `web/drift_worker.dart`) and replace `web/sqlite3.wasm` with the one from the matching [sqlite3.dart release](https://github.com/simolus3/sqlite3.dart/releases). The wrong version stops the web app from loading.
