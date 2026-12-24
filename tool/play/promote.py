"""Play'e yüklenmiş bir paketi yeniden derlemeden başka bir kanala koyar.

Kullanım: PLAY_TOKEN=... python3 promote.py <paket adı> <sürüm kodu> <kanal>
"""

import sys

from upload import PlayError, call


def main(package, code, track):
    base = f"/androidpublisher/v3/applications/{package}/edits"
    edit = call("POST", base, body={})["id"]
    call(
        "PUT",
        f"{base}/{edit}/tracks/{track}",
        body={
            "track": track,
            "releases": [{"versionCodes": [code], "status": "completed"}],
        },
    )
    call("POST", f"{base}/{edit}:commit")
    print(f"Yayınlandı: {track} sürüm kodu {code}")


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except PlayError as e:
        sys.exit(f"Play hatası: {e}")
