"""Dört kristal paketini App Store Connect'te açar ya da eksiklerini tamamlar.

Her paket için: tüketilebilir ürün, tr ve en adı, Türkiye fiyatı (öbür ülkeleri
Apple bundan hesaplar), ülkeler ve inceleme görüntüsü. Var olan fiyat, ülke ve
görüntüye dokunmaz; App Store Connect'te değiştirilen ezilmez. Ürünleri
incelemeye GÖNDERMEZ. Ürün kimlikleri packages/kam_core crystals.dart ile aynı.
Kullanım: store_iap.py [durum]  (durum: yalnız okur)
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
API = os.environ.get("ASC_API", "https://api.appstoreconnect.apple.com/")
SHOT = pathlib.Path(__file__).parent / "iap-review.jpg"
NOTE = (
    "Consumable crystals, the premium in-game currency. Market tab > Crystals; "
    "opens after the first prologue chapter. Contents and odds of chests bought "
    "with crystals are shown on the chest before purchase."
)
# Murat'ın onayladığı fiyatlar (22 Ara), Play'dekinin aynısı.
PACKS = {
    "kristal_1": (100, 0, 49.99, "Bir avuç kristal", "Handful of crystals"),
    "kristal_2": (550, 50, 229.99, "Kristal kesesi", "Pouch of crystals"),
    "kristal_3": (1200, 200, 449.99, "Kristal heybesi", "Saddlebag of crystals"),
    "kristal_4": (2600, 600, 899.99, "Kristal hazinesi", "Hoard of crystals"),
}
read_only = sys.argv[1:] == ["durum"]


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


def call(method, path, body=None, missing=False):
    """[missing]: kayıt yoksa (404) durmaz, None döner."""
    req = urllib.request.Request(
        API + path,
        method=method,
        data=json.dumps(body).encode() if body else None,
        headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw)["data"] if raw else None
    except urllib.error.HTTPError as e:
        if missing and e.code == 404:
            return None
        sys.exit(f"::error::Apple {method} {path}: {e.code} {e.read().decode()[:600]}")


def ref(kind, id):
    return {"data": {"type": kind, "id": id}}


def create(path, kind, attributes, links, included=None):
    data = {"type": kind, "relationships": links}
    if attributes:
        data["attributes"] = attributes
    return call("POST", path, {"data": data} | ({"included": included} if included else {}))


def upload(iap):
    data = SHOT.read_bytes()
    kind = "inAppPurchaseAppStoreReviewScreenshots"
    shot = create(
        f"v1/{kind}",
        kind,
        {"fileName": SHOT.name, "fileSize": len(data)},
        {"inAppPurchaseV2": ref("inAppPurchases", iap)},
    )
    for op in shot["attributes"]["uploadOperations"]:
        part = data[op["offset"] : op["offset"] + op["length"]]
        headers = {h["name"]: h["value"] for h in op["requestHeaders"]}
        req = urllib.request.Request(op["url"], data=part, method=op["method"], headers=headers)
        urllib.request.urlopen(req).close()
    attributes = {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}
    call(
        "PATCH",
        f"v1/{kind}/{shot['id']}",
        {"data": {"type": kind, "id": shot["id"], "attributes": attributes}},
    )


apps = [
    a
    for a in call("GET", f"v1/apps?filter[bundleId]={BUNDLE}")
    if a["attributes"]["bundleId"] == BUNDLE
]
if not apps:
    sys.exit(f"::error::App Store Connect'te {BUNDLE} uygulaması yok.")
app = apps[0]["id"]


def products():
    found = call("GET", f"v1/apps/{app}/inAppPurchasesV2?limit=200")
    return {x["attributes"]["productId"]: x for x in found}


def fill(pid, pack, have):
    crystals, bonus, price, tr, en = pack
    if pid in have:
        iap = have[pid]["id"]
    else:
        iap = create(
            "v2/inAppPurchases",
            "inAppPurchases",
            {
                "name": f"Kristal {crystals}",
                "productId": pid,
                "inAppPurchaseType": "CONSUMABLE",
                "reviewNote": NOTE,
            },
            {"app": ref("apps", app)},
        )["id"]
        print(pid, "açıldı")
    owner = {"inAppPurchaseV2": ref("inAppPurchases", iap)}

    done = {
        x["attributes"]["locale"]
        for x in call("GET", f"v2/inAppPurchases/{iap}/inAppPurchaseLocalizations")
    }
    texts = {
        "tr": (tr, f"{crystals} kristal" + (f", {bonus} bonus içinde" if bonus else "")),
        "en-US": (en, f"{crystals} crystals" + (f", includes {bonus} bonus" if bonus else "")),
    }
    for lang, (name, description) in texts.items():
        if lang not in done:
            create(
                "v1/inAppPurchaseLocalizations",
                "inAppPurchaseLocalizations",
                {"locale": lang, "name": name, "description": description},
                owner,
            )
            print(pid, lang, "adı yazıldı")

    schedule = call("GET", f"v2/inAppPurchases/{iap}/iapPriceSchedule", missing=True)
    if not schedule or not call(
        "GET", f"v1/inAppPurchasePriceSchedules/{schedule['id']}/manualPrices", missing=True
    ):
        points = call("GET", f"v2/inAppPurchases/{iap}/pricePoints?filter[territory]=TUR&limit=8000")
        point = min(points, key=lambda p: abs(float(p["attributes"]["customerPrice"]) - price))
        got = float(point["attributes"]["customerPrice"])
        # Basamak uzaksa Murat'a sorulmalı; sessizce başka fiyat yazma.
        if abs(got - price) > price * 0.05:
            sys.exit(f"::error::{pid}: {price} ₺ yok, en yakını {got} ₺.")
        create(
            "v1/inAppPurchasePriceSchedules",
            "inAppPurchasePriceSchedules",
            None,
            {
                "inAppPurchase": ref("inAppPurchases", iap),
                "baseTerritory": ref("territories", "TUR"),
                "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${fiyat}"}]},
            },
            [
                {
                    "type": "inAppPurchasePrices",
                    "id": "${fiyat}",
                    "attributes": {"startDate": None},
                    "relationships": {
                        "inAppPurchaseV2": ref("inAppPurchases", iap),
                        "inAppPurchasePricePoint": ref("inAppPurchasePricePoints", point["id"]),
                    },
                }
            ],
        )
        print(pid, "fiyat", got, "₺")

    if not call("GET", f"v2/inAppPurchases/{iap}/inAppPurchaseAvailability", missing=True):
        # Oyunun kapalı olduğu ülkede (Çin, Vietnam) ürün de görünmez.
        places = call("GET", "v1/territories?limit=200")
        create(
            "v1/inAppPurchaseAvailabilities",
            "inAppPurchaseAvailabilities",
            {"availableInNewTerritories": True},
            {
                "inAppPurchase": ref("inAppPurchases", iap),
                "availableTerritories": {
                    "data": [{"type": "territories", "id": t["id"]} for t in places]
                },
            },
        )
        print(pid, "ülkeler", len(places))

    if not call("GET", f"v2/inAppPurchases/{iap}/appStoreReviewScreenshot", missing=True):
        upload(iap)
        print(pid, "inceleme görüntüsü yüklendi")


if not read_only:
    have = products()
    for pid, pack in PACKS.items():
        fill(pid, pack, have)
    # Apple görüntüyü işleyince durum "gönderilebilir" olur.
    for _ in range(20):
        states = {p: x["attributes"]["state"] for p, x in products().items() if p in PACKS}
        if "MISSING_METADATA" not in states.values():
            break
        time.sleep(6)

print("\nKRİSTAL PAKETLERİ")
now = products()
for pid in PACKS:
    if pid not in now:
        print(f"  {pid}: yok")
        continue
    iap = now[pid]["id"]
    schedule = call("GET", f"v2/inAppPurchases/{iap}/iapPriceSchedule", missing=True)
    print(f"  {pid}: {now[pid]['attributes']['state']}, fiyat {'var' if schedule else 'YOK'}")
