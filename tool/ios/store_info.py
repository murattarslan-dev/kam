"""App Store sayfasının görsel dışındaki eksiklerini taslağa doldurur: alt başlık,
anahtar kelimeler, kategori, yaş derecelendirmesi, içerik hakları, telif, ücretsiz
fiyat, inceleme bilgisi ve sürüme bağlanan paket.

Uygulamayı incelemeye ya da yayına GÖNDERMEZ. Sürüm onaylansa bile kendiliğinden
yayınlanmaz (MANUAL). Gizlilik beyanı burada yok, API'si bulunmuyor. Fiyat ve
ülkeler yalnız boşken yazılır; App Store Connect'te değiştirilen ezilmez.
Kullanım: store_info.py PAKET_NO  (ör. 17)
Ortam: APPLE_KEY_ID, APPLE_ISSUER_ID, APPLE_API_KEY.
"""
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
EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"}

# Oyunun gerçekte gösterdiğine göre. Sonuç 13+; gizlilik sayfası da 13 yaş diyor.
AGE = {
    # Bütün oyun yaratık savaşı, hikaye yeraltı dünyası ve kötü ruhlarla dolu.
    "violenceCartoonOrFantasy": "FREQUENT",
    "horrorOrFearThemes": "FREQUENT",
    # Hikayede ok, kılıç, bıçak, zıpkın.
    "gunsOrOtherWeapons": "FREQUENT",
    # Baba yaralanıp ölür, obalar yakılır; kanlı ayrıntı yok.
    "violenceRealistic": "INFREQUENT",
    "matureOrSuggestiveThemes": "INFREQUENT",
    # Birinci sezonda kımız içilir.
    "alcoholTobaccoOrDrugUseOrReferences": "INFREQUENT",
    # Sıralama, haftalık dünyalar ve turnuvalar.
    "contests": "FREQUENT",
    "violenceRealisticProlongedGraphicOrSadistic": "NONE",
    "gamblingSimulated": "NONE",
    "medicalOrTreatmentInformation": "NONE",
    "profanityOrCrudeHumor": "NONE",
    "sexualContentOrNudity": "NONE",
    "sexualContentGraphicAndNudity": "NONE",
    "gambling": False,
    # Değerli sandık kristalle alınır ve içeriği rastgeledir.
    "lootBox": True,
    # Genel, boy ve özel sohbet.
    "messagingAndChat": True,
    "userGeneratedContent": True,
    # Sohbet var ama beğenilen, paylaşılan bir gönderi akışı yok.
    "socialMedia": False,
    "socialMediaAgeRestricted": False,
    # iPhone sürümünde reklam yok (ad_backend_native.dart).
    "advertising": False,
    "parentalControls": False,
    "ageAssurance": False,
    "healthOrWellnessTopics": False,
    "unrestrictedWebAccess": False,
    "sharedLocation": False,
    "datingAndRelationships": False,
}
# Çin ve Vietnam oyunlar için yerel lisans istiyor, bizde yok.
CLOSED = {"CHN", "VNM"}
REVIEW_NOTES = """\
No sign-in is needed: the game creates an anonymous account on first launch. \
Linking Google or Apple is optional (Profile > Account).
Account deletion: Profile > Account.
Chat: messages are filtered, and players can report and block each other.
This iOS version has no ads. The only in-app purchases are four consumable \
crystal packs: Market tab > Crystals, after the first prologue chapter. Contents \
and odds of chests bought with crystals are shown on the chest before purchase.
An internet connection is required. The prologue starts right away; chat, clans \
and rankings open once the prologue is finished."""

number = sys.argv[1]
if not number.isdigit():
    sys.exit("::error::Paket numarası gerekli (ör. 17).")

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
failed = []


def call(method, path, body=None, optional=False):
    """Apple reddederse durur; [optional] ise yazıp None döner, kalanlar sürer."""
    req = urllib.request.Request(
        (API + path).replace("v1/../", ""),
        method=method,
        data=json.dumps(body).encode() if body else None,
        headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw)["data"] if raw else {}
    except urllib.error.HTTPError as e:
        errors = json.loads(e.read() or b"{}").get("errors", [])
        why = "; ".join(x.get("detail") or x.get("title", "") for x in errors)
        text = f"Apple {method} {path.split('?')[0]}: {e.code} {why[:500]}"
        if not optional:
            sys.exit("::error::" + text)
        print("  !", text)
        return None


def change(what, kind, id, attributes=None, links=None):
    data = {"type": kind, "id": id}
    if attributes:
        data["attributes"] = attributes
    if links:
        data["relationships"] = {
            name: {"data": {"type": t, "id": i}} for name, (t, i) in links.items()
        }
    if call("PATCH", f"{kind}/{id}", {"data": data}, optional=True) is None:
        failed.append(what)
    else:
        print("yazıldı:", what)


def editable(items, *keys):
    found = [
        x for x in items if next((x["attributes"][k] for k in keys if x["attributes"].get(k)), "") in EDITABLE
    ]
    if len(found) != 1:
        sys.exit(f"::error::Düzenlenebilir tek kayıt bekleniyordu, {len(found)} var.")
    return found[0]["id"]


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
build_version = call("GET", f"builds/{build}/preReleaseVersion")["attributes"]["version"]
version = editable(
    call("GET", f"apps/{app}/appStoreVersions?filter[platform]=IOS"),
    "appVersionState",
    "appStoreState",
)
info = editable(call("GET", f"apps/{app}/appInfos"), "state", "appStoreState")


