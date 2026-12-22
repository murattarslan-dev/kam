"""Mağaza metinlerini ve görsellerini (tool/play/listing) Google Play'e yazar.

Kullanım: PLAY_TOKEN=... python3 listing.py <paket adı>
Her dil klasöründe title.txt (30), short.txt (80) ve full.txt (4000) durur.
images/ varsa görseller de değişir: icon, featureGraphic, phoneScreenshots-1...
Görseli olmayan dilde Play varsayılan dilinkileri gösterir.
"""

import sys
from pathlib import Path

from upload import PlayError, call

LIMITS = {"title": 30, "short": 80, "full": 4000}
FIELDS = {"title": "title", "short": "shortDescription", "full": "fullDescription"}


def read(folder):
    texts = {}
    for name, limit in LIMITS.items():
        text = (folder / f"{name}.txt").read_text(encoding="utf-8").strip()
        if not 0 < len(text) <= limit:
            sys.exit(f"{folder.name}/{name}.txt: {len(text)} karakter (sınır {limit})")
        texts[FIELDS[name]] = text
    return texts


def images(folder):
    """Görsel türü -> sırayla dosyalar."""
    found = {}
    for f in sorted((folder / "images").glob("*.*")):
        found.setdefault(f.stem.split("-")[0], []).append(f)
    return found


def main(package):
    root = Path(__file__).parent / "listing"
    listings = {d.name: read(d) for d in sorted(root.iterdir())}
    base = f"/androidpublisher/v3/applications/{package}/edits"
    edit = call("POST", base, body={})["id"]
    for language, texts in listings.items():
        call(
            "PUT",
            f"{base}/{edit}/listings/{language}",
            body={"language": language, **texts},
        )
        for kind, files in images(root / language).items():
            path = f"{base}/{edit}/listings/{language}/{kind}"
            call("DELETE", path)
            for f in files:
                data = f.read_bytes()
                call(
                    "POST",
                    f"/upload{path}?uploadType=media",
                    data=data,
                    size=len(data),
                    mime="image/png" if f.suffix == ".png" else "image/jpeg",
                )
    call("POST", f"{base}/{edit}:commit")
    print("Güncellendi: " + ", ".join(listings))


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except PlayError as e:
        sys.exit(f"Play hatası: {e}")
