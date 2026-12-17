"""Freesound CC0 araması (HTML arama sayfasından). Kullanım: fs_search.py "sorgu" [maks_sure]"""
import html, json, re, subprocess, sys, urllib.parse

def search(q, maxdur=10.0, sort="Downloads+desc", page=1):
    url = ("https://freesound.org/search/?q=" + urllib.parse.quote_plus(q)
           + "&f=license%3A%22Creative+Commons+0%22&s=" + sort + f"&page={page}")
    t = subprocess.run(["curl", "-sS", "-m", "30", url], capture_output=True, check=True).stdout.decode("utf-8", "replace")
    out = []
    for blk in t.split('class="bw-player"')[1:]:
        g = lambda k: (re.search(k + r'="([^"]*)"', blk) or [None, ""])[1]
        dur = float(g("data-duration") or 0)
        if dur > maxdur:
            continue
        dl = re.search(r'title="(\d+) downloads"', blk)
        desc = re.search(r'overflow-hidden v-spacing-1" >\s*(.*?)\s*</div>', blk, re.S)
        lic = re.search(r'title="License: ([^"]+)"', blk)
        out.append(dict(id=g("data-sound-id"), user=g("data-username"), title=html.unescape(g("data-title")),
                        dur=round(dur, 2), dl=int(dl[1]) if dl else 0,
                        lic=lic[1] if lic else "?",
                        desc=html.unescape(desc[1])[:90] if desc else "",
                        mp3=g("data-mp3").replace("-lq.mp3", "-hq.mp3")))
    return out

if __name__ == "__main__":
    q = sys.argv[1]; md = float(sys.argv[2]) if len(sys.argv) > 2 else 10
    for r in search(q, md)[:12]:
        print(f'{r["id"]:>7} {r["dl"]:>6}dl {r["dur"]:>5}s {r["lic"][:6]} {r["title"][:40]:40} | {r["desc"][:60]}')
