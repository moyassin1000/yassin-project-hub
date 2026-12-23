# Noor 0.3 preview

- Shared bounded GPS flow for prayer and Qibla; cached coordinates, manual city or coordinate entry, clear permission/service messages. Location remains on device.
- Prayer methods Egypt (default), MWL, Karachi, North America, Umm al-Qura; Shafi'i/Hanafi Asr; countdown, next-day Fajr, prayer tracker. Times use device timezone.
- Offline Uthmani Quran is generated from a pinned verbatim Tanzil snapshot during CI (both Git blob hashes checked) and validated for 114 surahs, 6236 ayahs and 30 juz starts. Reader: search, juz index, adjustable type, bookmark and resume, favorites, manually completed surahs, per-ayah Alafasy streaming, external simplified tafsir.
- Bundled Hisn al-Muslim Arabic dataset, normalized search, categories, favorites, capped counters.
- Live compass on Qibla tab, shared location, magnetic compass bearing is approximate (declination not yet corrected); hardware testing remains essential.
- Selected Bukhari excerpts with source links; digital tasbih.
- GitHub Actions prepares licensed data, runs analysis/tests and builds APK. Local development: run python3 scripts/prepare_quran.py first, then flutter pub get.

Still needed: physical Android tests, full hadith library with verified per-narration references, notification scheduling/adhan alerts and permissions, production signing, offline recitation, native widget, calendar, declination correction and accessibility review. This is a preview, not a production release.
