# Noor Build #39 — Content Quality Audit and Implementation Gate

Base: `main` (Build workflow run 51132756793; commit `05fd1e0c9622516912921051cb2af18ce2e32324`)

## Purpose

Prepare the first implementation increment for the Premium Noor roadmap. Content accuracy and provenance take priority over adding features. This branch is isolated from `main`; no production branch or existing release is changed.

## Verified repository baseline

- Flutter app with Arabic/English localization and RTL/LTR layout.
- Quran reader loads bundled Uthmani text and checks 114 surahs / 6,236 ayahs; bookmarks, favorites, resume position, juz index, adjustable text and streaming recitation are present.
- CI prepares a pinned Tanzil snapshot and validates source hashes; attribution and verbatim reproduction requirements are documented in `THIRD_PARTY_NOTICES.md`.
- Adhkar are bundled from a Hisn al-Muslim-derived dataset; repository documentation explicitly says individual narrations still require scholarly review.
- Hadith screen currently contains two selected Sahih al-Bukhari excerpts, not a full corpus.
- Prayer times, Qibla, tasbih, and light/dark/paper appearance options exist.
- CI run 51132756793 completed formatting, analysis, tests, APK release build and artifact upload successfully.

## Build #39 scope

1. Establish a documented source/provenance policy for every religious dataset.
2. Require per-item source metadata for hadith and adhkar: collection/book, reference identifier, grading and grader where applicable, and attribution.
3. Do not infer a hadith grading from a collection name or from the dataset provider.
4. Preserve Quran text verbatim; never normalize, rewrite, or generate Quranic text. Validate counts and pinned source hashes in CI.
5. Keep the current limited hadith collection clearly labelled as selected excerpts until a complete, licensed, verified corpus is available.
6. Record content gaps and acceptance checks before importing any new corpus.

## Explicitly out of scope for this increment

- Adding an unverified hadith/adhkar corpus.
- Replacing Quran text or changing its source/licensing terms.
- Introducing AI-generated religious rulings or presenting generated text as scripture.
- Changing signing keys, secrets, production deployment, or the `main` branch.

## Acceptance gate

- Every imported religious item has traceable source and rights information.
- Hadith grading is item-specific and attributed; unknown grading is displayed as unknown, not guessed.
- Quran snapshot validation remains green and the text remains verbatim.
- Existing Flutter formatting, analysis and tests pass.
- A release APK is built on the branch and manually smoke-tested on a physical Android device before merge.

## Follow-on roadmap

- Build #40: Quran content integrity, offline reader QA and source attribution review.
- Build #41: structured hadith library only after corpus provenance, licensing and grading are verified.
- Build #42: unified search over verified local datasets.
- Build #43: adhkar source and grading audit.
- Build #44: premium visual-system consistency and accessibility.
- Build #45: optional advanced features after core content quality.
- Build #46: release hardening, signing and Play Store readiness.

## Current limitation

This commit records the audit and implementation gate only. It does not claim that new content has been imported or that a new APK has been built. Build and device verification must follow code changes.

## Implemented in this branch

- Added `assets/data/hadith_selected.json` as a structured, bundled selection with stable IDs, Arabic text, collection, book, reference, narrator, category, source note, grading label and grading attribution.
- Replaced the hard-coded hadith screen with a local-data library: search (including Arabic diacritic normalization), favorites, in-app source details and copy of text plus reference and grading attribution.
- Added a Flutter test that checks required metadata, unique IDs, and explicit grading attribution.
- Added the dataset to Flutter assets in `pubspec.yaml`.

The library intentionally remains a small selection; it is not represented as a comprehensive hadith corpus. The grading label is explicitly attributed to inclusion in Sahih al-Bukhari rather than claiming fresh independent authentication.

## Android corrective release

The supplied Build 39 APK was checked directly: the structured two-entry hadith asset and Quran asset were both present. Android platform generation previously used Flutter's default launcher and a constant version. The corrective CI gate now applies an original emerald/gold Noor launcher (legacy vector and adaptive icon), identifies the launcher and home/settings with the actual workflow run and attempt, and builds with a monotonic preview version code. The package ID and signing configuration are not intentionally changed. The APK verification step inspects compiled Android resources, manifest icon references, launcher label, version, archive integrity, bundled content bytes and APK signing before upload. The daily hadith card is restored, and a widget test covers search, favorites and details. A physical-device smoke test and corpus review remain release gates; no claim of comprehensive hadith coverage or production signing is made.
