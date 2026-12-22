# Noor | نور

A refined Flutter companion for prayer, Quran reading, adhkar and trusted hadith references.

## Current preview
- Refreshed Material 3 interface with emerald, ivory and gold visual identity.
- Arabic/English app shell with RTL/LTR layout.
- Prayer times calculated from device location using Egypt's calculation method, with GPS timeout and last-known-location fallback.
- Qibla bearing with live magnetic compass heading on supported devices.
- Bundled Hisn al-Muslim Arabic adhkar dataset with search, categories and repeat counters.
- Complete Quran surah index and Uthmani text via AlQuran Cloud, with per-surah offline cache and bookmarks.
- Hadith library landing page with explicit dataset status.

**Important:** Quran text is loaded from AlQuran Cloud while online; opened surahs are cached locally. The bundled adhkar dataset is based on Hisn al-Muslim and requires scholarly review of individual narrations and grading. Hadith corpus, tafsir, recitation audio and prayer notifications are not yet included. See THIRD_PARTY_NOTICES.md. See [implementation status](docs/STATUS.md). Religious datasets will only be included after source, accuracy and redistribution rights are verified.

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
