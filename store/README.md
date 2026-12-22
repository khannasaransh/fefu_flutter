# Store assets

- `icons/`: six app icon options. Each folder has the editable `icon.svg`, the two store sizes, and the three layers for Android's adaptive icon. **None is in the app yet**: the app still uses the icon drawn by `tool/build_icons.dart`.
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

- Search for "Breathkin" as a trademark (ADR-0027).
- Both stores ask for a privacy policy link and for what data is collected. This app handles rough location and smoking records.
- Google Play also has a health apps declaration.
- Check the quitline numbers in the description again (ADR-0026).
- Take the App Store screens again from an iPhone and iPad build. These use Roboto where Apple devices show Apple's font.
