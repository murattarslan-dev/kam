"""Kuşun beklerken kapalı duran kanadının açılarını bulur (kahramanın durus sözlüğüne yazılır).

  python3 kapat.py SADE_KLASORU merkut_1 [kanat|kanatb]

Kanat gövdenin yanına yaslanır, ucu kuyruğa uzanır; gövdenin içine girmez. Önce uret.py çalışmış olmalı.
İşaretlerde kapan=dict(ic, dis: gövdenin yarı eni ve kanadın en dış sınırı, uc: kanat ucunun yeri, ilk ve ilkR: aramanın
başladığı yedi açı, pay: açıların değişebileceği aralık, taban: tüylerin inebileceği en alçak yer) ayarlanabilir.
"""
import os
import sys

import bpy
import numpy as np
from scipy.optimize import minimize

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cekirdek as c  # noqa: E402
import kahramanlar as kh  # noqa: E402
from dortayak import Dortayak, acilar  # noqa: E402
from kus import Kus  # noqa: E402


def coz(sade, ad, cift="kanat"):
    k = Kus(kh.M[ad])
    a = dict(ic=0.27, dis=0.45, uc=(-0.5, 0.24, 0.6), ilk=(-35, -60, -66, 75, 8, 0, 10), pay=25, taban=0.2, on=0.35, tavan=0.08)
    a.update(k.m.get("kapan", {}).get(cift, k.m.get("kapan", {}) if cift == "kanat" else {}))
    bpy.ops.wm.open_mainfile(filepath=os.path.abspath(f"{sade}/{ad}_bagli.blend"))
    P = c.noktalar(bpy.data.objects["sade"])
    z = np.load(f"{sade}/{ad}.npz")
    adlar, W = [str(x) for x in z["adlar"]], z["W"]
    en = np.array(adlar)[W.argmax(1)]
    for t, yan in (("L", 1), ("R", -1)):
        kem = [f"{cift}{i}_{t}" for i in (1, 2, 3)]
        V = [P[en == q][:: max(1, (en == q).sum() // 350)] for q in kem]
        omuz = k.isk.bas(kem[0])
        uc = np.array(a["uc"], float) * (1, yan, 1)

        def dene(x):
            d = k.P(kanat=(0, 0, 0))
            k._kanat(d, cift, t, x[:3], x[3:6], x[6])
            D, H = k.isk.coz(d)
            return D, H

        def bedel(x):
            D, H = dene(x)
            s = 0
            for q, v, w in zip(kem, V, (0.6, 1, 1)):
                p = H[q] + (v - k.isk.bas(q)) @ D[q].T + (0, 0, k.yer)
                y = p[:, 1] * yan
                govde = np.clip((p[:, 0] + 0.05) / 0.1, 0, 1)  # gövdenin arkasında kanatlar birbirine yaklaşabilir
                tavan = omuz[2] + a["tavan"] - 0.4 * np.clip(omuz[0] - p[:, 0], 0, 9)  # sırt çizgisi: kanat onun üstüne çıkmaz
                s += w * (30 * np.mean(np.clip(y - a["dis"], 0, 9) ** 2) + 30 * np.mean((np.clip(a["ic"] - y, 0, 9) * (0.35 + 0.65 * govde)) ** 2)
                          + 12 * np.mean(np.clip(p[:, 0] - a["on"], 0, 9) ** 2) + 12 * np.mean(np.clip(a["taban"] - p[:, 2], 0, 9) ** 2)
                          + 20 * np.mean(np.clip(p[:, 2] - tavan, 0, 9) ** 2))
            son = H[kem[2]] + D[kem[2]] @ (k.isk.uc(kem[2]) - k.isk.bas(kem[2])) + (0, 0, k.yer)
            return s + 2.0 * np.sum((son - uc) ** 2) + 2e-6 * np.sum((np.array(x[3:]) / 1.0) ** 2) + 3e-6 * np.sum((x[:3] - np.array((-40, -60, -70))) ** 2)
        ilk = np.array(a["ilk"] if t == "L" else a.get("ilkR", a["ilk"]), float)
        iyi = minimize(bedel, ilk, method="Powell", bounds=[(q - a["pay"], q + a["pay"]) for q in ilk], options=dict(maxiter=80, xtol=0.5, ftol=1e-4))
        x = iyi.x.round().astype(int).tolist()
        print(ad, cift, t, f"bedel {iyi.fun:.3f}", dict(kanat=tuple(x[:3]), geri=tuple(x[3:6]), burk=x[6]))


def coz_at(sade, ad):
    """Kanatlı atın kanadı: yukarı duran kanat arkaya devrilip böğrüne yatar. Sonuç durus["kapali"]: her kemiğin üç açısı."""
    k = Dortayak(kh.M[ad])
    a = {**dict(ic=0.2, dis=0.36, tavan=0.16, taban=0.5, on=0.4, pay=30, yon=((-0.75, 0.3, 0.1), (-0.95, 0.05, -0.12), (-0.95, -0.02, -0.25))), **k.m.get("kapan", {})}
    bpy.ops.wm.open_mainfile(filepath=os.path.abspath(f"{sade}/{ad}_bagli.blend"))
    P = c.noktalar(bpy.data.objects["sade"])
    z = np.load(f"{sade}/{ad}.npz")
    en = np.array([str(x) for x in z["adlar"]])[z["W"].argmax(1)]
    sonuc = {}
    for t, yan in (("L", 1), ("R", -1)):
        kem = [f"kanat{i}_{t}" for i in (1, 2, 3)]
        V = [P[en == q][:: max(1, (en == q).sum() // 350)] for q in kem]
        k.durus.pop("kapali", None)
        D, H = k.isk.coz(k.P())
        Dg = ust = D["gogus"]
        ort = (H["gogus"] + D["gogus"] @ (k.isk.uc("gogus") - k.isk.bas("gogus")) + H["kalca"]) / 2
        sirt = max(H[q][2] for q in ("kalca", "gogus"))
        ilk = []
        for q, y in zip(kem, a["yon"]):
            R = c.yay_donme(Dg @ (k.isk.uc(q) - k.isk.bas(q)), np.array(y) * (1, yan, 1)) @ Dg
            ilk += list(acilar(ust.T @ R))
            ust = R

        def dene(x):
            k.durus["kapali"] = {q: np.reshape(x, (3, 3)) for q in "LR"}
            return k.isk.coz(k.P())

        def bedel(x):
            D, H = dene(x)
            s = 0
            for q, v, w in zip(kem, V, (0.7, 1, 1)):
                p = H[q] + (v - k.isk.bas(q)) @ D[q].T
                y = (p[:, 1] - ort[1]) * yan
                s += w * (30 * np.mean(np.clip(y - a["dis"], 0, 9) ** 2) + 30 * np.mean(np.clip(a["ic"] - y, 0, 9) ** 2) + 12 * np.mean(np.clip(p[:, 0] - a["on"], 0, 9) ** 2)
                          + 12 * np.mean(np.clip(a["taban"] - p[:, 2], 0, 9) ** 2) + 20 * np.mean(np.clip(p[:, 2] - sirt - a["tavan"], 0, 9) ** 2))
            return s + 4e-5 * np.sum((x - ilk) ** 2)
        ilk = np.array(ilk)
        r = minimize(bedel, ilk, method="Powell", bounds=[(q - a["pay"], q + a["pay"]) for q in ilk], options=dict(maxiter=80, xtol=0.5, ftol=1e-4))
        print(ad, t, f"bedel {bedel(ilk):.2f} -> {r.fun:.2f}", file=sys.stderr)
        sonuc[t] = [tuple(int(round(q)) for q in l) for l in np.reshape(r.x, (3, 3))]
    print(ad, "kapali =", sonuc)


if __name__ == "__main__":
    (coz_at if kh.M[sys.argv[2]].get("tur") == "dortayak" else coz)(*sys.argv[1:])
