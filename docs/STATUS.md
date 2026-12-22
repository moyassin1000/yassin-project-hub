# Noor — implementation status

## Implemented in the current preview
- Premium Material 3 visual refresh with emerald, ivory and gold palette.
- Five-section navigation: Home, Quran, Adhkar, Qibla and Hadith.
- Arabic/English direction-aware shell and persisted appearance preferences.
- Automatic local prayer-time calculation from device location using the North America calculation method and Shafi'i madhab as the current default.
- Qibla bearing calculation and live magnetic compass heading where the device exposes a compass sensor.
- Initial, explicitly limited adhkar sample with references and locally persisted counters.
- Quran reading-position bookmark.
- Clear in-app notices where verified/licensed full datasets are not yet integrated.

## Not yet complete
- Full Quran Uthmani text, surah/juz/page index, tafsir and licensed recitation audio.
- Complete, curated adhkar dataset with reviewed references and all categories.
- Complete hadith database with per-narration grading and licensing review.
- Prayer notifications, adhan audio, calculation-method and madhab settings UI.
- Compass calibration, declination correction and physical-device QA across supported hardware.
- Backup/export, full accessibility review, production signing and store release.

## Important accuracy notes
- A gyroscope alone cannot establish absolute north. The live heading is supplied by the device compass/magnetometer; gyroscope data can assist motion tracking/stabilization only when a sensor-fusion implementation is added and validated.
- The prayer-time calculation method is currently North America with Shafi'i madhab as a default, not a universal setting. Users must be able to choose a method and madhab before production release.
- The adhkar included in this preview are a small starter selection, not the complete collection.
- No full Quran or hadith corpus is bundled until its source, wording, grading and redistribution licence are verified.

## Build
GitHub Actions runs dependency resolution, Dart formatting, Flutter analysis, tests and Android release APK build. The APK is a preview artifact and must not be marketed as a complete or production-ready Islamic library.
