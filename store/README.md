# Store assets

- `icons/`: six app icon options. Each folder has the editable `icon.svg`, the two store sizes, and the three layers for Android's adaptive icon. **Open Air is the one in use** ([ADR-0027](../docs/adr/0027-name-and-icon.md)): upload `1-open-air/google-play-512.png` and `app-store-1024.png`. `tool/build_icons.py` puts it in the app.
- `logos/`: FeFu logo options, drawn by `tool/store/logos.py`: a symbol, and the name for light and dark backgrounds. `overview.png` shows the first six side by side, `overview-clean.png` the clean and modern second round (7 to 10). **None is chosen yet.**
- `google-play/`, `app-store/`: pictures ready to upload.
- `listing/`: names, descriptions, which picture goes where, and [draft answers for the stores' forms](listing/forms.md).

The screens are the real app, run by `tool/store/capture.dart`. The weeks each lung lived through are made up; the numbers and faces come from the lung model.

## Make them again

```
flutter test tool/store/capture.dart
python tool/store/icons.py
python tool/store/build.py
```

Needs Chrome, Pillow, and Cooper Black (it comes with Microsoft Office).

## Before you upload

- Read what the trademark search found (ADR-0027), and search again in countries it did not cover.
- The description says what a lung costs. Leave that part out until buying is built (tickets [42](../docs/tickets/42-buy-first-lung.md) and [43](../docs/tickets/43-buy-next-lung.md)).
- Both stores ask for a privacy policy link and for what data is collected: see [listing/forms.md](listing/forms.md). The policy is `assets/privacy.md`, and README.md in the main folder says how to put it on the web (“Privacy policy”). Google Play also asks for a page about deleting an account: use the same link, it has a section on that.
- Check the quitline numbers in the app again (ADR-0026). Last time: 2026-12-25, all correct.
- Raise the limit on new hidden accounts on the server: `npx supabase config push` ([ADR-0041](../docs/adr/0041-server-limits.md)).
- Take the App Store screens again from an iPhone and iPad build. These use Roboto where Apple devices show Apple's font.
