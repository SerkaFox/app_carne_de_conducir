#!/bin/bash
# Build the Android release APK and sign it with the Prava de Ispana release key.
# Keys live outside the repo in ~/coche-data/signing (key.properties + keystores).
# The APK carries a v3 key-rotation proof (old debug key -> release key), so it
# installs over versions <= 2.0.0 that were signed with the old debug key:
#   Android 9+ verifies the release key, Android 7-8 the old key (v2).
# Usage: tools/release_apk.sh [output.apk]
# NOTE (2026-12-01): the server's Flutter needs Gradle >= 9.3, the project still has 8.14,
# so `flutter build apk` fails here until android/ is migrated. Meanwhile build on the PC
# and sign the same way (apksigner sign ... --next-signer ... --lineage).
set -euo pipefail
cd "$(dirname "$0")/.."
SIGN=${COCHE_SIGNING:-$HOME/coche-data/signing}
prop() { grep "^$1=" "$SIGN/key.properties" | cut -d= -f2- | tr -d '\r'; }
export ANDROID_HOME=${ANDROID_HOME:-$HOME/android-sdk}
BT=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)
VER=$(grep '^version:' pubspec.yaml | awk '{print $2}' | cut -d+ -f1)
OUT=${1:-build/Prava-de-Ispana-$VER.apk}
FLUTTER=${FLUTTER:-$(command -v flutter || echo "$HOME/flutter/bin/flutter")}
"$FLUTTER" build apk --release
"$BT/apksigner" sign \
  --ks "$SIGN/$(prop legacyStoreFile)" --ks-pass "pass:$(prop legacyStorePassword)" --ks-key-alias "$(prop legacyKeyAlias)" \
  --next-signer \
  --ks "$SIGN/$(prop storeFile)" --ks-pass "pass:$(prop storePassword)" --ks-key-alias "$(prop keyAlias)" \
  --lineage "$SIGN/$(prop lineageFile)" --rotation-min-sdk-version 28 \
  --out "$OUT" build/app/outputs/flutter-apk/app-release.apk
"$BT/apksigner" verify --print-certs "$OUT" | grep 'SHA-256'
echo "Signed: $OUT"
