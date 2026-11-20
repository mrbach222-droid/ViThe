#!/usr/bin/env bash
set -euo pipefail

app_path="$1"
ipa_path="$2"
mode="$3"
test -f "$app_path/BachCamera"

if [[ "$mode" == signed ]]; then
  test -f "$app_path/embedded.mobileprovision"
  codesign --verify --deep --strict "$app_path"
elif [[ "$mode" != unsigned ]]; then
  echo "Expected signed or unsigned mode." >&2
  exit 1
elif [[ -f "$app_path/embedded.mobileprovision" ]]; then
  echo "Expected an unsigned build." >&2
  exit 1
fi

mkdir -p "$(dirname "$ipa_path")"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/Payload"
/usr/bin/ditto "$app_path" "$stage/Payload/BachCamera.app"
/usr/bin/ditto -c -k --norsrc --keepParent "$stage/Payload" "$ipa_path"
/usr/bin/unzip -tq "$ipa_path"
