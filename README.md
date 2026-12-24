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

1. Create a project and turn on **anonymous sign-ins** (Authentication settings).
2. With the Supabase CLI: `supabase link`, `supabase db push`, then `supabase functions deploy air`.
3. Run with `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...` (the publishable key).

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
