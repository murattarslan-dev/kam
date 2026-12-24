"""İki ayaklı ve yılan gövdeli kahramanlar: iskelet ve hareketler.

İşaretler (kahramanlar.py) modelin kendi duruşundan okunur:
  omurga: [kalça, bel, göğüs, boyun, kafa, tepe] -> (x, z) ya da (x, y, z)
  kolL/kolR: [omuz, dirsek, bilek, elin ya da silahın ucu]
  bacL/bacR: [kalça, diz, bilek, parmak ucu]    (yılanlarda yok)
  zincir: ad -> (ebeveyn, [noktalar], kalınlık, (frekans, sönüm)); saç, sakal, etek, kuyruk gibi savrulan parçalar
  parmak: {"L"/"R": [[kök, boğum, uç], ...]}; bükülme parmağın modeldeki kıvrımı yönündedir
  cift_el: iki el bir sapı tutar
  sabit:  ad -> (ebeveyn, baş, uç, kalınlık); silahın sapı, kalkan gibi eli izleyen parçalar

Eller omuza göre yazılır: (ileri, dışa, yukarı) kol boyu birimiyle, ardından elin/silahın yönü (ileri, dışa, yukarı).
"""
import math

import numpy as np

import yay as yayi
import zipkin
from cekirdek import CIK, DAL, YUMUSAK, Iskelet, Matrix, Uzuv, birim, donme

R3 = lambda p: (p[0], 0.0, p[1]) if len(p) == 2 else tuple(p)  # noqa: E731


def ayna(l):
    return [(x, -y, z) for x, y, z in l]


def kivrim(a, b, c, derece):
    """Parmağı kök-boğum-uç düzleminde büken kemik açısı."""
    a, b, c = (np.array(x, float) for x in (a, b, c))
    e = Matrix(donme(birim(np.cross(b - a, c - b)), derece).tolist()).to_euler("YXZ")
    return np.degrees([-e.y, e.x, e.z])


def kur(m):
    o = [R3(p) for p in m["omurga"]]
    r = m.get("kalin", 1.0)
    E = {}
    yilan = "yilan" in m
    uz = []
    if yilan:
        y = [R3(p) for p in m["yilan"]]  # halkadan bele çıkan gövde
        E["kalca"] = (y[0], (y[0][0], y[0][1], y[0][2] + 0.12), None, 0.16)
        E["karin1"] = (y[0], y[1], "kalca", 0.2)
        E["karin2"] = (y[1], o[0], "karin1", 0.19)
        E["bel"] = (o[0], o[2], "karin2", 0.17 * r)
        h = [R3(p) for p in m["halka"]]
        for i in range(len(h) - 1):
            E[f"halka{i + 1}"] = (h[i], h[i + 1], "kalca", m.get("halka_kalin", 0.13))
    else:
        E["kalca"] = (o[0], o[1], None, 0.2 * r)
        E["bel"] = (o[1], o[2], "kalca", 0.2 * r)
    E["gogus"] = (o[2], o[3], "bel", 0.23 * r)
    E["boyun"] = (o[3], o[4], "gogus", 0.09 * r)
    E["kafa"] = (o[4], o[5], "boyun", 0.14)
    kolL = m.get("kolL") or ayna(m["kolR"])
    kolR = m.get("kolR") or ayna(m["kolL"])
    for t, k in (("L", kolL), ("R", kolR)):
        E[f"kol1_{t}"] = (k[0], k[1], "gogus", 0.085 * r)
        E[f"kol2_{t}"] = (k[1], k[2], f"kol1_{t}", 0.07 * r)
        E[f"el_{t}"] = (k[2], k[3], f"kol2_{t}", 0.06 * r)
        uz.append(Uzuv(f"tut_{t}", f"kol1_{t}", f"kol2_{t}", f"el_{t}", "gogus",
                       (-0.35, 0.75 if t == "L" else -0.75, -0.55), el=True))
    if not yilan:
        bacL = m.get("bacL") or ayna(m["bacR"])
        bacR = m.get("bacR") or ayna(m["bacL"])
        for t, k in (("L", bacL), ("R", bacR)):
            E[f"bacak1_{t}"] = (k[0], k[1], "kalca", 0.12 * r)
            E[f"bacak2_{t}"] = (k[1], k[2], f"bacak1_{t}", 0.09 * r)
            E[f"ayak_{t}"] = (k[2], k[3], f"bacak2_{t}", 0.08)
            uz.append(Uzuv(f"bas_{t}", f"bacak1_{t}", f"bacak2_{t}", f"ayak_{t}", "kalca", (1, 0, 0)))
    for t, l in m.get("parmak", {}).items():
        for i, (a, b, c) in enumerate(l):
            E[f"parmak{t}{i}1"] = (a, b, f"el_{t}", 0.035 * r)
            E[f"parmak{t}{i}2"] = (b, c, f"parmak{t}{i}1", 0.03 * r)
    sallan = {}
    for ad, (e, l, kal, f) in m.get("zincir", {}).items():
        l = [R3(p) for p in l]
        for i in range(len(l) - 1):
            E[f"{ad}{i + 1}"] = (l[i], l[i + 1], e if i == 0 else f"{ad}{i}", kal)
            sallan[f"{ad}{i + 1}"] = (f[0] * 0.8 ** i, f[1])
    for ad, (e, b, u, kal) in m.get("sabit", {}).items():
        E[ad] = (R3(b), R3(u), e, kal)
    if "serilen" in m:  # yerdeki kumaşı tutan, yürümeyen kemik
        E["yer"] = (E["kalca"][0] * np.array([1, 1, 0]), E["kalca"][0] * np.array([1, 1, 0]) + [0, 0, 0.2], None, 0)
    if "yay" in m:
        E.update(yayi.kemikler(m["yay"]))
    hizli = m.get("cevik", 1.0)
    yay = {"gogus": (9 * hizli, 0.75), "boyun": (8, 0.7), "kafa": (6.5, 0.62), "tut": (11 * hizli, 0.8),
           "bel": (10 * hizli, 0.8), "karin2": (7, 0.7), "karin1": (6, 0.7)}
    return Iskelet(E, uz, sallan, yay)


