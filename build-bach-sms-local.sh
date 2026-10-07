#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/BachSMS"
curl --fail --location --retry 3 \
  https://cdn.sheetjs.com/xlsx-0.20.3/package/dist/xlsx.full.min.js \
  --output Web/xlsx.full.min.js
test -s Web/xlsx.full.min.js
xcodegen generate
xcodebuild \
  -project BachSMS.xcodeproj \
  -scheme BachSMS \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build
APP="build/DerivedData/Build/Products/Release-iphoneos/BachSMS.app"
test -d "$APP"
mkdir -p Payload
cp -R "$APP" Payload/BachSMS.app
/usr/bin/zip -qry BachSMS_unsigned.ipa Payload
echo "$PWD/BachSMS_unsigned.ipa"
