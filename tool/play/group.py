"""Kapalı bir test kanalına Google grubu ekler; var olan gruplar kalır.

Kullanım: PLAY_TOKEN=... python3 group.py <paket adı> <kanal> <grup adresi>
Günlük herkese açık: yalnız grup sayısı yazılır.
"""

import sys
from urllib.parse import quote

from upload import PlayError, call


def main(package, track, group):
    base = f"/androidpublisher/v3/applications/{package}/edits"
    edit = call("POST", base, body={})["id"]
    path = f"{base}/{edit}/testers/{quote(track)}"
    try:
        groups = call("GET", path).get("googleGroups", [])
        # Grubu olmayan kanal e-posta listesi kullanıyor olabilir; ona dokunma.
        if not groups:
            sys.exit(f"{track} kanalında Google grubu yok, değişiklik yapılmadı.")
        if group in groups:
            print(f"Grup zaten ekli ({len(groups)} grup).")
            return
        call("PUT", path, body={"googleGroups": groups + [group]})
        now = call("GET", path).get("googleGroups", [])
        if set(now) != {*groups, group}:
            sys.exit("Grup listesi beklendiği gibi olmadı, kaydedilmedi.")
        call("POST", f"{base}/{edit}:commit")
        edit = None
        print(f"Grup eklendi: {len(groups)} -> {len(now)} grup.")
    finally:
        if edit:
            call("DELETE", f"{base}/{edit}")


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except PlayError as e:
        sys.exit(f"Play hatası: {e}")
