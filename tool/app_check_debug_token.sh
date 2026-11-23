#!/bin/zsh
# Creates an App Check debug token for simulator/debug builds, registers it in Firebase
# and stores it in .dev/app_check.json (gitignored). The token never leaves this machine
# except to Firebase. Run once per developer machine:
#   zsh tool/app_check_debug_token.sh
#   flutter run --dart-define-from-file=.dev/app_check.json
set -e
P=agon-app-bcc57
APP=1:1040948981640:ios:dfeb53f0906b2e416a543d
OUT=.dev/app_check.json
if [[ -f $OUT ]]; then echo "$OUT already exists — nothing to do"; exit 0; fi
TOKEN=$(uuidgen | tr 'A-Z' 'a-z')
T=$(gcloud auth print-access-token)
code=$(curl -s -o /tmp/agon_appcheck.json -w '%{http_code}' -X POST \
  -H "Authorization: Bearer $T" -H "x-goog-user-project: $P" -H "Content-Type: application/json" \
  "https://firebaseappcheck.googleapis.com/v1/projects/$P/apps/$APP/debugTokens" \
  -d "{\"displayName\":\"$(hostname -s) simulator\",\"token\":\"$TOKEN\"}")
if [[ $code != 200 ]]; then echo "register failed: HTTP $code"; head -c 400 /tmp/agon_appcheck.json; exit 1; fi
mkdir -p .dev
printf '{"APP_CHECK_DEBUG_TOKEN": "%s"}\n' "$TOKEN" > $OUT
chmod 600 $OUT
echo "debug token registered and saved to $OUT"
