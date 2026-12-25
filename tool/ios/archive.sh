#!/bin/bash
# İmzasız arşiv üretir (build/ios/archive/Runner.xcarchive). Arşiv yetki
# listesini taşısın diye geçici (ad hoc) imzalanır; gerçek imzayı yükleme
# adımında Xcode atar. Ek argümanlar flutter'a gider.
set -euo pipefail
flutter build ipa --release --no-codesign -t lib/app/main.dart "$@"
app=build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app
for f in "$app"/Frameworks/*; do codesign -f -s - "$f"; done
# Yetki dosyasında XML yorumu olmamalı: codesign yorumu ayrıştıramıyor.
# aps-environment "production": App Store ve TestFlight paketleri için.
codesign -f -s - --entitlements ios/Runner/Runner.entitlements "$app"
yetki=$(codesign -d --entitlements - --xml "$app" 2>/dev/null)
grep -q com.apple.developer.applesignin <<<"$yetki"
grep -q aps-environment <<<"$yetki"
du -sh "$app"
plutil -p "$app/Info.plist" | grep -E 'CFBundle(Short)?Version|MinimumOS|DTSDKName|GADApp'
