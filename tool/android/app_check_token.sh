#!/bin/zsh
# Registers an App Check debug token for the Android app and saves it to
# .dev/android_app_check.json (gitignored).
#
# Why: Play Integrity (the normal Android App Check provider) only accepts apps installed
# from Google Play. A side-loaded APK (course submission) proves itself with this token
# instead. Anyone who unpacks the APK could read it, so keep the APK private and revoke
# the token afterwards (Firebase console → App Check → Apps → Agon Android → Manage debug
# tokens). Server quotas still apply.
#
#   zsh tool/android/app_check_token.sh
set -e
cd "$(dirname "$0")/../.."
P=agon-app-bcc57
APP=1:1040948981640:android:f1eccc6aae16eacc6a543d
OUT=.dev/android_app_check.json
if [[ -f $OUT ]]; then echo "$OUT already exists — nothing to do"; exit 0; fi
TOKEN=$(uuidgen | tr 'A-Z' 'a-z')
T=$(gcloud auth print-access-token)
RESP=$(mktemp)
code=$(curl -s -o "$RESP" -w '%{http_code}' -X POST \
  -H "Authorization: Bearer $T" -H "x-goog-user-project: $P" -H "Content-Type: application/json" \
  "https://firebaseappcheck.googleapis.com/v1/projects/$P/apps/$APP/debugTokens" \
  -d "{\"displayName\":\"Android APK $(date +%Y-%m-%d)\",\"token\":\"$TOKEN\"}")
if [[ $code != 200 ]]; then echo "register failed: HTTP $code"; head -c 400 "$RESP"; exit 1; fi
mkdir -p .dev
printf '{"APP_CHECK_DEBUG_TOKEN": "%s"}\n' "$TOKEN" > $OUT
chmod 600 $OUT
echo "Android App Check debug token registered and saved to $OUT"
