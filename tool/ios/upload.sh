#!/bin/bash
# Arşivi Apple'ın bulut imzasıyla imzalar ve App Store Connect'e yükler.
# Yalnız com.murattarslan.kam paketine dokunur.
set -euo pipefail
if [ -z "$APPLE_KEY_ID" ] || [ -z "$APPLE_ISSUER_ID" ] || [ -z "$APPLE_API_KEY" ]; then
  echo "::error::Apple anahtarı eksik. Adımlar: tool/ios/README.md"
  exit 1
fi
export KEY_FILE="$RUNNER_TEMP/AuthKey.p8"
trap 'rm -f "$KEY_FILE"' EXIT
(umask 077; printf '%s\n' "$APPLE_API_KEY" > "$KEY_FILE")
python3 -m venv "$RUNNER_TEMP/venv"
"$RUNNER_TEMP/venv/bin/pip" -q install 'pyjwt[crypto]==2.*'
team=$("$RUNNER_TEMP/venv/bin/python" tool/ios/team.py)
options="$RUNNER_TEMP/ExportOptions.plist"
plutil -create xml1 "$options"
plutil -insert method -string app-store-connect "$options"
plutil -insert destination -string upload "$options"
plutil -insert signingStyle -string automatic "$options"
plutil -insert teamID -string "$team" "$options"
plutil -insert manageAppVersionAndBuildNumber -bool NO "$options"
xcodebuild -exportArchive \
  -archivePath build/ios/archive/Runner.xcarchive \
  -exportOptionsPlist "$options" \
  -exportPath "$RUNNER_TEMP/export" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_FILE" \
  -authenticationKeyID "$APPLE_KEY_ID" \
  -authenticationKeyIssuerID "$APPLE_ISSUER_ID"
echo "::notice::Kam TestFlight'a yüklendi; Apple'ın işlemesi biraz sürer."
