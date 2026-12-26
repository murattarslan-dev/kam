"""TestFlight'a yüklenmiş bir paketi harici test gruplarına verir ve Apple'ın
beta incelemesine gönderir. Testçiler, onay çıkana dek önceki paketi kullanır.

Kullanım: store_beta.py PAKET_NO  (ör. 15)
Ortam: APPLE_KEY_ID, APPLE_ISSUER_ID, APPLE_API_KEY.
"""
import json
import os
import sys
import time
import urllib.error
import urllib.request

import jwt

BUNDLE = "com.murattarslan.kam"
API = os.environ.get("ASC_API", "https://api.appstoreconnect.apple.com/v1/")
NOTES = {
    "tr": "Hikayeyi, savaşları ve bildirimleri deneyip gördüğün sorunları yaz.",
    "en-US": "Try the story, the battles and the notifications, and tell us what goes wrong.",
}
number = sys.argv[1]
if not number.isdigit():
    sys.exit("::error::Paket numarası gerekli (ör. 15).")

token = jwt.encode(
    {
        "iss": os.environ["APPLE_ISSUER_ID"].strip(),
        "exp": int(time.time()) + 600,
        "aud": "appstoreconnect-v1",
    },
    os.environ["APPLE_API_KEY"].strip() + "\n",
    algorithm="ES256",
    headers={"kid": os.environ["APPLE_KEY_ID"].strip()},
)


def call(method, path, body=None):
    req = urllib.request.Request(
        API + path,
        method=method,
        data=json.dumps({"data": body}).encode() if body else None,
        headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw)["data"] if raw else None
    except urllib.error.HTTPError as e:
        sys.exit(f"::error::Apple {method} {path}: {e.code} {e.read().decode()[:600]}")


apps = [
    a
    for a in call("GET", f"apps?filter[bundleId]={BUNDLE}")
    if a["attributes"]["bundleId"] == BUNDLE
]
if not apps:
    sys.exit(f"::error::App Store Connect'te {BUNDLE} uygulaması yok.")
app = apps[0]["id"]
builds = call("GET", f"builds?filter[app]={app}&filter[version]={number}")
if len(builds) != 1 or builds[0]["attributes"]["processingState"] != "VALID":
    sys.exit(f"::error::Hazır {number} numaralı paket bulunamadı.")
build = builds[0]["id"]
groups = [
    g
    for g in call("GET", f"betaGroups?filter[app]={app}")
    if not g["attributes"]["isInternalGroup"]
]
if not groups:
    sys.exit("::error::Harici test grubu yok.")

have = {
    x["attributes"]["locale"]: x
    for x in call("GET", f"builds/{build}/betaBuildLocalizations")
}
for lang, text in NOTES.items():
    if lang not in have:
        call(
            "POST",
            "betaBuildLocalizations",
            {
                "type": "betaBuildLocalizations",
                "attributes": {"locale": lang, "whatsNew": text},
                "relationships": {"build": {"data": {"type": "builds", "id": build}}},
            },
        )
    elif not have[lang]["attributes"].get("whatsNew"):
        id = have[lang]["id"]
        call(
            "PATCH",
            f"betaBuildLocalizations/{id}",
            {"type": "betaBuildLocalizations", "id": id, "attributes": {"whatsNew": text}},
        )
for g in groups:
    call("POST", f"betaGroups/{g['id']}/relationships/builds", [{"type": "builds", "id": build}])
state = call("GET", f"builds/{build}/buildBetaDetail")["attributes"]["externalBuildState"]
if state == "READY_FOR_BETA_SUBMISSION":
    call(
        "POST",
        "betaAppReviewSubmissions",
        {
            "type": "betaAppReviewSubmissions",
            "relationships": {"build": {"data": {"type": "builds", "id": build}}},
        },
    )
    print(f"Paket {number} harici gruba verildi ve incelemeye gönderildi.")
else:
    print(f"Paket {number} harici gruba verildi; durumu {state}.")
