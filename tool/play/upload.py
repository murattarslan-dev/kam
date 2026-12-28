"""AAB dosyasını Google Play'e yükler (yalnız standart kütüphane).

Kullanım: PLAY_TOKEN=... python3 upload.py <paket adı> <aab> <kanal> [<kanal> ...]
Kanal: internal (dahili test), alpha ya da adıyla başka bir kapalı kanal.
Birden çok kanal tek düzenlemede yayınlanır: ya hepsine gider ya hiçbirine.
PLAY_TOKEN, androidpublisher yetkili kısa ömürlü erişim jetonudur.
"""

import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

HOST = "https://androidpublisher.googleapis.com"


class PlayError(Exception):
    pass


def call(
    method, path, body=None, data=None, size=None, mime="application/octet-stream"
):
    headers = {"Authorization": "Bearer " + os.environ["PLAY_TOKEN"]}
    if data is not None:
        headers["Content-Type"] = mime
        headers["Content-Length"] = str(size)
    elif body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(
        HOST + path, data=data, headers=headers, method=method
    )
    try:
        with urllib.request.urlopen(req, timeout=900) as res:
            return json.loads(res.read() or b"{}")
    except urllib.error.HTTPError as e:
        raise PlayError(f"{method} {path}: {e.code} {e.read().decode()}") from e


def main(package, aab, *tracks):
    if not tracks:
        sys.exit("Kanal verilmedi.")
    base = f"/androidpublisher/v3/applications/{package}/edits"
    edit = call("POST", base, body={})["id"]
    with open(aab, "rb") as f:
        bundle = call(
            "POST",
            f"/upload{base}/{edit}/bundles?uploadType=media",
            data=f,
            size=os.path.getsize(aab),
        )
    code = str(bundle["versionCode"])
    print(f"Yüklendi: sürüm kodu {code}")

    def release(status):
        for track in tracks:
            call(
                "PUT",
                f"{base}/{edit}/tracks/{urllib.parse.quote(track)}",
                body={
                    "track": track,
                    "releases": [{"versionCodes": [code], "status": status}],
                },
            )
        call("POST", f"{base}/{edit}:commit")

    try:
        release("completed")
        print(f"Yayınlandı: {', '.join(tracks)}")
    except PlayError as e:
        # Play Console'da kurulumu bitmemiş uygulama yalnız taslak kabul eder.
        if "draft" not in str(e).lower():
            raise
        release("draft")
        print(f"Taslak olarak eklendi: {', '.join(tracks)}. Play Console'dan yayınlanmalı.")


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except PlayError as e:
        sys.exit(f"Play hatası: {e}")
