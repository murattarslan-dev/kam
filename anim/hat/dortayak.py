"""Dört ayaklı kahramanlar: iskelet ve hareketler. Kanatlı, çok başlı ve insan gövdeli (kol takılı) olabilir.

İşaretler (kahramanlar.py), modelin kendi duruşundan:
  omurga: [kalça, bel, göğüs önü]
  baslar: ad -> dict(boyun=[noktalar], kafa=(kök, burun), cene=(kök, uç)); tek başlıda ad ""
  on / arka: "L" ve "R" -> [kök, dirsek ya da diz, bilek ya da topuk, parmak kökü, uç]
  kanat: "L" ve "R" -> [kök, dirsek, bilek, uç]
  zincir, sabit: insan.py'deki gibi (kuyruk adı "kuyruk")
  durus: gövde ve ayaklara her pozda eklenen düzeltme (şaha kalkmış modeli dört ayağa indirmek gibi)
"""
import math

import numpy as np

import kapak
from cekirdek import CIK, DAL, YUMUSAK, Iskelet, Uzuv, aci3
from insan import R3

AYAK = ("oL", "oR", "aL", "aR")


def ayna(l):
    return [(x, -y, z) for x, y, z in map(R3, l)]


def iki(d):
    """Tek yanı verilen çift uzvun öbür yanı aynalanır."""
    return {"L": d.get("L") or ayna(d["R"]), "R": d.get("R") or ayna(d["L"])}


def acilar(R):
    """Dönüşün (eğ, yatır, çevir) açıları: aci3'ün tersi."""
    return np.degrees([math.atan2(R[2, 0], R[2, 2]), math.asin(np.clip(R[2, 1], -1, 1)), math.atan2(-R[0, 1], R[1, 1])])


def duzelt(v, y):
    """Önce y derece sola döndürülmüş kemiğe v açısını uygulayan tek açı: eğme hep gövdenin yönünde kalır."""
    if not y:
        return v
    return acilar(aci3(v) @ aci3((0, 0, y)))


def kur(m):
    o = [R3(p) for p in m["omurga"]]
    r = m.get("kalin", 1.0)
    E, uz, sallan = {}, [], {}
    E["kalca"] = (o[0], o[1], None, 0.22 * r)
    E["gogus"] = (o[1], o[2], "kalca", 0.24 * r)
    for ad, b in m["baslar"].items():
        l = [R3(p) for p in b["boyun"]]
        e = b.get("ebeveyn", "gogus")
        for i in range(len(l) - 1):
            E[f"boyun{ad}{i + 1}"] = (l[i], l[i + 1], e, b.get("kalin", 0.14 * r))
            e = f"boyun{ad}{i + 1}"
        E[f"kafa{ad}"] = (*map(R3, b["kafa"]), e, b.get("kafa_kalin", 0.13 * r))
        if "cene" in b:
            E[f"cene{ad}"] = (*map(R3, b["cene"]), f"kafa{ad}", 0.05 * r)
    for on, d, g, ip in (("on", m["on"], "gogus", (-1, 0, 0)), ("ar", m["arka"], "kalca", (1, 0, 0))):
        for t, l in iki(d).items():
            l = [R3(p) for p in l]
            k = m.get("bacak_kalin", 1.0) * r
            E[f"{on}1_{t}"] = (l[0], l[1], g, 0.12 * k)
            E[f"{on}2_{t}"] = (l[1], l[2], f"{on}1_{t}", 0.075 * k)
            E[f"{on}3_{t}"] = (l[2], l[3], f"{on}2_{t}", 0.06 * k)
            E[f"{on}4_{t}"] = (l[3], l[4], f"{on}3_{t}", 0.07 * k)
            uz.append(Uzuv(f"{on[0]}{t}", f"{on}1_{t}", f"{on}2_{t}", f"{on}4_{t}", g, ip, tarak=f"{on}3_{t}"))
    if "kanat" in m:
        for t, l in iki(m["kanat"]).items():
            l = [R3(p) for p in l]
            kk = m.get("kanat_kalin", 0.1)
            E[f"kanat1_{t}"] = (l[0], l[1], "gogus", kk)
            E[f"kanat2_{t}"] = (l[1], l[2], f"kanat1_{t}", kk)
            E[f"kanat3_{t}"] = (l[2], l[3], f"kanat2_{t}", kk * 1.2)
            sallan[f"kanat3_{t}"] = (3.4, 0.6)
    for ad, (e, l, kal, f) in m.get("zincir", {}).items():
        l = [R3(p) for p in l]
        for i in range(len(l) - 1):
            E[f"{ad}{i + 1}"] = (l[i], l[i + 1], e if i == 0 else f"{ad}{i}", kal * (1 - 0.08 * i))
            sallan[f"{ad}{i + 1}"] = (f[0] * 0.9 ** i, f[1])
    for ad, (e, b, u, kal) in m.get("sabit", {}).items():
        E[ad] = (R3(b), R3(u), e, kal)
    if "goz" in m:
        E.update(kapak.kemikler(m["goz"]))
    c = m.get("cevik", 1.0)
    yay = {"gogus": (9 * c, 0.8), "kanat1": (7, 0.75), "kanat2": (5, 0.7)}
    for ad, b in m["baslar"].items():
        for i in range(len(b["boyun"]) - 1):
            yay[f"boyun{ad}{i + 1}"] = (8 * c - i, 0.75)
        yay[f"kafa{ad}"] = (7 * c, 0.65)
    return Iskelet(E, uz, sallan, yay)


