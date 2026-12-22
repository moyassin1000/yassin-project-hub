# Noor | نور

A refined Flutter companion for prayer, Quran reading, adhkar and trusted hadith references.

## Current preview
- Refreshed Material 3 interface with emerald, ivory and gold visual identity.
- Arabic/English app shell with RTL/LTR layout.
- Prayer times calculated locally from device location (North America method / Shafi'i default).
- Qibla bearing with live magnetic compass heading on supported devices.
- Starter adhkar set with source labels and locally saved counters.
- Quran reading-position bookmark.
- Hadith library landing page with explicit dataset status.

**Important:** this preview does not yet include the complete Quran text, a complete hadith corpus, full adhkar collection, tafsir, recitation audio, prayer notifications or production-grade compass calibration. See [implementation status](docs/STATUS.md). Religious datasets will only be included after source, accuracy and redistribution rights are verified.

## Build on GitHub
Open [GitHub Actions](https://github.com/moyassin1000/yassin-project-hub/actions). Each relevant push to `main` runs formatting, analysis, tests and Android release build. Download `noor-release-apk` from the successful run's Artifacts section.

## Local development
```bash
flutter pub get
dart format lib test
flutter analyze
flutter test
flutter run
```

See [implementation status](docs/STATUS.md) for dataset, accuracy and licensing limitations.