class Insan:
    """Bir kahramanın pozları. s: silah tutan elin yanı (1 sol, -1 sağ)."""

    def __init__(self, m):
        self.m, self.isk = m, kur(m)
        self.yilan = "yilan" in m
        self.s = 1 if m.get("silah", "R") == "L" else -1
        if "silah_yon" in m:  # el kemiği elin kendisidir; pozlardaki yön ise tuttuğu silahın yönü
            v = np.array(m["silah_yon"], float)
            self.isk.uzuvlar["tut_L" if self.s > 0 else "tut_R"].yon0 = v / np.linalg.norm(v)
        if "dayak" in m:  # asanın yere basan ucu
            self.isk.uzuvlar["tut_L" if self.s > 0 else "tut_R"].dayak = np.array(m["dayak"], float)
        if m.get("cift_el"):  # iki eli bir sapta: boş el silah tutan eli izler (bos_el=None iken)
            self.isk.uzuvlar["tut_R" if self.s > 0 else "tut_L"].es = "tut_L" if self.s > 0 else "tut_R"
        if "taban" in m:  # etek ve pelerin bu yüksekliğin altına inmez, yere serilir
            self.isk.taban = m["taban"]
        if "zipkin" in m:  # sonradan verilen zıpkın: duruşta dibi yere basar
            z, t = m["zipkin"], self.isk.uzuvlar["tut_R"]
            t.yon0, t.dayak, t.yer = birim(np.array(z["yon"], float)), zipkin.dip(z), 0.02
        self.bos = self.isk.bos()
        if "zipkin" in m:
            self.bos["tut_R"][3:6], self.bos["tut_R"][8:10] = birim(np.array(z["dur"][2], float)), z["dur"][:2]
        self.halka = [a for a in self.isk.sira if a.startswith("halka")]
        self.zincirler = {}
        for ad in m.get("zincir", {}):
            self.zincirler[ad] = [a for a in self.isk.sira if a.startswith(ad) and a[len(ad):].isdigit()]
        self.hz = self.isk.bas("kalca")[2]

    def el(self, yan, v):
        """v: None (duruş) | (ileri, dışa, yukarı[, yön ileri, dışa, yukarı[, burulma]]) | ('+', kayma, yön sapması)
        | ('dik', ileri, yana, yön ileri, dışa, yukarı): asanın ucu yerde bu noktada"""
        t = "L" if yan > 0 else "R"
        d = self.bos[f"tut_{t}"].copy()
        if v is None:
            return d
        if v[0] == "dik":
            y = np.array(v[3:6], float) * (1, yan, 1)
            d[3:6] = y / np.linalg.norm(y)
            d[8:10] = v[1], v[2] * yan
            return d
        if len(d) > 7:
            d[7] = 0
        if v[0] == "+":
            k = np.array(v[1], float)
            d[:3] += k * (1, yan, 1)
            if len(v) > 2:
                y = np.array(v[2], float)
                d[3:6] = d[3:6] + y * (1, yan, 1)
                d[3:6] /= np.linalg.norm(d[3:6])
            return d
        d[:3] = (v[0], v[1] * yan, v[2])
        if len(v) > 3:
            y = np.array(v[3:6], float) * (1, yan, 1)
            d[3:6] = y / np.linalg.norm(y)
        if len(v) > 6:
            d[6] = v[6] * yan
        return d

    def P(self, govde=(0, 0, 0), kalca=(0, 0, 0), bel=(0, 0, 0), gogus=(0, 0, 0), kafa=(0, 0, 0), silah=None, bos_el=None,
          ayakS=(0, 0, 0, 0, 0, 0), ayakB=(0, 0, 0, 0, 0, 0), parmakS=0, parmakB=0, boy=1.0, **ek):
        """Yan değerleri (sola kayma, yatma, dönme) silah tarafına göredir: + silah eline doğru.
        silah / bos_el: silah tutan el ve öbürü; ayakS / ayakB: aynı yanlardaki ayaklar
        (ileri, dışa, yukarı, topuk, parmak, bağ[, dışa dönme]).
        parmakS / parmakB: parmakların kapanma açısı, tek sayı ya da parmak parmak (eksi açar). boy: bütün gövdenin ölçeği."""
        s = self.s
        d = {k: v for k, v in self.bos.items()}
        aci = lambda v: np.array([v[0], v[1] * -s, v[2] * s], float)  # noqa: E731
        if self.yilan:
            x, y, z = govde
            d["govde"] = np.zeros(3)
            d["karin1"] = np.array([-x * 55 + z * 55, -y * 55 * s, 0.0]) + aci(kalca) * 0.3
            d["karin2"] = np.array([x * 25 - z * 120, y * 20 * s, 0.0]) + aci(kalca) * 0.7
            d["bel"] = aci(bel) + np.array([z * 65, 0, 0])
        else:
            d["govde"] = np.array([govde[0], govde[1] * s, govde[2]], float)
            d["kalca"] = aci(kalca)
            d["bel"] = aci(bel)
        d["gogus"] = aci(gogus)
        d["boyun"] = aci(kafa) * 0.4
        d["kafa"] = aci(kafa) * 0.6
        sn, bn = ("L", "R") if s > 0 else ("R", "L")
        d[f"tut_{sn}"] = self.el(s, silah)
        d[f"tut_{bn}"] = self.el(-s, bos_el)
        if not self.yilan:
            for t, yan, a in ((sn, s, ayakS), (bn, -s, ayakB)):
                a = tuple(a) + (0,) * (8 - len(a))
                d[f"bas_{t}"] = np.array([a[0], a[1] * yan, a[2], a[3], a[4], a[5], a[6] * yan, a[7] * yan], float)
        d["boy"] = np.array([boy], float)
        for t, v in ((sn, parmakS), (bn, parmakB)):
            for i, (a, b, c) in enumerate(self.m.get("parmak", {}).get(t, ())):
                x = v if np.isscalar(v) else v[i % len(v)]
                for j, kat in ((1, 0.7), (2, 1.0)):
                    d[f"parmak{t}{i}{j}"] = kivrim(a, b, c, x * kat)
        for k, v in ek.items():  # zincirlere doğrudan açı: her halkaya eşit dağılır
            for a in self.zincirler.get(k, [k] if k in d else []):
                d[a] = d[a] + aci(v)
        return d

    # ---------------------------------------------------------------- ortak hareketler

    def bekleme(self, t, sure=4.0):
        """Ağırlık bir ayaktan ötekine geçer; nefes, bakınan baş, elde oynayan silah."""
        b = {"agir": 1.0, "canli": 1.0, **self.m.get("bekleme", {})}
        f = 2 * math.pi * t / sure
        nef = math.sin(2 * f)
        a, c = b["agir"], b["canli"]
        bak = 14 * c * (YUMUSAK(min(max((t - 0.5) / 0.35, 0), 1)) - YUMUSAK(min(max((t - 1.7) / 0.3, 0), 1)) * 1.8
                        + YUMUSAK(min(max((t - 3.1) / 0.4, 0), 1)) * 0.8)
        suz = b.get("suzul", 0) * math.sin(f)
        p = self.P(
            govde=(0.01 * math.sin(f), 0.03 * a * math.sin(f), -0.02 * a + 0.008 * nef + suz),
            kalca=(0.6 * nef, 2.2 * a * math.sin(f), 1.5 * math.sin(f)),
            bel=(0.8 * nef, -1.5 * a * math.sin(f), 0),
            gogus=(1.6 * nef, -1.5 * a * math.sin(f), -1.5 * math.sin(f)),
            kafa=(-1.5 * nef + 2 * math.sin(f + 1), -2 * math.sin(f), bak),
            silah=("+", (0.02 * math.sin(f + 0.6), 0.015 * nef, 0.025 * nef), (0.05 * c * math.sin(f + 0.4), 0.03 * nef, 0.04 * c * math.sin(f + 1))),
            bos_el=("+", (0.02 * math.sin(f + 2), 0.02 * nef, 0.025 * math.sin(2 * f - 0.4)), (0.06 * c * math.sin(f), 0.04 * nef, 0.05 * c * nef)))
        self.dalga(p, t, sure)
        if b.get("hareket"):
            b["hareket"](self, p, t, f)
        return p

    def dalga(self, p, t, sure, kat=1.0):
        """Saç, etek, kuyruk ve yılan halkaları kendi kendine hafifçe dalgalanır (döngüde ek yeri görünmez)."""
        f = 2 * math.pi * t / sure
        for j, (ad, l) in enumerate(self.zincirler.items()):
            gen = self.m.get("dalga", {}).get(ad, 3.0) * kat
            for i, a in enumerate(l):
                p[a] = p[a] + np.array([gen * math.sin(f * 2 - i * 0.9 + j), 0, gen * 1.2 * math.sin(f - i * 0.9 + j * 1.7)])
        for i, a in enumerate(self.halka):
            p[a] = p[a] + np.array([0, 0, 2.4 * kat * math.sin(f * 2 - i * 1.1)])

    def surekli(self, anahtar, sure):
        """Tek seferlik harekete zincir dalgası ekler; başta ve sonda söner."""
        from cekirdek import ara_poz

        def k(t):
            p = dict(ara_poz(anahtar, t))
            self.dalga(p, t, 4.0, 1.0)
            return p
        return k

    def kosu(self, t, sure=0.64):
        """Koşu döngüsü; ilerlemeyi oyun yapar. Yılan gövdeliler halkasıyla akar."""
        f = -2 * math.pi * t / sure
        s2 = math.sin(2 * f)
        a = self.m.get("adim", 0.34) * self.hz

        def ayak(faz):
            u = f + faz
            kalk = max(0, math.sin(u))
            return (a * math.cos(u) - 0.03, 0, 0.42 * a * 1.6 * kalk, 42 * kalk + 14 * max(0, -math.cos(u)), 0, 0)
        k = math.sin(f)
        p = self.P(govde=(0.06, 0, -0.05 * self.hz + 0.035 * s2), kalca=(-9, 3 * k, 9 * math.cos(f)), bel=(-4, 0, -8 * math.cos(f)),
                   gogus=(-6, -3 * k, -12 * math.cos(f)), kafa=(12, 0, 4 * math.cos(f)),
                   silah=("+", (0.16 * math.cos(f) + 0.05, 0.05, 0.08), (0, 0, 0.1 * s2)),
                   bos_el=("+", (-0.2 * math.cos(f), 0.05, 0.12), (0, 0, 0.1)),
                   ayakS=ayak(math.pi), ayakB=ayak(0))
        self.dalga(p, t, sure, 1.4)
        return p

    def darbe(self):
        P = self.P
        k = 0.55 if self.yilan else 1.0
        g = self.m.get("sarsil", 1.0)
        return [
            (0, P(), YUMUSAK),
            (0.07, P(govde=(-0.09 * k * g, -0.02, -0.03), kalca=(7 * g, 0, -6), bel=(6 * g, 3, -5), gogus=(12 * g, 6, -10), kafa=(-14, 5, 8),
                     silah=("+", (0.1, 0.1, 0.08), (0.2, 0.2, 0)), bos_el=("+", (0.16, 0.16, 0.16), (0.3, 0.3, 0.2))), CIK),
            (0.2, P(govde=(-0.17 * k * g, -0.03, -0.07), kalca=(10 * g, 0, -9), bel=(9 * g, 4, -7), gogus=(13 * g, 8, -14), kafa=(20, 6, -10),
                    silah=("+", (-0.06, 0.2, 0.18), (-0.1, 0.3, 0.2)), bos_el=("+", (-0.05, 0.28, 0.22), (0, 0.5, 0.3)),
                    ayakS=(-0.1, 0, 0.06, 18)), CIK),
            (0.33, P(govde=(-0.18 * k * g, -0.01, -0.13), kalca=(2, 0, -6), bel=(-2, 2, -4), gogus=(0, 3, -8), kafa=(4, 2, 0),
                     silah=("+", (0.0, 0.12, 0.02), (0, 0.1, 0)), bos_el=("+", (0.05, 0.16, 0.05), (0.2, 0.2, 0)),
                     ayakS=(-0.22, 0, 0, 0)), DAL),
            (0.58, P(govde=(-0.09 * k * g, 0, -0.1), kalca=(-5, 0, 0), bel=(-4, 0, 3), gogus=(-7, 0, 5), kafa=(9, 0, -4),
                     silah=("+", (0.05, 0.04, 0.05), (0.1, 0, 0.1)), bos_el=("+", (0.1, 0.05, 0.06), (0.2, 0, 0)),
                     ayakS=(-0.22, 0, 0, 0)), YUMUSAK),
            (0.8, P(govde=(-0.02, 0, -0.04), kalca=(-1, 0, 0), gogus=(-2, 0, 0), ayakS=(-0.1, 0, 0.05, 14)), YUMUSAK),
            (1.0, P(), YUMUSAK),
        ]

    # ---------------------------------------------------------------- düşüşler: (anahtarlar, süre, yere değme anı)

    def olum_sirt(self):
        """Sendeler, dizleri çözülür, sırtüstü devrilir; kollar yanlara düşer, baş en son vurur."""
        P, h = self.P, self.hz
        yat = dict(govde=(-0.42 * h - 0.1, 0.02, -h + 0.02), kalca=(84, 0, 5), bel=(3, 0, 3), gogus=(0, 0, 3),
                   ayakS=(-0.04, 0.05, 0.1, 0, 20, 1), ayakB=(-0.1, 0.03, 0.24, 0, 10, 1))
        return [
            (0, P(), YUMUSAK),
            (0.09, P(govde=(-0.1, 0, -0.03), kalca=(8, 0, -6), bel=(6, 0, -4), gogus=(14, 5, -10), kafa=(-16, 4, 8),
                     silah=("+", (0.1, 0.12, 0.1), (0.2, 0.2, 0)), bos_el=("+", (0.18, 0.18, 0.18), (0.3, 0.3, 0.2))), CIK),
            (0.4, P(govde=(-0.14, 0.06, -0.09), kalca=(3, 6, -4), bel=(-4, 5, 0), gogus=(-9, 6, 4), kafa=(-14, 6, 10),
                    silah=("+", (0.05, 0.1, -0.06), (0, 0.1, -0.2)), bos_el=(0.42, -0.25, -0.42, 0.3, -0.9, 0.1),
                    ayakS=(-0.14, 0, 0, 0)), YUMUSAK),
            (0.82, P(govde=(-0.06, -0.03, -0.04), kalca=(8, -3, 0), bel=(7, 0, 0), gogus=(13, 0, 0), kafa=(22, 0, 0),
                     silah=("+", (0.05, 0.2, 0.05), (0, 0.3, -0.1)), bos_el=(0.3, 0.3, 0.45, 0.4, 0.3, 0.9),
                     ayakS=(-0.14, 0, 0, 0)), CIK),
            (0.94, P(govde=(-0.08, -0.03, -0.05), kalca=(11, -3, 0), bel=(8, 0, 0), gogus=(14, 0, 0), kafa=(26, 0, 0),
                     silah=("+", (0.03, 0.24, 0.06), (0, 0.4, -0.1)), bos_el=(0.3, 0.34, 0.55, 0.3, 0.3, 0.9),
                     ayakS=(-0.14, 0, 0, 0)), YUMUSAK),
            (1.42, P(**{**yat, "govde": (-0.42 * h - 0.05, 0.02, -h + 0.1), "kalca": (76, 0, 4), "gogus": (-10, 0, 3)}, kafa=(-28, 0, 0),
                     silah=(-0.1, 0.9, 0.25, 0.1, 0.9, 0.2), bos_el=(0.25, 0.7, 0.6, 0.6, 0.5, 0.5)), DAL),
            (1.54, P(**{**yat, "govde": (-0.42 * h - 0.09, 0.02, -h + 0.05), "kalca": (81, 0, 5)}, kafa=(10, 0, 8),
                     silah=(-0.12, 0.92, 0.18, 0.1, 0.9, 0.1), bos_el=(0.3, 0.8, 0.45, 0.6, 0.7, 0.4)), CIK),
            (1.72, P(**yat, kafa=(6, 0, 20), silah=(-0.16, 0.95, 0.12, 0.0, 1, 0.1), bos_el=(-0.12, 0.9, 0.3, 0, 0.8, 0.5)), DAL),
            (1.86, P(**yat, kafa=(4, 0, 26), silah=(-0.13, 0.94, 0.14, 0.0, 1, 0.12), bos_el=(-0.06, 0.88, 0.36, 0.1, 0.8, 0.45)), CIK),
            (2.05, P(**yat, kafa=(5, 0, 32), silah=(-0.16, 0.94, 0.1, 0.0, 1, 0.1), bos_el=(-0.15, 0.88, 0.32, 0, 0.8, 0.5)), DAL),
            (2.5, None, YUMUSAK),
        ], 2.5, 1.38

    def olum_diz(self):
        """Dizlerinin üstüne çöker, bir an silahına ya da göğsüne tutunur, sonra yüzüstü kapanır."""
        P, h = self.P, self.hz
        diz = dict(ayakS=(-0.5 * h, 0.02, 0.1, 62, 0, 0), ayakB=(-0.5 * h, 0.02, 0.1, 62, 0, 0))
        yat = dict(govde=(0.32 * h, 0, -h + 0.02), kalca=(-82, 0, -4), bel=(-2, 0, -3), gogus=(-2, 0, -4),
                   ayakS=(-0.08, 0.05, 0.1, 40, 0, 1), ayakB=(-0.1, 0.03, 0.16, 40, 0, 1))
        return [
            (0, P(), YUMUSAK),
            (0.09, P(govde=(-0.09, 0, -0.03), kalca=(6, 0, -5), bel=(6, 0, -4), gogus=(13, 4, -8), kafa=(-14, 4, 8),
                     silah=("+", (0.1, 0.12, 0.1), (0.2, 0.2, 0)), bos_el=("+", (0.18, 0.18, 0.18), (0.3, 0.3, 0.2))), CIK),
            (0.38, P(govde=(-0.04, 0.03, -0.12), kalca=(-6, 3, 0), bel=(-8, 3, 0), gogus=(-14, 4, 4), kafa=(-12, 4, 6),
                     silah=("+", (0.06, 0.05, -0.02), (0.1, 0, -0.1)), bos_el=(0.4, -0.3, -0.4, 0.2, -0.95, 0.1)), YUMUSAK),
            (0.72, P(govde=(-0.04, 0, -0.5 * h), kalca=(2, 0, 0), bel=(-6, 0, 0), gogus=(-14, 0, 4), kafa=(-18, 0, 4),
                     silah=("+", (0.1, 0.08, 0.02), (0.2, 0, -0.1)), bos_el=(0.42, -0.3, -0.38, 0.2, -0.95, 0.1), **diz), DAL),
            (0.82, P(govde=(-0.03, 0, -0.47 * h), kalca=(0, 0, 0), bel=(-9, 0, 0), gogus=(-20, 0, 4), kafa=(-22, 0, 4),
                     silah=("+", (0.1, 0.08, 0.0), (0.2, 0, -0.1)), bos_el=(0.4, -0.3, -0.42, 0.2, -0.95, 0.1), **diz), CIK),
            (1.2, P(govde=(-0.05, 0, -0.5 * h), kalca=(8, 0, 0), bel=(5, 0, 0), gogus=(9, 0, 0), kafa=(24, 0, -4),
                    silah=("+", (0.05, 0.2, 0.0), (0, 0.3, -0.2)), bos_el=(0.1, 0.35, -0.85, 0.2, 0.3, -0.9), **diz), YUMUSAK),
            (1.58, P(**{**yat, "govde": (0.3 * h, 0, -h + 0.08), "kalca": (-76, 0, -3)}, kafa=(20, 0, 0),
                     silah=(0.5, 0.6, 0.5, 0.5, 0.6, 0.5), bos_el=(0.45, 0.6, 0.55, 0.3, 0.5, 0.7)), DAL),
            (1.7, P(**{**yat, "govde": (0.32 * h, 0, -h + 0.05), "kalca": (-80, 0, -4)}, kafa=(4, 0, -20),
                    silah=(0.3, 0.75, 0.5, 0.2, 0.7, 0.6), bos_el=(0.25, 0.75, 0.55, 0.1, 0.5, 0.8)), CIK),
            (1.88, P(**yat, kafa=(8, 0, -38), silah=(0.12, 0.8, 0.5, 0.1, 0.7, 0.6), bos_el=(0.12, 0.8, 0.5, 0, 0.5, 0.85)), DAL),
            (2.4, None, YUMUSAK),
        ], 2.4, 1.52

    def olum_yan(self):
        """Yarım tur dönerek silah tarafına, yanına yığılır."""
        P, h = self.P, self.hz
        yat = dict(govde=(-0.1, 0.4 * h, -h + 0.02), kalca=(6, 84, 14), bel=(-4, -4, 6), gogus=(-6, 0, 6),
                   ayakS=(0.02, -0.33, 0.05, 0, 60, 1), ayakB=(0.24, -0.1, 0.12, 0, 60, 1))
        return [
            (0, P(), YUMUSAK),
            (0.09, P(govde=(-0.09, 0, -0.03), kalca=(7, 0, 8), bel=(6, 0, 6), gogus=(12, -5, 14), kafa=(-14, -6, -8),
                     silah=("+", (0.1, 0.12, 0.1), (0.2, 0.2, 0)), bos_el=("+", (0.18, 0.18, 0.18), (0.3, 0.3, 0.2))), CIK),
            (0.45, P(govde=(-0.1, 0.05, -0.1), kalca=(2, 8, 14), bel=(-4, 6, 8), gogus=(-6, 8, 14), kafa=(-10, 8, 10),
                     silah=("+", (0, 0.1, -0.05), (0, 0.2, -0.2)), bos_el=(0.4, 0.1, 0.1, 0.8, 0.1, 0.3)), YUMUSAK),
            (0.85, P(govde=(-0.05, -0.04, -0.05), kalca=(5, -4, 10), bel=(6, -3, 4), gogus=(10, -4, 6), kafa=(20, -6, -4),
                     silah=("+", (0, 0.2, 0.05), (0, 0.3, 0)), bos_el=(0.25, 0.4, 0.5, 0.3, 0.4, 0.8)), CIK),
            (1.15, P(govde=(-0.05, 0.14, -0.35 * h), kalca=(2, 34, 12), bel=(0, 8, 4), gogus=(0, 8, 6), kafa=(6, -14, 0),
                     silah=("+", (0.05, 0.1, -0.05), (0, 0.4, -0.3)), bos_el=(0.2, 0.5, 0.5, 0.2, 0.7, 0.6)), YUMUSAK),
            (1.45, P(**{**yat, "govde": (-0.1, 0.38 * h, -h + 0.08), "kalca": (6, 78, 14)}, kafa=(4, -26, 0),
                     silah=(0.55, 0.5, 0.3, 0.8, 0.4, 0.2), bos_el=(0.4, 0.2, 0.3, 0.8, 0, 0.2)), DAL),
            (1.56, P(**{**yat, "govde": (-0.1, 0.4 * h, -h + 0.05), "kalca": (6, 82, 14)}, kafa=(2, 6, 0),
                     silah=(0.6, 0.45, 0.25, 0.9, 0.3, 0.1), bos_el=(0.5, 0.0, 0.0, 0.9, -0.2, 0)), CIK),
            (1.74, P(**yat, kafa=(4, 14, 0), silah=(0.6, 0.4, 0.2, 0.9, 0.2, 0.1), bos_el=(0.45, -0.35, -0.2, 0.8, -0.5, -0.1)), DAL),
            (2.4, None, YUMUSAK),
        ], 2.4, 1.38

    def olum_yilan(self):
        """Gövdesi boşalır, arkaya savrulur, sonra kendi halkasının üstüne yana kıvrılıp kapanır."""
        P = self.P

        def y(k1, k2, bel, gog, kafa, **e):
            p = P(gogus=gog, kafa=kafa, **e)
            s = self.s
            for a, v in (("karin1", k1), ("karin2", k2), ("bel", bel)):
                p[a] = np.array([v[0], -v[1] * s, v[2] * s], float)
            return p
        kd = self.m.get("cokus", 1.0)
        son = dict(k1=(-6, 46 * kd, 10), k2=(-22, 44 * kd, 10), bel=(-20, 14, 6), gog=(-22, 8, 6),
                   silah=(0.3, 0.55, -0.55, 0.6, 0.6, -0.5), bos_el=(0.6, -0.3, -0.5, 0.7, -0.5, -0.5))
        return [
            (0, P(), YUMUSAK),
            (0.09, y((8, 0, 0), (8, 0, -4), (6, 0, -4), (12, 5, -8), (-14, 4, 8),
                     silah=("+", (0.1, 0.12, 0.1), (0.2, 0.2, 0)), bos_el=("+", (0.18, 0.18, 0.18), (0.3, 0.3, 0.2))), CIK),
            (0.5, y((-6, 6, 0), (-10, 6, 0), (-8, 5, 0), (-12, 5, 4), (-12, 6, 8),
                    silah=("+", (0.05, 0.1, -0.06), (0, 0.1, -0.2)), bos_el=(0.42, -0.25, -0.42, 0.3, -0.9, 0.1)), YUMUSAK),
            (0.95, y((8, -5, 0), (12, -6, 0), (8, -3, 0), (12, 0, 0), (26, 0, 0),
                     silah=("+", (0.05, 0.25, 0.05), (0, 0.3, 0)), bos_el=(0.25, 0.45, 0.6, 0.3, 0.4, 0.8)), CIK),
            (1.35, y((0, 20, 4), (-6, 22, 4), (-4, 10, 0), (0, 10, 4), (10, -14, 0),
                     silah=("+", (0.05, 0.15, -0.05), (0, 0.4, -0.3)), bos_el=(0.2, 0.55, 0.4, 0.2, 0.7, 0.5)), YUMUSAK),
            (1.68, y((-6, 48 * kd, 10), (-20, 46 * kd, 10), (-14, 14, 6), (-10, 8, 6), (4, -22, 0),
                     silah=(0.4, 0.6, 0.1, 0.7, 0.5, 0.1), bos_el=(0.5, 0.2, 0.1, 0.8, 0, 0.2)), DAL),
            (1.8, y((-6, 43 * kd, 10), (-20, 41 * kd, 10), (-16, 12, 6), (-14, 6, 6), (-6, 12, 0),
                    silah=(0.35, 0.6, -0.3, 0.7, 0.6, -0.2), bos_el=(0.6, -0.1, -0.2, 0.8, -0.3, -0.2)), CIK),
            (2.0, y(son["k1"], son["k2"], son["bel"], son["gog"], (-14, 18, 4), silah=son["silah"], bos_el=son["bos_el"]), DAL),
            (2.5, None, YUMUSAK),
        ], 2.5, 1.55
