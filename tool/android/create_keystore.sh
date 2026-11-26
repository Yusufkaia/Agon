#!/bin/zsh
# Creates the release signing key for the Android app (once per project).
#
#   .dev/android/agon-release.jks   the key (gitignored)
#   android/key.properties          where Gradle finds it (gitignored)
#
# Back up .dev/android/ somewhere safe: an installed APK can only be updated by an APK
# signed with the same key. Never commit or share these two files.
#
#   zsh tool/android/create_keystore.sh
set -e
cd "$(dirname "$0")/../.."
KS=.dev/android/agon-release.jks
PROPS=android/key.properties
if [[ -f $KS ]]; then echo "$KS already exists — nothing to do"; exit 0; fi
mkdir -p .dev/android
PASS=$(openssl rand -base64 24 | tr -d '/+=' | cut -c1-24)
keytool -genkeypair -v -keystore $KS -alias agon -keyalg RSA -keysize 4096 -validity 10000 \
  -storepass "$PASS" -keypass "$PASS" \
  -dname "CN=Agon, O=Agon, C=TR" >/dev/null 2>&1
chmod 600 $KS
cat > $PROPS <<EOF
storeFile=$PWD/$KS
storePassword=$PASS
keyAlias=agon
keyPassword=$PASS
EOF
chmod 600 $PROPS
echo "Release key created: $KS (back it up), config: $PROPS"