def text(lang, name, limit):
    value = (LISTING / lang / name).read_text().strip()
    if len(value) > limit:
        sys.exit(f"::error::{lang}/{name} {len(value)} karakter, sınır {limit}.")
    return value


info_locales = call("GET", f"appInfos/{info}/appInfoLocalizations")
for x in info_locales:
    lang = x["attributes"]["locale"]
    change(
        f"{lang} alt başlık",
        "appInfoLocalizations",
        x["id"],
        {"subtitle": text(lang, "subtitle.txt", 30)},
    )
for x in call("GET", f"appStoreVersions/{version}/appStoreVersionLocalizations"):
    lang = x["attributes"]["locale"]
    change(
        f"{lang} anahtar kelimeler",
        "appStoreVersionLocalizations",
        x["id"],
        {"keywords": text(lang, "keywords.txt", 100)},
    )

change(
    "kategori",
    "appInfos",
    info,
    links={
        "primaryCategory": ("appCategories", "GAMES"),
        "primarySubcategoryOne": ("appCategories", "GAMES_ROLE_PLAYING"),
        "primarySubcategoryTwo": ("appCategories", "GAMES_STRATEGY"),
    },
)
age = call("GET", f"appInfos/{info}/ageRatingDeclaration")["id"]
change("yaş derecelendirmesi", "ageRatingDeclarations", age, AGE)
# Yazı tipleri, simgeler ve sesler lisanslı üçüncü taraf içeriği (Emeği geçenler).
change("içerik hakları", "apps", app, {"contentRightsDeclaration": "USES_THIRD_PARTY_CONTENT"})
change(
    "sürüm adı, telif, elle yayın",
    "appStoreVersions",
    version,
    {
        "versionString": build_version,
        "copyright": "2026 Murat Arslan",
        "releaseType": "MANUAL",
    },
)
change(f"paket {number}", "appStoreVersions", version, links={"build": ("builds", build)})

# İletişim bilgisi TestFlight incelemesindekinin aynısı; günlüğe yazılmaz.
beta = call("GET", f"apps/{app}/betaAppReviewDetail")["attributes"]
review = {
    k: beta[k]
    for k in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")
    if beta.get(k)
} | {"demoAccountRequired": False, "notes": REVIEW_NOTES}
have = call("GET", f"appStoreVersions/{version}/appStoreReviewDetail", optional=True)
if have:
    change("inceleme bilgisi", "appStoreReviewDetails", have["id"], review)
else:
    body = {
        "type": "appStoreReviewDetails",
        "attributes": review,
        "relationships": {
            "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version}}
        },
    }
    if call("POST", "appStoreReviewDetails", {"data": body}, optional=True) is None:
        failed.append("inceleme bilgisi")
    else:
        print("yazıldı: inceleme bilgisi")

schedule = call("GET", f"apps/{app}/appPriceSchedule", optional=True)
if schedule and call("GET", f"appPriceSchedules/{schedule['id']}/manualPrices", optional=True):
    print("fiyat zaten var, dokunulmadı")
else:
    points = call("GET", f"apps/{app}/appPricePoints?filter[territory]=USA&limit=200")
    free = next(p["id"] for p in points if float(p["attributes"]["customerPrice"]) == 0)
    body = {
        "data": {
            "type": "appPriceSchedules",
            "relationships": {
                "app": {"data": {"type": "apps", "id": app}},
                "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
                "manualPrices": {"data": [{"type": "appPrices", "id": "${ucretsiz}"}]},
            },
        },
        "included": [
            {
                "type": "appPrices",
                "id": "${ucretsiz}",
                "attributes": {"startDate": None, "endDate": None},
                "relationships": {
                    "appPricePoint": {"data": {"type": "appPricePoints", "id": free}}
                },
            }
        ],
    }
    if call("POST", "appPriceSchedules", body, optional=True) is None:
        failed.append("fiyat")
    else:
        print("yazıldı: fiyat (ücretsiz)")

if call("GET", f"apps/{app}/appAvailabilityV2", optional=True):
    print("ülkeler zaten var, dokunulmadı")
else:
    places = [t["id"] for t in call("GET", "territories?limit=200")]
    body = {
        "data": {
            "type": "appAvailabilities",
            "attributes": {"availableInNewTerritories": True},
            "relationships": {
                "app": {"data": {"type": "apps", "id": app}},
                "territoryAvailabilities": {
                    "data": [{"type": "territoryAvailabilities", "id": f"${{{t}}}"} for t in places]
                },
            },
        },
        "included": [
            {
                "type": "territoryAvailabilities",
                "id": f"${{{t}}}",
                "attributes": {"available": t not in CLOSED},
                "relationships": {"territory": {"data": {"type": "territories", "id": t}}},
            }
            for t in places
        ],
    }
    if call("POST", "../v2/appAvailabilities", body, optional=True) is None:
        failed.append("ülkeler")
    else:
        print(f"yazıldı: ülkeler ({len(places)}, kapalı {sorted(CLOSED)})")

if failed:
    sys.exit("::error::Yazılamayanlar: " + ", ".join(failed))
