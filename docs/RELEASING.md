# Releasing Khata

Every release is built, tested, signed, checksummed, and published automatically by **GitHub Actions** (`.github/workflows/release.yml`).

## Release Checklist

1. Bump `version:` in `pubspec.yaml` (e.g. `1.5.0+9`).
2. Sync `kKhataAppVersion` in `lib/services/app_updater.dart` (e.g. `'1.5.0'`).
3. Update `CHANGELOG.md`.
4. Verify locally:
   ```bash
   flutter analyze --no-fatal-infos
   flutter test
   flutter build apk --release --target-platform android-arm64
   ```
5. Commit on `main`, push, and tag:
   ```bash
   git push origin main
   git tag v1.5.0
   git push origin v1.5.0
   ```
6. GitHub Actions automatically:
   - Runs `flutter analyze --no-fatal-infos` and `flutter test`
   - Decodes the signing keystore from GitHub Secrets (`KHATA_KEYSTORE_BASE64`, etc.)
   - Builds `Khata-vX.Y.Z.apk` (`android-arm64`, ~19–20 MB)
   - Generates `SHA256SUMS.txt`
   - Publishes the GitHub Release with `--generate-notes` (categorized via `.github/release.yml`) and marks it as **`Latest`**

## Automatic Updates on Android (Obtainium)

1. Install [Obtainium](https://obtainium.imranr.dev/) on your Android phone.
2. Tap **Add App** and paste:
   ```
   https://github.com/arpanhyd/khata-mobile
   ```
3. Obtainium automatically monitors new **`Latest`** GitHub Releases and prompts you to update in one tap without losing local expenses (same package ID & signing key).
