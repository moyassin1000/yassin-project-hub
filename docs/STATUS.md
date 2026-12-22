# Noor — implementation status

This is an initial working Flutter foundation, not the complete religious-content application.

Implemented: bilingual Arabic/English navigation, RTL/LTR, light/dark/paper themes, local persisted settings, manually entered prayer times, geographical qibla bearing, dhikr counters and private Quran/Hadith reading journals.

Still required: automatic prayer calculations and scheduling, actual compass sensor, verified and licensed Quran/hadith/tafsir datasets, audio recitation, memorization tools, backups, platform permission integration and production signing. Do not publish a preview as a production release.

GitHub Actions generates an Android scaffold if it is absent, then resolves dependencies, analyzes source, runs tests and builds a preview APK. GitHub Actions does not use ChatGPT to generate new code, and does not automatically implement the remaining features. GitHub service limits and storage rules still apply.
