"""Hizmet hesabının Play erişimini sınar; hiçbir değişiklik kaydedilmez.

Kullanım: PLAY_TOKEN=... python3 access.py <paket adı>
Geçici bir düzenleme açar, okur, metin ve test kanalı yazma iznini
kaydetmeden doğrular (validate) ve düzenlemeyi siler.
"""

import json
import sys
from urllib.parse import quote

from upload import PlayError, call


def main(package):
    base = f"/androidpublisher/v3/applications/{package}/edits"
    edit = call("POST", base, body={})["id"]
    path = f"{base}/{edit}"
    print("Uygulamaya erişim: var")
    failed = False
    try:
        for name in ("details", "listings", "tracks", "bundles"):
            try:
                print(f"{name}: {json.dumps(call('GET', f'{path}/{name}'))[:1500]}")
            except PlayError as e:
                failed = True
                print(f"{name}: OKUNAMADI {e}")
        # Testçi grubu olan kanallar. Adresler yazılmaz (günlük herkese açık);
        # e-posta listelerini Play API'si göstermez.
        try:
            for t in call("GET", f"{path}/tracks").get("tracks", []):
                if t["track"] == "production":
                    continue
                releases = [(r.get("versionCodes"), r["status"]) for r in t.get("releases", [])]
                try:
                    groups = len(call("GET", f"{path}/testers/{quote(t['track'])}").get("googleGroups", []))
                except PlayError as e:
                    groups = f"okunamadı ({e})"
                print(f"kanal {t['track']}: sürümler {releases}, Google grubu: {groups}")
        except PlayError as e:
            print(f"kanallar: OKUNAMADI {e}")
        listing = {"language": "tr-TR", "title": "Kam: Kut'un Doğuşu"}
        steps = {
            "metin yazma": ("PATCH", "/listings/tr-TR", listing),
            "dahili test kanalı": ("PUT", "/tracks/internal", {"track": "internal", "releases": []}),
            "doğrulama": ("POST", ":validate", None),
        }
        for name, (method, suffix, body) in steps.items():
            try:
                call(method, path + suffix, body=body)
                print(f"{name}: tamam")
            except PlayError as e:
                failed = True
                print(f"{name}: OLMADI {e}")
    finally:
        call("DELETE", path)
        print("Geçici düzenleme silindi, hiçbir şey kaydedilmedi.")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except PlayError as e:
        sys.exit(f"Play hatası: {e}")
