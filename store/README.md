# Store assets

- `icons/`: six app icon options. Each folder has the editable `icon.svg`, the two store sizes, and the three layers for Android's adaptive icon. **Open Air is the one in use** ([ADR-0027](../docs/adr/0027-name-and-icon.md)): upload `1-open-air/google-play-512.png` and `app-store-1024.png`. `tool/build_icons.py` puts it in the app.
- `logos/`: FeFu logo options, drawn by `tool/store/logos.py`: a symbol, and the name for light and dark backgrounds. `overview.png` shows the first six side by side, `overview-clean.png` the clean and modern second round (7 to 10). **None is chosen yet.**
- `google-play/`, `app-store/`: pictures ready to upload.
- `listing/`: names, descriptions and which picture goes where.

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
- Both stores ask for a privacy policy link and for what data is collected. The text is `assets/privacy.md`, and README.md in the main folder says how to put it on the web (“Privacy policy”). Google Play also asks for a page about deleting an account: use the same link, it has a section on that.
- Google Play also has a health apps declaration.
- Check the quitline numbers in the description again (ADR-0026).
- Take the App Store screens again from an iPhone and iPad build. These use Roboto where Apple devices show Apple's font.
