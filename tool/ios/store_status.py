"""App Store Connect'te Kam'ın TestFlight incelemesini ve mağaza sayfasını okur.

Hiçbir şey yazmaz. Depo ve günlükler herkese açık: iletişim bilgisi ve testçi
adları basılmaz, yalnız dolu mu diye bakılır.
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


def get(path):
    """Yanıtı verir; Apple reddederse nedenini yazıp boş yanıt döner."""
    req = urllib.request.Request(
        "https://api.appstoreconnect.apple.com/v1/" + path,
        headers={"Authorization": "Bearer " + token},
    )
    try:
        with urllib.request.urlopen(req) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        errors = json.loads(e.read() or b"{}").get("errors", [])
        why = "; ".join(x.get("detail", x.get("title", "")) for x in errors)
        print(f"  ! {path.split('?')[0]}: {e.code} {why[:300]}")
        return {"data": [], "included": []}


def filled(attributes, keys):
    return ", ".join(f"{k}={'dolu' if attributes.get(k) else 'BOŞ'}" for k in keys)


apps = [
    a
    for a in get(f"apps?filter[bundleId]={BUNDLE}")["data"]
    if a["attributes"]["bundleId"] == BUNDLE
]
if not apps:
    sys.exit(f"::error::App Store Connect'te {BUNDLE} uygulaması yok.")
app = apps[0]["id"]
print("UYGULAMA", apps[0]["attributes"]["name"], apps[0]["attributes"]["primaryLocale"])

print("\nPAKETLER")
builds = get(
    f"builds?filter[app]={app}&sort=-uploadedDate&limit=20"
    "&include=betaAppReviewSubmission,buildBetaDetail"
)
extra = {(x["type"], x["id"]): x["attributes"] for x in builds.get("included", [])}
for b in builds["data"]:
    a = b["attributes"]

    def linked(name):
        ref = (b["relationships"].get(name) or {}).get("data")
        return extra.get((ref["type"], ref["id"]), {}) if ref else {}

    review, beta = linked("betaAppReviewSubmission"), linked("buildBetaDetail")
    print(
        f"  {a['version']}: {a['processingState']}, yükleme {a['uploadedDate']},"
        f" şifreleme beyanı {a.get('usesNonExemptEncryption')},"
        f" dahili {beta.get('internalBuildState')},"
        f" harici {beta.get('externalBuildState')},"
        f" inceleme {review.get('betaReviewState')} {review.get('submittedDate')}"
    )

print("\nTEST GRUPLARI")
for g in get(f"betaGroups?filter[app]={app}&limit=50")["data"]:
    a = g["attributes"]
    n = len(get(f"betaGroups/{g['id']}/betaTesters?limit=200")["data"])
    own = [
        x["attributes"]["version"]
        for x in get(f"betaGroups/{g['id']}/builds?limit=50")["data"]
    ]
    print(
        f"  {'dahili' if a['isInternalGroup'] else 'harici'}: {n} testçi,"
        f" paketler {own}, herkese açık bağlantı {a.get('publicLinkEnabled')}"
    )

print("\nTEST İNCELEME BİLGİSİ")
review = get(f"apps/{app}/betaAppReviewDetail")["data"]
if review:
    a = review["attributes"]
    print(
        " ",
        filled(
            a,
            ["contactFirstName", "contactLastName", "contactPhone", "contactEmail", "notes"],
        ),
        f"giriş gerekli={a.get('demoAccountRequired')}",
    )
for x in get(f"apps/{app}/betaAppLocalizations")["data"]:
    a = x["attributes"]
    print(" ", a["locale"], filled(a, ["description", "feedbackEmail", "privacyPolicyUrl", "marketingUrl"]))

print("\nMAĞAZA SAYFASI")
for info in get(f"apps/{app}/appInfos")["data"]:
    a = info["attributes"]
    print("  bilgi", a.get("state") or a.get("appStoreState"), "yaş", a.get("appStoreAgeRating"))
    for x in get(f"appInfos/{info['id']}/appInfoLocalizations")["data"]:
        a = x["attributes"]
        print("   ", a["locale"], a.get("name"), "|", a.get("subtitle"), "|", a.get("privacyPolicyUrl"))
for v in get(f"apps/{app}/appStoreVersions?limit=5")["data"]:
    a = v["attributes"]
    print("  sürüm", a["platform"], a["versionString"], a.get("appVersionState") or a["appStoreState"])
    for x in get(f"appStoreVersions/{v['id']}/appStoreVersionLocalizations")["data"]:
        a = x["attributes"]
        print("   ", a["locale"], filled(a, ["description", "keywords", "supportUrl", "promotionalText"]))
        sets = get(f"appStoreVersionLocalizations/{x['id']}/appScreenshotSets")["data"]
        for s in sets:
            n = len(get(f"appScreenshotSets/{s['id']}/appScreenshots")["data"])
            print("     ", s["attributes"]["screenshotDisplayType"], n)
        if not sets:
            print("      ekran görüntüsü yok")
