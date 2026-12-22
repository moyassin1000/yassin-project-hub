# Noor 0.3.2 — offline discovery and release readiness

## Offline unified search
- Indexes exact local bundled Quran verses (6,236 in 114 surahs), 267 adhkar entries and the existing two hadith excerpts; no new religious text or claims of independent authentication.
- Search Arabic without vowel marks, using normalized alif/ya and Arabic/Persian digits; multiple words match searchable text/metadata. Direct reference examples: `2:255`, `٢:٢٥٥`.
- Filter results by Quran, adhkar or hadith. Quran result opens the original reader at the specific verse; other results show the full original text, source, ID and available attribution. Adhkar grading is explicitly not independently reviewed.
- The Quran reader now provides explicit source attribution and an optional Tanzil link. The displayed Quranic text remains verbatim.
- Search is local, no external query API or search history collection. The library does not pretend to be a complete hadith corpus.

## Stable owner-controlled signing (configuration prepared, not activated)

The previous Build 39 and 48.1 preview APKs have different signing fingerprints. Ordinary CI previews use temporary signing credentials; direct updates may fail. Do not uninstall a previous app before protecting data. An owner signing key cannot retroactively make an APK signed by a different key updatable.

A dedicated owner-release job is available only for an explicit manual workflow dispatch on `main` with the `stable_signing` input selected. The job uses the protected GitHub environment `noor-release`. No private key or password belongs in the repository, PR, logs, artifacts, or chat.

Before activating:
1. Determine whether the original app signing keystore is still available. If available, use it; otherwise the owner must generate and securely backup a new permanent release key, understanding that this requires a one-time migration from previews.
2. In repository **Settings → Environments**, create `noor-release`, restrict deployment to the trusted `main` branch and require an owner approval where supported.
3. Store the following only as environment secrets: `NOOR_KEYSTORE_B64` (base64-encoded keystore), `NOOR_KEYSTORE_PASSWORD`, `NOOR_KEY_ALIAS`, `NOOR_KEY_PASSWORD`, `NOOR_CERT_SHA256` (the exact independently checked certificate SHA-256 fingerprint). Keep an encrypted offline backup of the key and its recovery credentials.
4. Review and merge the development changes. Manually run the Build Android APK workflow from main and select stable_signing. Use only the distinctly named owner-signed artifact for future upgrades.
5. The signing job fails if any secret is absent, the signature cannot be verified, the fingerprint differs, or APK content changes. It does not fall back to preview signing for a requested owner release. The preview artifact is separately named and not a production package.

References:
- https://developer.android.com/tools/apksigner
- https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets

## Remaining acceptance
- Test installation, upgrade with a stable owner key, actual UI, Arabic RTL, small screens, offline search, Quran jumping and backups on a physical device.
- Expand hadith corpus only after source, rights and provenance verification.
