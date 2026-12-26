#!/usr/bin/env bash
set -euo pipefail
: "${ANDROID_KEYSTORE_PASSWORD:?Missing Android signing password}"
: "${ANDROID_KEYSTORE_BASE64:?Missing Android keystore}"
umask 077
tmp=$(mktemp -d)
trap 'rm -f "$tmp/release.p12"; rmdir "$tmp"' EXIT
printf '%s' "$ANDROID_KEYSTORE_BASE64" | base64 --decode > "$tmp/release.p12"
unset ANDROID_KEYSTORE_BASE64
tools="$ANDROID_HOME/build-tools/35.0.0"
apk="release/$(python3 scripts/release/identity.py base)-android.apk"
mkdir -p release
"$tools/apksigner" sign --ks "$tmp/release.p12" --ks-key-alias displaystudio \
  --ks-pass env:ANDROID_KEYSTORE_PASSWORD --v4-signing-enabled false \
  --out "$apk" android/build/outputs/apk/release/DisplayStudio-release-unsigned.apk
# Reject accidental key replacement, which would prevent in-place updates.
fingerprint=3baa9264fb06f251649999008c2a9b695b5c3555d47b313bc6802d847b9a874b
"$tools/apksigner" verify --print-certs "$apk" | grep -Fx "Signer #1 certificate SHA-256 digest: $fingerprint"
"$tools/aapt" dump badging "$apk" | grep -F "versionCode='$(python3 scripts/release/identity.py build)' versionName='$(python3 scripts/release/identity.py version)'"