class Dortayak:
    kur = staticmethod(kur)

    def __init__(self, m):
        self.m, self.isk = m, self.kur(m)
        self.bos = self.isk.bos()
        self.kok = self.isk.bas("kalca")
        self.orta = (self.kok + self.isk.uc("gogus")) / 2
        self.boy = self.kok[2]
        self.zincirler = {ad: [a for a in self.isk.sira if a.startswith(ad) and a[len(ad):].isdigit()] for ad in m.get("zincir", {})}
        self.boyunlar = {ad: [a for a in self.isk.sira if a.startswith(f"boyun{ad}") and a[5 + len(ad):].isdigit()
                              and len(a) == 6 + len(ad)] for ad in m["baslar"]}
        self.s = m.get("devril", 1)
        self.durus = dict(m.get("durus", {}))
        self.duz = 0.0
        if m.get("duz_bak"):  # görselde yana dönük duran baş, gövdenin baktığı yöne çevrilir
            v = self.isk.uc("kafa") - self.isk.bas("kafa")
            self.duz = -math.degrees(math.atan2(v[1], v[0]))
        if m.get("dusus") == "karin":
            self.isk.taban = 0.05
        if "taban" in m:
            self.isk.taban = m["taban"]

    def P(self, govde=(0, 0, 0), egim=(0, 0, 0), gogus=(0, 0, 0), boyun=(0, 0, 0), kafa=(0, 0, 0), cene=0, kuyruk=(0, 0, 0),
          kanat=None, kanatL=None, kanatR=None, kapa=None, baslar=None, ayak=None, **ek):
        """govde: kayma; egim: gövdenin ortasından (eğ, yatır, çevir). boyun açısı omurlara eşit dağılır.
        kanat: (kaldır, geri topla, burk[, dirsek, bilek]) ; kapa: 1 gövdeye kapalı (durus["kapali"]), 0 açık, ikili verilirse (sol, sağ) ; baslar: ad -> (boyun, kafa, çene) farkı.
        ayak: oL/oR/aL/aR -> (ileri, sola, yukarı, topuk, parmak, bağ, dışa dönme, yatma); "o" ve "a" ikisini birden verir."""
        d = dict(self.bos)
        du = self.durus
        A = np.array(egim, float) + du.get("egim", (0, 0, 0))
        R = aci3(A)
        d["kalca"] = A
        d["govde"] = np.array(govde, float) + du.get("govde", (0, 0, 0)) + (R - np.eye(3)) @ (self.kok - self.orta)
        d["gogus"] = np.array(gogus, float) + du.get("gogus", (0, 0, 0))
        for ad, l in self.boyunlar.items():
            fb, fk, fc = (baslar or {}).get(ad, ((0, 0, 0), (0, 0, 0), 0))
            b = np.array(boyun, float) + fb + du.get("boyun", (0, 0, 0))
            for a in l:
                d[a] = duzelt(b / len(l), 0.5 * self.duz / len(l))
            d[f"kafa{ad}"] = duzelt(np.array(kafa, float) + fk + du.get("kafa", (0, 0, 0)), 0.5 * self.duz)
            if f"cene{ad}" in d:
                d[f"cene{ad}"] = np.array([-(cene + fc) + du.get("cene", 0), 0, 0], float)
        ayak = ayak or {}
        for a in AYAK:
            v = ayak.get(a, ayak.get(a[0], ()))
            v = np.array(tuple(v) + (0,) * (8 - len(v)), float)
            if a not in ayak and a[1] == "R":
                v[[1, 6, 7]] *= -1
            v0 = du.get(a, ())
            v[:len(v0)] += np.array(v0, float) * (1 - v[5])
            d[a] = v
        if "kanat1_L" in d:
            for t, yan, v in (("L", 1, kanatL or kanat), ("R", -1, kanatR or kanat)):
                v = tuple(v or (0, 0, 0))
                v = v + (0,) * (5 - len(v))
                kal, topla, burk, dirsek, bilek = np.array(v) + np.array(du.get("kanat", (0, 0, 0, 0, 0)))
                d[f"kanat1_{t}"] = np.array([burk, kal * yan, topla * yan], float)
                d[f"kanat2_{t}"] = np.array([0, kal * 0.25 * yan, dirsek * yan], float)
                d[f"kanat3_{t}"] = np.array([0, kal * 0.3 * yan, bilek * yan], float)
                if "kapali" in du:
                    q = kapa if kapa is not None else 1.0
                    q = q if np.isscalar(q) else q["LR".index(t)]
                    for i, v in enumerate(du["kapali"][t]):
                        ad = f"kanat{i + 1}_{t}"
                        d[ad] = d[ad] * (1 if kapa is None else 1 - q) + np.array(v, float) * q
        for ad, v in {"kuyruk": kuyruk, **ek}.items():
            l = self.zincirler.get(ad, [ad] if ad in d else [])
            for a in l:
                d[a] = d[a] + np.array(v, float) / max(len(l), 1)
        return d

    # ---------------------------------------------------------------- döngüler

    def dalga(self, p, t, sure, kat=1.0):
        f = 2 * math.pi * t / sure
        for j, (ad, l) in enumerate(self.zincirler.items()):
            gen = self.m.get("dalga", {}).get(ad, 4.0) * kat
            for i, a in enumerate(l):
                p[a] = p[a] + np.array([0.6 * gen * math.sin(2 * f - i * 0.7 + j), 0, gen * math.sin(f - i * 0.8 + j * 1.7)])

    def bekleme(self, t, sure=4.0):
        b = {"agir": 1.0, "canli": 1.0, "kanat": 5.0, **self.m.get("bekleme", {})}
        f = 2 * math.pi * t / sure
        nef = math.sin(2 * f)
        a, c = b["agir"], b["canli"]
        g = lambda x, s: YUMUSAK(min(max((t / sure * 4 - x) / s, 0), 1))  # noqa: E731
        bak = 16 * c * (g(0.5, 0.35) - 1.9 * g(1.7, 0.35) + 0.9 * g(3.2, 0.4))
        kokla = b.get("kokla", 0) * (g(2.2, 0.3) - g(3.0, 0.35))
        fark = {}
        for i, ad in enumerate(self.boyunlar):
            if len(self.boyunlar) > 1:
                w = i * 2.1
                fark[ad] = ((5 * c * math.sin(f + w), 0, 6 * c * math.sin(2 * f + w * 1.3)), (4 * math.sin(2 * f + w), 0, 8 * c * math.sin(f + w * 2)),
                            5 + 5 * math.sin(2 * f + w))
        if len(self.boyunlar) > 1:
            bak *= 0.3
        p = self.P(govde=(0.012 * math.sin(f), 0.02 * a * math.sin(f), -0.012 * a + 0.007 * nef), egim=(0.5 * nef, 1.3 * a * math.sin(f), 0),
                   gogus=(0.8 * nef, -0.6 * a * math.sin(f), 0), boyun=(1.6 * nef - kokla, 0, bak * 0.6),
                   kafa=(-1.2 * nef + 2 * math.sin(f + 1) - kokla * 0.4, 3 * math.sin(f + 0.5), bak * 0.5), cene=b.get("cene", 2) * (1 + nef) / 2,
                   kuyruk=(3 * math.sin(f), 0, 12 * c * math.sin(f)), kanat=(b["kanat"] * nef, -2 * nef, 0, 0, 0), baslar=fark)
        self.dalga(p, t, sure)
        if "hareket" in b:
            b["hareket"](self, p, t, f)
        return p

    def kosu(self, t, sure=0.5):
        """dortnal: arka çift iter, ön çift karşılar, omurga açılıp kapanır. yuru: ağır, çapraz adım."""
        f = -2 * math.pi * t / sure
        tur = self.m.get("yuruyus", "dortnal")
        g = self.m.get("adim", 0.42 if tur == "dortnal" else 0.22) * self.boy
        faz = dict(aL=0, aR=0.7, oL=math.pi, oR=math.pi + 0.7) if tur == "dortnal" else dict(aL=0, oL=-math.pi / 2, aR=math.pi, oR=math.pi / 2)
        kal = self.m.get("kaldir", 0.55 if tur == "dortnal" else 0.4)

        def ayak(faz, on):
            u = f + faz
            k = max(0, math.sin(u))
            return (g * math.cos(u), 0, kal * g * k, (70 if on else 45) * k + 16 * max(0, -math.cos(u)), 25 * k, 0)
        ay = {a: ayak(faz[a], a[0] == "o") for a in AYAK}
        if tur == "dortnal":
            c, s = math.cos(f + 0.35), math.sin(f + 0.35)
            p = self.P(govde=(0.02, 0, -0.05 * self.boy + 0.05 * self.boy * s), egim=(5 * s + 5 * c, 0, 0), gogus=(-11 * c, 0, 0),
                       boyun=(-10 + 6 * c, 0, 0), kafa=(8 - 5 * s, 0, 0), cene=8, kuyruk=(22 + 10 * s, 0, 0), kanat=(18 * s, 25, 0, -10, -10), ayak=ay)
        else:
            c, s = math.cos(f), math.sin(f)
            p = self.P(govde=(0.02, 0.02 * s, -0.04 * self.boy + 0.018 * math.sin(2 * f)), egim=(1.5 * math.sin(2 * f), 2.5 * s, 3 * c), gogus=(0, -2 * s, -6 * c),
                       boyun=(-6 + 3 * math.sin(2 * f), 0, 5 * c), kafa=(5, 0, 0), cene=6, kuyruk=(5, 0, 14 * s), kanat=(10 * s, 10, 0, 0, 0), ayak=ay)
        if "kosu_poz" in self.m:
            self.m["kosu_poz"](self, p)
        self.dalga(p, t, sure, 1.2)
        return p

    def surekli(self, anahtar, sure):
        from cekirdek import ara_poz

        def k(t):
            p = dict(ara_poz(anahtar, t))
            self.dalga(p, t, 4.0, 1.0)
            return p
        return k

    # ---------------------------------------------------------------- tek seferlikler

    def darbe(self):
        P, h, g = self.P, self.boy, self.m.get("sarsil", 1.0)
        ger = {a: (-0.1 * h, 0, 0) for a in AYAK}
        return [
            (0, P(), YUMUSAK),
            (0.07, P(govde=(-0.08 * h * g, 0, -0.03), egim=(5 * g, 0, -3), gogus=(6 * g, 3, -6), boyun=(16 * g, 0, -10), kafa=(-18, 8, -6), cene=22,
                     kuyruk=(14, 0, 0), kanat=(18, -10, 0)), CIK),
            (0.2, P(govde=(-0.17 * h * g, 0, -0.08 * h), egim=(7 * g, -3, -5), gogus=(4 * g, 5, -9), boyun=(10 * g, 0, -24), kafa=(14, 14, -14), cene=30,
                    kuyruk=(-20, 0, 14), kanat=(30, -18, 0), ayak={**ger, "oL": (-0.12 * h, 0, 0.12 * h, 30), "aR": (-0.16 * h, 0, 0.07 * h, 20)}), CIK),
            (0.34, P(govde=(-0.18 * h * g, 0, -0.15 * h), egim=(-2, 0, -3), gogus=(-4, 2, -4), boyun=(-14, 0, -8), kafa=(4, 6, -4), cene=12,
                     kuyruk=(-14, 0, -6), kanat=(-8, 8, 0), ayak={**ger, "aR": (-0.16 * h, 0, 0)}), DAL),
            (0.6, P(govde=(-0.09 * h * g, 0, -0.08 * h), egim=(-3, 0, 0), boyun=(-8, 0, 6), kafa=(6, 0, 4), cene=6,
                    ayak={**ger, "aR": (-0.16 * h, 0, 0)}), YUMUSAK),
            (0.8, P(govde=(-0.02, 0, -0.03 * h), ayak={"oL": (-0.03, 0, 0.05 * h, 15), "aR": (-0.05, 0, 0.05 * h, 15), "oR": (-0.05, 0, 0), "aL": (-0.05, 0, 0)}), YUMUSAK),
            (1.0, P(), YUMUSAK),
        ]

    def olum_yan(self):
        """Ön dizleri çözülür, toparlanmaya çalışır, yanına devrilir; bacakları gevşer, baş en son düşer."""
        P, h, s = self.P, self.boy, self.s
        en = self.m.get("yan_en", 0.24) * self.m.get("kalin", 1.0)
        z = -self.orta[2] + en
        ust, alt = ("R", "L") if s < 0 else ("L", "R")   # s=1: sağ yanına
        y0 = {a: self.isk.bas(("on4_" if a[0] == "o" else "ar4_") + a[1])[1] - self.orta[1] for a in AYAK}

        def yat(k=1.0, son=0.0):
            """Üstteki bacak aşağı sarkar, alttaki yere yakın uzanır."""
            r = {}
            for a in AYAK:
                x = (0.1 if a[0] == "o" else 0.02) * h + (0.1 * h if a[1] == ust else -0.04 * h)
                r[a] = (x, (-0.55 * y0[a]) if a[1] == ust else -0.25 * y0[a], 0.1 * h * (1 - son), 14, 20, k)
            return r
        dev = lambda a, **e: {**dict(govde=(0, -s * 0.35 * h, z), egim=(0, a * s, 0)), **e}  # noqa: E731
        yb = s  # boyun yere doğru
        by = self.m.get("boyun_yat", 0)
        kd, kt = self.m.get("kanat_dus", (-40, 72))  # kanatlar gövdeye katlanır
        return [
            (0, P(), YUMUSAK),
            (0.09, P(govde=(-0.08 * h, 0, -0.03), egim=(5, 0, -3), gogus=(6, 3, -6), boyun=(16, 0, -10), kafa=(-18, 8, -6), cene=24, kanat=(24, -12, 0)), CIK),
            (0.42, P(govde=(-0.06 * h, 0, -0.12 * h), egim=(-5, 4 * s, 0), gogus=(-8, 3 * s, 0), boyun=(-24, 0, 12), kafa=(-6, 0, 10), cene=10,
                     kuyruk=(-20, 0, 0), kanat=(-12, 14, 0)), YUMUSAK),
            (0.72, P(govde=(0.03 * h, 0, -0.3 * h), egim=(-16, 3 * s, 0), gogus=(-8, 0, 0), boyun=(20, 0, 0), kafa=(16, 0, 0), cene=26,
                     kuyruk=(-10, 0, 0), kanat=(20, 5, 0), ayak=dict(o=(-0.22 * h, 0, 0.03 * h, 50, 10), a=(0, 0, 0))), DAL),
            (1.0, P(govde=(0.0, 0.03 * s, -0.2 * h), egim=(-9, -6 * s, 0), gogus=(-4, 0, 0), boyun=(28, 0, -8), kafa=(10, 0, -6), cene=30,
                    kuyruk=(0, 0, 10), kanat=(34, 0, 0), ayak=dict(o=(-0.12 * h, 0, 0.02 * h, 30, 5), a=(0, 0, 0))), YUMUSAK),
            (1.45, P(**dev(80, govde=(0, -s * 0.3 * h, z + 0.07 * h)), boyun=(14 + by, 0, 22 * yb), kafa=(4, 0, 12 * yb), cene=16,
                     kuyruk=(0, 0, 10), kanat=(0.4 * kd, 0.6 * kt, 0), ayak=yat(0.95)), DAL),
            (1.56, P(**dev(85, govde=(0, -s * 0.33 * h, z + 0.04 * h)), boyun=(6 + by, 0, -4 * yb), kafa=(0, 0, -4 * yb), cene=10,
                     kuyruk=(0, 0, -6), kanat=(0.8 * kd, 0.85 * kt, 0), ayak=yat(1, 0.3)), CIK),
            (1.74, P(**dev(87), boyun=(-6 + by, 0, -12 * yb), kafa=(-6, 0, -8 * yb), cene=14, kuyruk=(0, 0, -10), kanat=(1 * kd, 1 * kt, 0), ayak=yat(1, 1)), DAL),
            (1.88, P(**dev(86), boyun=(-6 + by, 0, -8 * yb), kafa=(-6, 0, -5 * yb), cene=12, kuyruk=(0, 0, -10), kanat=(0.92 * kd, 1 * kt, 0), ayak=yat(1, 0.8)), CIK),
            (2.06, P(**dev(87), boyun=(-8 + by, 0, -12 * yb), kafa=(-8, 0, -8 * yb), cene=9, kuyruk=(0, 0, -12), kanat=(1 * kd, 1.02 * kt, 0), ayak=yat(1, 1)), DAL),
            (2.5, None, YUMUSAK),
        ], 2.5, 1.4

    def olum_karin(self):
        """Geniş gövdeli olanlar yan devrilmez: bacakları iki yana açılır, karnının üstüne çöker, boynu ve başı yere serilir."""
        P, h = self.P, self.boy
        cok = self.m.get("cokus", 0.62) * h
        ac = dict(o=(0.12 * h, 0.16 * h, 0, 0, 0, 0, 25), a=(-0.12 * h, 0.16 * h, 0, 0, 0, 0, 25))
        yb = self.m.get("boyun_dus", -46)
        ka = min(-yb * 0.45, 22)
        return [
            (0, P(), YUMUSAK),
            (0.09, P(govde=(-0.06 * h, 0, -0.03), egim=(4, 0, -3), boyun=(14, 0, -10), kafa=(-14, 8, -6), cene=24, kanat=(24, -12, 0)), CIK),
            (0.45, P(govde=(-0.04 * h, 0.03, -0.1 * h), egim=(-3, 5, 0), boyun=(-20, 0, 12), kafa=(-4, 0, 10), cene=10, kuyruk=(-10, 0, 10), kanat=(-10, 14, 0)), YUMUSAK),
            (0.95, P(govde=(-0.04 * h, -0.02, -0.12 * h), egim=(7, -4, 0), boyun=(26, 0, -6), kafa=(14, 0, -6), cene=32, kuyruk=(8, 0, -10), kanat=(34, 0, 0)), YUMUSAK),
            (1.3, P(govde=(0.02, 0, -cok), egim=(-5, 3, 0), boyun=(10, 0, 0), kafa=(4, 0, 0), cene=16, kanat=(22, 20, 0), ayak=ac), DAL),
            (1.42, P(govde=(0.02, 0, -cok * 0.93), egim=(-3, 1, 0), boyun=(-14, 4, 6), kafa=(-6, 0, 0), cene=12, kanat=(0, 26, 0), ayak=ac), CIK),
            (1.64, P(govde=(0.03, 0, -cok), egim=(-4, 4, 0), boyun=(yb, 6, 14), kafa=(ka, 10, 8), cene=16, kanat=(-14, 30, 0), ayak=ac), DAL),
            (1.76, P(govde=(0.03, 0, -cok), egim=(-4, 4, 0), boyun=(yb * 0.9, 6, 15), kafa=(ka * 0.85, 12, 10), cene=12, kanat=(-11, 31, 0), ayak=ac), CIK),
            (1.95, P(govde=(0.03, 0, -cok), egim=(-4, 5, 0), boyun=(yb, 8, 16), kafa=(ka, 16, 12), cene=9, kanat=(-15, 32, 0), ayak=ac), DAL),
            (2.5, None, YUMUSAK),
        ], 2.5, 1.32
