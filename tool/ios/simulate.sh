#!/bin/bash
# Derlenmiş uygulamayı benzeticide açar; ekran görüntülerini ve uygulamanın
# kaydını iş kaydına yazar (görüntüler base64 JPEG, "KAM_SHOT ad" satırıyla).
# Kullanım: simulate.sh ETİKET SANİYE...
set -euo pipefail
label=$1; shift
app=build/ios/iphonesimulator/Runner.app
id=com.murattarslan.kam
udid=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
d=json.load(sys.stdin)["devices"]
print(next(x["udid"] for k in sorted(d,reverse=True) for x in d[k] if x["name"]=="iPhone 17"))')
xcrun simctl bootstatus "$udid" -b >/dev/null
xcrun simctl terminate "$udid" $id 2>/dev/null || true
xcrun simctl install "$udid" "$app"
xcrun simctl launch --console-pty "$udid" $id > app.log 2>&1 &
last=0
for t in "$@"; do
  sleep $((t - last)); last=$t
  xcrun simctl io "$udid" screenshot --type=png shot.png >/dev/null 2>&1
  sips -Z 1100 -s format jpeg -s formatOptions 60 shot.png --out shot.jpg >/dev/null
  echo "KAM_SHOT $label-$t"
  base64 -i shot.jpg -b 200
  echo "KAM_SHOT_END"
done
alive=0
xcrun simctl spawn "$udid" launchctl list | grep -q "$id" && alive=1
echo "--- uygulama kaydı"
tail -c 20000 app.log
xcrun simctl spawn "$udid" log show --last 3m --style compact \
  --predicate 'process == "Runner" AND (eventMessage CONTAINS "KAM_" OR eventMessage CONTAINS "3D" OR eventMessage CONTAINS "xception" OR eventMessage CONTAINS "mpeller")' | tail -80
if [ $alive = 0 ]; then echo "::error::Uygulama benzeticide kapandı ($label)"; exit 1; fi
