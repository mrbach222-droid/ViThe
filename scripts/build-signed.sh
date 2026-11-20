#!/usr/bin/env bash
set -euo pipefail

: "${BACH_P12:?Set IOS_CERTIFICATE_P12_BASE64}"
: "${BACH_PROFILE:?Set IOS_PROVISIONING_PROFILE_BASE64}"
: "${RUNNER_TEMP:?This script runs in GitHub Actions}"
p12="$RUNNER_TEMP/bach-cert.p12"
profile="$RUNNER_TEMP/bach-profile.mobileprovision"
profile_plist="$RUNNER_TEMP/bach-profile.plist"
keychain="$RUNNER_TEMP/bach-signing.keychain-db"
keychain_password="$(openssl rand -hex 24)"

cleanup() {
  security delete-keychain "$keychain" >/dev/null 2>&1 || true
  rm -f "$p12" "$profile" "$profile_plist"
}
trap cleanup EXIT

printf '%s' "$BACH_P12" | base64 --decode > "$p12"
printf '%s' "$BACH_PROFILE" | base64 --decode > "$profile"
security cms -D -i "$profile" > "$profile_plist"
profile_id="$(/usr/libexec/PlistBuddy -c 'Print UUID' "$profile_plist")"
profile_name="$(/usr/libexec/PlistBuddy -c 'Print Name' "$profile_plist")"
if ! /usr/libexec/PlistBuddy -c 'Print ProvisionedDevices:0' "$profile_plist" >/dev/null 2>&1 \
    && [[ "$(/usr/libexec/PlistBuddy -c 'Print ProvisionsAllDevices' "$profile_plist" 2>/dev/null || true)" != true ]]; then
  echo "Use a device installation provisioning profile." >&2
  exit 1
fi
team="$(/usr/libexec/PlistBuddy -c 'Print TeamIdentifier:0' "$profile_plist")"
if [[ "$(/usr/libexec/PlistBuddy -c 'Print Entitlements:get-task-allow' "$profile_plist")" == true ]]; then
  identity="Apple Development"
else
  identity="Apple Distribution"
fi
profile_root="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profile_root"
cp "$profile" "$profile_root/$profile_id.mobileprovision"
security create-keychain -p "$keychain_password" "$keychain"
security set-keychain-settings -lut 1800 "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
security import "$p12" -P "${BACH_P12_PASSWORD:-}" -A -t cert -f pkcs12 -k "$keychain"
security set-key-partition-list -S apple-tool:,apple: -s -k "$keychain_password" "$keychain"
security list-keychains -d user -s "$keychain"
security find-identity -v -p codesigning "$keychain"

xcodebuild -project BachCamera.xcodeproj -scheme BachCamera \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath "$RUNNER_TEMP/bach-signed" \
  CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM="$team" \
  CODE_SIGN_IDENTITY="$identity" PROVISIONING_PROFILE="$profile_id" \
  PROVISIONING_PROFILE_SPECIFIER="$profile_name" PRODUCT_BUNDLE_IDENTIFIER="${BACH_BUNDLE_ID:-vn.bach.camera}" build
scripts/package-ipa.sh "$RUNNER_TEMP/bach-signed/Build/Products/Release-iphoneos/BachCamera.app" \
  "$PWD/dist/BachCamera-v0.1.0-signed.ipa" signed
