"""App Store Connect'e bağlanır, Kam kaydını denetler ve takım kimliğini yazar.

Ortam: APPLE_KEY_ID, APPLE_ISSUER_ID, KEY_FILE (.p8 yolu). Kam kimliğinde
bildirim yetkisi (Push Notifications) kapalıysa açar; başka bir şey yazmaz.
"""
import json
import os
import sys
import time
import urllib.error
import urllib.request

import jwt

BUNDLE = "com.murattarslan.kam"

token = jwt.encode(
    {
        "iss": os.environ["APPLE_ISSUER_ID"].strip(),
        "exp": int(time.time()) + 600,
        "aud": "appstoreconnect-v1",
    },
    open(os.environ["KEY_FILE"]).read(),
    algorithm="ES256",
    headers={"kid": os.environ["APPLE_KEY_ID"].strip()},
)


def call(path, body=None):
    req = urllib.request.Request(
        "https://api.appstoreconnect.apple.com/v1/" + path,
        data=json.dumps(body).encode() if body else None,
        headers={
            "Authorization": "Bearer " + token,
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req) as r:
            return json.load(r)["data"]
    except urllib.error.HTTPError as e:
        sys.exit(f"::error::Apple {path}: {e.code} {e.read().decode()[:600]}")


# Süzgeç önek eşleştirir; tam kimliği kendimiz seçeriz.
ids = [
    b
    for b in call(f"bundleIds?filter[identifier]={BUNDLE}&limit=200")
    if b["attributes"]["identifier"] == BUNDLE
]
if not ids:
    sys.exit(f"::error::Apple hesabında {BUNDLE} kimliği yok.")
if not any(
    a["attributes"]["bundleId"] == BUNDLE
    for a in call(f"apps?filter[bundleId]={BUNDLE}")
):
    sys.exit(f"::error::App Store Connect'te {BUNDLE} uygulaması yok.")

app_id = ids[0]["id"]
if not any(
    c["attributes"]["capabilityType"] == "PUSH_NOTIFICATIONS"
    for c in call(f"bundleIds/{app_id}/bundleIdCapabilities")
):
    call(
        "bundleIdCapabilities",
        {
            "data": {
                "type": "bundleIdCapabilities",
                "attributes": {"capabilityType": "PUSH_NOTIFICATIONS"},
                "relationships": {
                    "bundleId": {"data": {"type": "bundleIds", "id": app_id}}
                },
            }
        },
    )
    print("Kam kimliğinde bildirim yetkisi açıldı.", file=sys.stderr)

print(ids[0]["attributes"]["seedId"])
