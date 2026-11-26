#!/bin/zsh
# Builds the signed release APK for side-loading (e.g. a Samsung phone) and puts it in
# dist/android/ with a SHA-256 checksum, ready for a GitHub release.
#
#   zsh tool/android/build_apk.sh
#
# Needs: Android SDK (docs/android/01-kurulum.md), android/key.properties
# (tool/android/create_keystore.sh) and .dev/android_app_check.json
# (tool/android/app_check_token.sh).
set -e
cd "$(dirname "$0")/../.."

[[ -f android/key.properties ]] || { echo "missing android/key.properties → zsh tool/android/create_keystore.sh"; exit 1; }
[[ -f .dev/android_app_check.json ]] || { echo "missing .dev/android_app_check.json → zsh tool/android/app_check_token.sh"; exit 1; }

VERSION=$(grep '^version:' pubspec.yaml | sed 's/version: *//')   # e.g. 1.0.0+1
NAME=${VERSION%%+*}
BUILD=${VERSION##*+}

# Phones only: 64-bit ARM (all recent phones) + 32-bit ARM (older budget models).
# x86_64 is for PC emulators only and would add ~32 MB.
flutter build apk --release --target-platform android-arm,android-arm64 \
  --dart-define-from-file=.dev/android_app_check.json

OUT=dist/android
mkdir -p $OUT
APK=$OUT/Agon-v$NAME-build$BUILD.apk
cp build/app/outputs/flutter-apk/app-release.apk "$APK"
(cd $OUT && shasum -a 256 "$(basename "$APK")" > "$(basename "$APK").sha256")

echo
echo "APK:      $APK ($(du -h "$APK" | cut -f1))"
echo "SHA-256:  $(cut -d' ' -f1 "$APK.sha256")"
echo "Next:     docs/android/03-yayin.md (GitHub release)"
