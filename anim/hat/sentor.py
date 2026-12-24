"""At gövdeli, insan belli kahramanlar: dört ayaklının iskeletine göğsünden yükselen bel, omuz, iki kol, boyun ve baş eklenir.

İşaretler dortayak.py ve insan.py'deki gibidir; ayrıca:
  ust: [bel, göğüs altı, boyun kökü, kafa kökü, tepe]: insan gövdesinin omurgası
  don: dict(bel, ust, boyun, kafa): görselde yana dönük duran insan gövdesini atın yönüne çeviren dönüşler (derece)
  silah_yon, dayak: sağ eldeki mızrağın yönü ve yere basan ucu;  kalkan_yon: sol eldeki kalkanın baktığı yön
  dur_silah, dur_kalkan: bekleyişteki eller
Bel ve omuz açılarıyla ellerin yeri, gövde düz dururmuş gibi (ileri +x) yazılır; görseldeki dönüklük burada düşülür.
"""
import math

import numpy as np

import dortayak
from cekirdek import Iskelet, Uzuv, aci3, birim
from dortayak import Dortayak, acilar
from insan import R3, Insan


def kur(m):
    at = {a: z for a, z in m.get("zincir", {}).items() if z[0] in ("kalca", "gogus")}
    t = dortayak.kur({**m, "baslar": {}, "zincir": at, "sabit": {}})
    E, uz, sallan, yay = dict(t.eklem), list(t.uzuvlar.values()), dict(t.sallan), dict(t.yay)
    r, o = m.get("ust_kalin", 1.0), [R3(p) for p in m["ust"]]
    E["bel"] = (o[0], o[1], "gogus", 0.19 * r)
    E["ust"] = (o[1], o[2], "bel", 0.21 * r)
    E["boyun"] = (o[2], o[3], "ust", 0.08 * r)
    E["kafa"] = (o[3], o[4], "boyun", 0.14 * r)
    for y, k in (("L", m["kolL"]), ("R", m["kolR"])):
        E[f"kol1_{y}"] = (k[0], k[1], "ust", 0.085 * r)
        E[f"kol2_{y}"] = (k[1], k[2], f"kol1_{y}", 0.065 * r)
        E[f"el_{y}"] = (k[2], k[3], f"kol2_{y}", 0.06 * r)
        uz.append(Uzuv(f"tut_{y}", f"kol1_{y}", f"kol2_{y}", f"el_{y}", "ust", (-0.45, 0.6 if y == "L" else -0.6, -0.65), el=True))
    for ad, (e, l, kal, f) in m.get("zincir", {}).items():
        if ad in at:
            continue
        l = [R3(p) for p in l]
        for i in range(len(l) - 1):
            E[f"{ad}{i + 1}"] = (l[i], l[i + 1], e if i == 0 else f"{ad}{i}", kal)
            sallan[f"{ad}{i + 1}"] = (f[0] * 0.85 ** i, f[1])
    for ad, (e, b, u, kal) in m.get("sabit", {}).items():
        E[ad] = (R3(b), R3(u), e, kal)
    yay.update(bel=(8, 0.8), ust=(7.5, 0.75), boyun=(8, 0.7), kafa=(6.5, 0.65), tut=(11, 0.8))
    return Iskelet(E, uz, sallan, yay)


class Sentor(Dortayak):
    kur = staticmethod(kur)

    def __init__(self, m):
        m.setdefault("baslar", {})
        super().__init__(m)
        self.don = {"bel": 0, "ust": 0, "boyun": 0, "kafa": 0, **m.get("don", {})}
        uz = self.isk.uzuvlar
        uz["tut_R"].yon0 = birim(np.array(m["silah_yon"], float))
        uz["tut_R"].dayak = np.array(m["dayak"], float)
        uz["tut_L"].yon0 = birim(np.array(m["kalkan_yon"], float))
        self.ters = aci3((0, 0, -self.don["bel"] - self.don["ust"]))  # düz gövdeden modelin dönük gövdesine
        for t in "LR":
            uz[f"tut_{t}"].ip = self.ters @ uz[f"tut_{t}"].ip
        self.bos = self.isk.bos()

    def el(self, yan, v):
        d = Insan.el(self, yan, v)
        if v is None or v[0] == "dik":
            return d
        if v[0] == "+":
            b = self.bos["tut_L" if yan > 0 else "tut_R"]
            d[:3] = b[:3] + self.ters @ (d[:3] - b[:3])
            if len(v) > 2:
                d[3:6] = birim(b[3:6] + self.ters @ (np.array(v[2], float) * (1, yan, 1)))
            return d
        d[:3] = self.ters @ d[:3]
        if len(v) > 3:
            d[3:6] = self.ters @ d[3:6]
        return d

    def P(self, bel=(0, 0, 0), ust=(0, 0, 0), boyun=(0, 0, 0), kafa=(0, 0, 0), silah=None, bos_el=None, dik=0.65, **at):
        """At kısmı dortayak.P'deki gibidir. dik: at şahlanırken ya da eğilirken insan gövdesinin ne kadar dik kaldığı."""
        d = super().P(**at)
        kar = -dik * (np.array(at.get("egim", (0, 0, 0)), float) + at.get("gogus", (0, 0, 0))) * (1, 1, 0)
        y = 0.0
        for a, v in (("bel", np.array(bel, float) + kar), ("ust", ust), ("boyun", boyun), ("kafa", kafa)):
            d[a] = acilar(aci3((0, 0, -y)) @ aci3(v) @ aci3((0, 0, y + self.don[a])))
            y += self.don[a]
        d["tut_R"] = self.el(-1, silah if silah is not None else self.m["dur_silah"])
        d["tut_L"] = self.el(1, bos_el if bos_el is not None else self.m.get("dur_kalkan"))
        return d

    def tasi(self, p, **ust):
        """Atın pozunu koruyup insan gövdesini yeniden kurar."""
        q = self.P(**ust)
        return {**p, **{a: q[a] for a in ("bel", "ust", "boyun", "kafa", "tut_L", "tut_R")}}

    def bekleme(self, t, sure=6.0):
        b = {"canli": 1.0, "savur": 13.0, **self.m.get("bekleme", {})}
        f = 2 * math.pi * t / sure
        nef, c = math.sin(2 * f), b["canli"]
        p = self.P(govde=(0.008 * math.sin(f), 0.014 * c * math.sin(f), -0.008 + 0.005 * nef), egim=(0.35 * nef, 0.8 * c * math.sin(f), 0),
                   ust=(1.5 * nef, -0.8 * c * math.sin(f), 0), kafa=(-1.2 * nef, 1.5 * c * math.sin(f + 0.5), 2 * c * math.sin(f)),
                   kuyruk=(3 * nef, 0, b["savur"] * math.sin(2 * f)))
        self.dalga(p, t, sure)
        if "hareket" in b:
            b["hareket"](self, p, t, f)
        return p
