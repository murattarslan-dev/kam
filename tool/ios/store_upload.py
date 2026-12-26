"""App Store sayfasının taslağına ekran görüntülerini ve metinleri koyar.

Kaynak: tool/ios/listing/<dil>/ (iphone-N.jpg, ipad-N.jpg, name.txt, full.txt).
Uygulamayı incelemeye ya da yayına GÖNDERMEZ. Yalnız Kam'ın düzenlenebilir iOS
sürümüne dokunur; aynı adlı eski görüntünün yerine yenisini koyar.
Kullanım: store_upload.py gorseller|hepsi
Ortam: APPLE_KEY_ID, APPLE_ISSUER_ID, APPLE_API_KEY.
"""
import hashlib
import json
import os
import pathlib
import sys
import time
import urllib.error
import urllib.request

import jwt

BUNDLE = "com.murattarslan.kam"
API = os.environ.get("ASC_API", "https://api.appstoreconnect.apple.com/v1/")
LISTING = pathlib.Path(__file__).parent / "listing"
SITE = "https://kam.murattarslan.com"
SETS = {"iphone": "APP_IPHONE_67", "ipad": "APP_IPAD_PRO_3GEN_129"}
EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"}
texts = {"gorseller": False, "hepsi": True}[sys.argv[1]]


def token():
    return jwt.encode(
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
        headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw)["data"] if raw else None
    except urllib.error.HTTPError as e:
        sys.exit(f"::error::Apple {method} {path}: {e.code} {e.read().decode()[:600]}")


def create(kind, attributes, parent, parent_kind, parent_id):
    return call(
        "POST",
        kind,
        {
            "type": kind,
            "attributes": attributes,
            "relationships": {parent: {"data": {"type": parent_kind, "id": parent_id}}},
        },
    )


def patch(kind, id, attributes):
    return call("PATCH", f"{kind}/{id}", {"type": kind, "id": id, "attributes": attributes})


def upload(set_id, file):
    data = file.read_bytes()
    shot = create(
        "appScreenshots",
        {"fileName": file.name, "fileSize": len(data)},
        "appScreenshotSet",
        "appScreenshotSets",
        set_id,
    )
    for op in shot["attributes"]["uploadOperations"]:
        part = data[op["offset"] : op["offset"] + op["length"]]
        headers = {h["name"]: h["value"] for h in op["requestHeaders"]}
        req = urllib.request.Request(op["url"], data=part, method=op["method"], headers=headers)
        urllib.request.urlopen(req).close()
    patch(
        "appScreenshots",
        shot["id"],
        {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()},
    )
    return shot["id"]


def wait(id, name):
    for _ in range(60):
        state = call("GET", f"appScreenshots/{id}")["attributes"]["assetDeliveryState"]
        if state["state"] == "COMPLETE":
            return
        if state["state"] == "FAILED":
            sys.exit(f"::error::{name}: Apple görüntüyü kabul etmedi: {state.get('errors')}")
        time.sleep(3)
    sys.exit(f"::error::{name}: Apple görüntüyü 3 dakikada işlemedi")


apps = [
    a
    for a in call("GET", f"apps?filter[bundleId]={BUNDLE}")
    if a["attributes"]["bundleId"] == BUNDLE
]
if not apps:
    sys.exit(f"::error::App Store Connect'te {BUNDLE} uygulaması yok.")
app = apps[0]["id"]
versions = [
    v
    for v in call("GET", f"apps/{app}/appStoreVersions?filter[platform]=IOS")
    if (v["attributes"].get("appVersionState") or v["attributes"]["appStoreState"]) in EDITABLE
]
if len(versions) != 1:
    sys.exit(f"::error::Düzenlenebilir tek iOS sürümü bekleniyordu, {len(versions)} var.")
version = versions[0]["id"]
locales = {
    x["attributes"]["locale"]: x["id"]
    for x in call("GET", f"appStoreVersions/{version}/appStoreVersionLocalizations")
}

for folder in sorted(p for p in LISTING.iterdir() if p.is_dir()):
    lang = folder.name
    if lang not in locales:
        locales[lang] = create(
            "appStoreVersionLocalizations",
            {"locale": lang},
            "appStoreVersion",
            "appStoreVersions",
            version,
        )["id"]
    loc = locales[lang]
    if texts:
        patch(
            "appStoreVersionLocalizations",
            loc,
            {
                "description": (folder / "full.txt").read_text().strip(),
                "supportUrl": SITE + "/",
                "marketingUrl": SITE + "/",
            },
        )
        print(lang, "açıklama yazıldı")
    sets = {
        s["attributes"]["screenshotDisplayType"]: s["id"]
        for s in call("GET", f"appStoreVersionLocalizations/{loc}/appScreenshotSets")
    }
    for prefix, kind in SETS.items():
        files = sorted(folder.glob(prefix + "-*.jpg"))
        if not files:
            continue
        if kind not in sets:
            sets[kind] = create(
                "appScreenshotSets",
                {"screenshotDisplayType": kind},
                "appStoreVersionLocalization",
                "appStoreVersionLocalizations",
                loc,
            )["id"]
        names = {f.name for f in files}
        for old in call("GET", f"appScreenshotSets/{sets[kind]}/appScreenshots"):
            if old["attributes"]["fileName"] in names:
                call("DELETE", f"appScreenshots/{old['id']}")
        for f, id in [(f, upload(sets[kind], f)) for f in files]:
            wait(id, f"{lang}/{f.name}")
        print(lang, kind, len(files), "görüntü yüklendi")

if texts:
    infos = [
        i
        for i in call("GET", f"apps/{app}/appInfos")
        if (i["attributes"].get("state") or i["attributes"].get("appStoreState")) in EDITABLE
    ]
    if len(infos) != 1:
        sys.exit("::error::Düzenlenebilir uygulama bilgisi bulunamadı.")
    info = infos[0]["id"]
    have = {
        x["attributes"]["locale"]: x["id"]
        for x in call("GET", f"appInfos/{info}/appInfoLocalizations")
    }
    for folder in sorted(p for p in LISTING.iterdir() if p.is_dir()):
        values = {
            "name": (folder / "name.txt").read_text().strip(),
            "privacyPolicyUrl": SITE + "/gizlilik/",
        }
        if folder.name in have:
            patch("appInfoLocalizations", have[folder.name], values)
        else:
            create(
                "appInfoLocalizations",
                {"locale": folder.name, **values},
                "appInfo",
                "appInfos",
                info,
            )
        print(folder.name, "ad ve gizlilik adresi yazıldı")
