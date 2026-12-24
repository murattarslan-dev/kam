"""Tulpar'ın hareketleri. Tarif (Murat onayı, 23 Ara 2026): bozkırın gururlu, özgür yel atı.

Kanadını göstermeyi sevmez: beklerken böğrüne kapalıdır, yalnız koşarken bir anda açılır. Ön toynağıyla yeri eşeler,
yelesini savurur. Saldırıda dörtnala fırlar, son adımda yerden kesilip iki ön toynağıyla iner, geniş bir yay çizip
yerine döner. Darbede yana sıçrar, başını savurur, toynağını yere vurur. Düşerken dizleri çözülür, kanatları ilk kez
dururken sonuna kadar açılır; sonra yanına yatar, kanadı üstüne iner, başını yere koyar.
Tay Tulpar yerinde duramaz, zıplayarak gelir, dönüp çifte atar. Gök Tulpar şaha kalkıp kişner, havadan koşarak gelir,
toynağı değince yelesinde şimşek parlar.
"""
import math

import numpy as np
from scipy.interpolate import PchipInterpolator

from cekirdek import CIK, DAL, DUZ, YUMUSAK

AYAK = ("oL", "oR", "aL", "aR")


def g(t, a, b):
    """a anında 0, b anında 1 olan yumuşak geçiş."""
    return YUMUSAK(min(max((t - a) / (b - a), 0), 1))


def kar(p, q, u):
    """İki pozun karışımı."""
    return dict(p) if u <= 0 else dict(q) if u >= 1 else {a: p[a] * (1 - u) + q[a] * u for a in p}


def kanat(k, p, kapa=0.0, aci=0.0, topla=0.0, burk=0.0):
    """Pozun yalnız kanatlarını değiştirir. aci: 1 yukarıda, -1 aşağıda (kademenin kendi çırpış aralığı)."""
    c = k.m["cirpis"]
    kal = c["orta"] + c["gen"] * aci
    q = k.P(kanat=(kal, c.get("topla", 0) + topla, burk, 0, 0), kapa=kapa)
    for t in "LR":
        for i in "123":
            p[f"kanat{i}_{t}"] = q[f"kanat{i}_{t}"]
    return p


def ornekle(f, sure):
    """Zamana bağlı pozu anahtarlara çevirir."""
    n = round(sure * 30)
    return [(i * sure / n, f(i * sure / n), DUZ) for i in range(n + 1)]


def iz(*l):
    """[an, yolun payı, yana kayma, dönüş]: oyun kahramanı bu yoldan götürüp getirir."""
    l = np.array(l, float)
    t = np.arange(0, l[-1, 0] + 1e-6, 1 / 20)
    v = np.stack([PchipInterpolator(l[:, 0], l[:, i])(t) for i in (1, 2, 3)], 1)
    return [[round(float(a), 3), round(float(x), 3), round(float(y), 3), round(float(z), 1)] for a, (x, y, z) in zip(t, v)]


# ---------------------------------------------------------------- bekleyiş

def bekleme(esele=2, savur=1.0, tepin=0.0):
    def f(k, p, t, faz):
        """Ön toynağıyla yeri eşeler, burnundan solur, yelesini savurur, kulakları oynar."""
        s, h = k.m["bekleme"]["sure"], k.boy
        u = t / s
        w = g(u, 0.16, 0.22) - g(u, 0.42, 0.48)
        c = w * 0.5 * (1 - math.cos(2 * math.pi * esele * min(max((u - 0.18) / 0.26, 0), 1)))
        d = w * math.sin(2 * math.pi * esele * min(max((u - 0.18) / 0.26, 0), 1))
        p["oL"] = p["oL"] + [0.12 * h * d, 0, 0.13 * h * c, 38 * c, 12 * c, 0, 0, 0]
        p["govde"] = p["govde"] + [-0.03 * h * w, -0.02 * h * w, -0.012 * h * w]
        solu = (g(u, 0.5, 0.53) - g(u, 0.57, 0.6)) * math.sin(2 * math.pi * 7 * (u - 0.5) * s / 2)
        q = (g(u, 0.64, 0.68) - g(u, 0.8, 0.87)) * savur
        yan = q * math.sin(2 * math.pi * 2 * min(max((u - 0.65) / 0.2, 0), 1))
        for a in k.boyunlar[""]:
            p[a] = p[a] + [-9 * w + 9 * q, 8 * yan, 9 * yan]
        p["kafa"] = p["kafa"] + [-5 * w + 8 * q + 3 * solu, 13 * yan, 12 * yan]
        p["gogus"] = p["gogus"] + [1.5 * q, 0, 3 * yan]
        z = tepin * (g(u, 0.86, 0.88) - g(u, 0.97, 0.99)) * abs(math.sin(2 * math.pi * 2 * (u - 0.86) / 0.12 / 2))
        if tepin:  # tay: iki ön ayağının üstünde küçük küçük zıplar
            p["govde"] = p["govde"] + [0, 0, 0.12 * h * z]
            for a in ("oL", "oR"):
                p[a] = p[a] + [0.03 * h * z, 0, 0.26 * h * z, 45 * z, 0, 0, 0, 0]
        for a, yn, f0 in (("kulakL", 1, 0.0), ("kulakR", -1, 1.3)):
            if a in p:
                o = max(0, math.sin(2 * math.pi * (3 * u) + f0)) ** 6
                p[a] = p[a] + [-16 * o - 14 * q, 0, 26 * o * yn]
    return f


# ---------------------------------------------------------------- saldırılar

def kos(k, t, t0, tur=0.46):
    return k.kosu(t - t0, tur)


def dortnal(k):
    """Tulpar: toplanır, dörtnala fırlar, kanatları açılır, sıçrayıp ön toynaklarıyla iner, yay çizerek döner."""
    P, h = k.P, k.boy
    vur, sure = 1.68, 3.9
    topla = P(govde=(-0.16 * h, 0, -0.15 * h), egim=(5, 0, 0), gogus=(3, 0, 0), boyun=(-18, 0, 0), kafa=(-8, 0, 0), kuyruk=(-14, 0, 0),
              ayak=dict(oL=(-0.02 * h, 0, 0), oR=(0.02 * h, 0, 0.0), a=(0.06 * h, 0, 0, 6)))
    sic = P(govde=(0.0, 0, 0.42 * h), egim=(30, 0, 0), gogus=(6, 0, 0), boyun=(-4, 0, 0), kafa=(-14, 0, 0), cene=14, kuyruk=(-26, 0, 0),
            ayak=dict(oL=(0.12 * h, 0, 1.0 * h, 95, 0), oR=(0.22 * h, 0, 1.1 * h, 85, 0), a=(-0.12 * h, 0, 0.16 * h, 40)))
    ezer = P(govde=(0.12 * h, 0, 0.12 * h), egim=(9, 0, 0), gogus=(-4, 0, 0), boyun=(-16, 0, 0), kafa=(-12, 0, 0), cene=10, kuyruk=(16, 0, 0),
             ayak=dict(oL=(0.42 * h, 0, 0.34 * h, 0), oR=(0.5 * h, 0, 0.3 * h, 0), a=(0.02 * h, 0, 0.05 * h, 20)))
    otur = P(govde=(0.12 * h, 0, -0.16 * h), egim=(-8, 0, 0), gogus=(-6, 0, 0), boyun=(-16, 0, 0), kafa=(-6, 0, 0), kuyruk=(22, 0, 0),
             ayak=dict(oL=(0.3 * h, 0, 0), oR=(0.38 * h, 0, 0), a=(0.12 * h, 0, 0)))

    def f(t):
        p = kar(P(), topla, g(t, 0, 0.3))
        p = kar(p, kos(k, t, 0.36), g(t, 0.34, 0.5))
        p = kar(p, sic, g(t, 1.18, 1.44))
        p = kar(p, ezer, DAL(min(max((t - 1.5) / (vur - 1.5), 0), 1)))
        p = kar(p, otur, CIK(min(max((t - vur) / 0.12, 0), 1)))
        p = kar(p, kos(k, t, 1.95, 0.5), g(t, 1.86, 2.08))
        d = g(t, 2.0, 2.3) - g(t, 3.15, 3.45)  # yayı dönerken içe yatar
        p["kalca"] = p["kalca"] + [0, -11 * d, 0]
        for a in k.boyunlar[""]:
            p[a] = p[a] + [0, 0, 8 * d]
        p = kar(p, P(govde=(-0.04 * h, 0, -0.08 * h), egim=(3, 0, 0), boyun=(10, 0, 0), kafa=(4, 0, 0), kuyruk=(8, 0, 0)), g(t, 3.2, 3.45))
        p = kar(p, P(), g(t, 3.5, sure))
        # kanat: koşarken bir anda açılır, sıçrarken yukarı, inerken aşağı vurur, dönüşte gergin süzer
        ac = CIK(min(max((t - 0.74) / 0.2, 0), 1)) * (1 - g(t, 3.3, 3.75))
        v = [(0, 0.2), (0.74, 0.2), (0.94, 1.0), (1.16, 0.0), (1.4, 1.1), (1.5, 1.1), (vur, -0.7), (1.86, -0.5), (2.1, 0.55), (2.5, 0.25), (3.0, 0.4), (3.3, 0.8), (sure, 0.3)]
        return kanat(k, dict(p), 1 - ac, float(PchipInterpolator(*zip(*v))(t)))
    k.m["yol"]["iz"] = iz((0, 0, 0, 0), (0.36, 0, 0, 0), (0.6, 0.1, 0, 0), (1.2, 0.66, 0, 0), (1.6, 0.98, 0, 0), (vur, 1, 0, 0), (1.92, 1, 0, 0),
                          (2.1, 0.99, 0.12, 40), (2.35, 0.86, 0.5, 115), (2.65, 0.5, 0.72, 168), (2.95, 0.14, 0.55, 205), (3.2, -0.04, 0.22, 270), (3.45, 0, 0, 350), (3.6, 0, 0, 360), (sure, 0, 0, 360))
    return ornekle(f, sure), sure, vur, []


def cifte(k):
    """Tay Tulpar: zıplaya zıplaya gelir, dönüp çifte atar, sekerek kaçar."""
    P, h = k.P, k.boy
    vur, sure = 1.42, 3.0
    top = P(govde=(0, 0, 0.0), egim=(2, 0, 0), boyun=(8, 0, 0), ayak={a: (0.02 * h if a[0] == "a" else -0.02 * h, 0, 0.14 * h, 50 if a[0] == "o" else 26, 10) for a in AYAK})
    cok = P(govde=(0, 0, -0.14 * h), egim=(-2, 0, 0), boyun=(-8, 0, 0), kafa=(4, 0, 0))
    one = P(govde=(0.1 * h, 0, -0.06 * h), egim=(-24, 0, 0), gogus=(-5, 0, 0), boyun=(-14, 0, 0), kafa=(-4, 0, 0), kuyruk=(24, 0, 0),
            ayak=dict(o=(0.08 * h, 0, 0), a=(0.22 * h, 0, 0.62 * h, 60)))
    tep = P(govde=(0.02 * h, 0, 0.1 * h), egim=(-34, 0, 0), gogus=(-4, 0, 0), boyun=(-6, 0, 0), kafa=(8, 0, 0), kuyruk=(46, 0, 0),
            ayak=dict(o=(0.06 * h, 0, 0), aL=(-0.62 * h, 0, 0.98 * h, 70), aR=(-0.56 * h, 0, 0.9 * h, 70)))

    def zip_(t, t0, s):
        """s saniyede bir zıplama; (poz, yükseklik)"""
        u = ((t - t0) / s) % 1.0
        y = max(0, math.sin(math.pi * (u - 0.18) / 0.82)) if u > 0.18 else 0
        return kar(cok, top, min(1, 1.6 * y)), y

    def f(t):
        q, y = zip_(t, 0.1, 0.34)
        w = g(t, 0.05, 0.14) - g(t, 1.12, 1.2)
        p = kar(P(), q, w)
        p["govde"] = p["govde"] + [0, 0, 0.3 * h * y * w]
        for a in AYAK:
            p[a] = p[a] + [0, 0, 0.3 * h * y * w, 0, 0, 0, 0, 0]
        p = kar(p, one, g(t, 1.14, 1.32))
        p = kar(p, tep, DAL(min(max((t - 1.32) / (vur - 1.32), 0), 1)))
        p = kar(p, cok, g(t, 1.52, 1.72))
        q, y = zip_(t, 1.72, 0.36)
        w = g(t, 1.72, 1.8) - g(t, 2.74, 2.82)
        p = kar(p, q, w)
        p["govde"] = p["govde"] + [0, 0, 0.24 * h * y * w]
        for a in AYAK:
            p[a] = p[a] + [0, 0, 0.24 * h * y * w, 0, 0, 0, 0, 0]
        p = kar(p, P(), g(t, 2.76, sure))
        ac = g(t, 0.1, 0.25) * (1 - g(t, 2.7, 2.95))
        return kanat(k, dict(p), 1 - ac, math.sin(2 * math.pi * 6 * t))  # küçük kanatlar boşuna çırpar
    k.m["yol"]["iz"] = iz((0, 0, 0, 0), (0.16, 0, 0, 0), (0.44, 0.3, 0, 0), (0.5, 0.32, 0, 0), (0.78, 0.66, 0, 0), (0.84, 0.7, 0, 20), (1.12, 1, 0, 180), (1.7, 1, 0, 180),
                          (2.08, 0.62, 0, 180), (2.44, 0.26, 0, 180), (2.5, 0.2, 0, 190), (2.8, 0, 0, 360), (sure, 0, 0, 360))
    return ornekle(f, sure), sure, vur + 0.05, []  # ayaklar bu kadar geriden yetişir


def firtina(k):
    """Gök Tulpar: şaha kalkıp kişner, havayı basamak yapıp koşar, gökten iner gibi toynağını vurur."""
    P, h = k.P, k.boy
    vur, sure = 2.75, 5.0
    sah = lambda a, b, bo, ka: P(govde=(-0.06 * h, 0, 0.2 * h), egim=(40, 0, 0), gogus=(8, 0, 0), boyun=(bo, 0, 0), kafa=(ka, 0, 0), cene=26, kuyruk=(-30, 0, 0),  # noqa: E731
                                 ayak=dict(oL=(0.12 * h, 0, a * h, 85, 0), oR=(0.2 * h, 0, b * h, 75, 0), a=(0.06 * h, 0, 0)))
    ezer = P(govde=(0.12 * h, 0, 0.2 * h), egim=(14, 0, 0), gogus=(-3, 0, 0), boyun=(-14, 0, 0), kafa=(-14, 0, 0), cene=16, kuyruk=(16, 0, 0),
             ayak=dict(oL=(0.44 * h, 0, 0.36 * h, 0), oR=(0.52 * h, 0, 0.32 * h, 0), a=(0, 0, 0.12 * h, 30)))
    otur = P(govde=(0.12 * h, 0, -0.2 * h), egim=(-9, 0, 0), gogus=(-6, 0, 0), boyun=(-18, 0, 0), kafa=(-6, 0, 0), kuyruk=(22, 0, 0),
             ayak=dict(oL=(0.3 * h, 0, 0), oR=(0.4 * h, 0, 0), a=(0.12 * h, 0, 0)))
    yuk = PchipInterpolator([0, 1.05, 1.3, 1.75, 2.3, 2.5, vur, 3.05, 3.4, 4.0, 4.4, sure], [0, 0, 0.25, 0.62, 0.78, 0.86, 0, 0, 0.42, 0.34, 0, 0])

    def f(t):
        c = 0.5 - 0.5 * math.cos(2 * math.pi * 2.6 * t)
        p = kar(P(), P(govde=(-0.1 * h, 0, -0.16 * h), egim=(-3, 0, 0), boyun=(-16, 0, 0), kafa=(-6, 0, 0)), g(t, 0, 0.26))
        p = kar(p, kar(sah(0.72, 0.98, 8, -16), sah(0.98, 0.74, 2, -8), c), g(t, 0.26, 0.55))
        p = kar(p, k.kosu(t - 1.1, 0.5), g(t, 1.0, 1.25))
        p = kar(p, sah(1.02, 1.12, 0, -14), g(t, 2.2, 2.5))
        p = kar(p, ezer, DAL(min(max((t - 2.55) / (vur - 2.55), 0), 1)))
        p = kar(p, otur, CIK(min(max((t - vur) / 0.12, 0), 1)))
        p = kar(p, k.kosu(t - 3.05, 0.5), g(t, 3.0, 3.25))
        d = g(t, 3.1, 3.4) - g(t, 4.1, 4.4)
        z = float(yuk(t)) * h
        p["govde"] = p["govde"] + [0, 0, z]
        for a in AYAK:
            p[a] = p[a] + [0, 0, z, 0, 0, 0, 0, 0]
        p["kalca"] = p["kalca"] + [6 * g(t, 1.1, 1.4) * (1 - g(t, 1.8, 2.2)), -12 * d, 0]
        for a in k.boyunlar[""]:
            p[a] = p[a] + [0, 0, 8 * d]
        p = kar(p, P(govde=(-0.04 * h, 0, -0.1 * h), egim=(3, 0, 0), boyun=(10, 0, 0), kafa=(4, 0, 0), kuyruk=(8, 0, 0)), g(t, 4.3, 4.5))
        p = kar(p, P(), g(t, 4.55, sure))
        ac = CIK(min(max((t - 0.36) / 0.3, 0), 1)) * (1 - g(t, 4.35, 4.85))
        v = [(0, 0.2), (0.36, 0.3), (0.62, 1.1), (0.95, 0.9), (1.2, -0.9), (1.45, 0.95), (1.7, -0.8), (1.95, 0.9), (2.2, -0.5), (2.5, 1.15), (2.58, 1.15), (vur, -0.8), (3.0, -0.6), (3.25, 0.8), (3.5, -0.5), (3.8, 0.5), (4.35, 0.8), (sure, 0.3)]
        return kanat(k, dict(p), 1 - ac, float(PchipInterpolator(*zip(*v))(t)))
    k.m["yol"]["iz"] = iz((0, 0, 0, 0), (1.05, 0, 0, 0), (1.3, 0.1, 0, 0), (2.2, 0.8, 0, 0), (2.65, 0.99, 0, 0), (vur, 1, 0, 0), (3.05, 1, 0, 0),
                          (3.2, 0.99, 0.12, 40), (3.45, 0.86, 0.52, 115), (3.75, 0.5, 0.76, 168), (4.05, 0.14, 0.56, 205), (4.3, -0.04, 0.22, 275), (4.5, 0, 0, 350), (4.62, 0, 0, 360), (sure, 0, 0, 360))
    return ornekle(f, sure), sure, vur, []


# ---------------------------------------------------------------- darbe, düşüş

def darbe(guc=1.0, kisne=1.0):
    def f(k):
        """Yana sıçrar, başını savurup kişner, toynağını yere vurarak yeniden dikilir."""
        P, h = k.P, k.boy
        y = 0.2 * h * guc
        yer = {a: (-0.04 * h, y, 0) for a in AYAK}
        dik = dict(egim=(3, 0, 0), gogus=(3, 0, 0))
        return [
            (0, P(), YUMUSAK),
            (0.08, P(govde=(-0.05 * h, 0.2 * y, -0.06 * h), egim=(3, -7 * guc, 4), gogus=(4, -4, 6), boyun=(12, -6, 14), kafa=(-12, -8, 8), cene=16, kapa=0.8, kanat=(8, 0, 0)), CIK),
            (0.22, P(govde=(-0.08 * h, 0.75 * y, 0.16 * h * guc), egim=(6, -5 * guc, 6), gogus=(4, 0, 6), boyun=(18, 0, 10), kafa=(-6, 0, 8), cene=24, kuyruk=(-20, 0, 14), kapa=0.45,
                     ayak={a: (-0.03 * h, 0.7 * y, (0.24 if a[0] == "o" else 0.16) * h * guc, 45, 10) for a in AYAK}), YUMUSAK),
            (0.36, P(govde=(-0.06 * h, 1.05 * y, -0.12 * h), egim=(-3, 4, 2), boyun=(-10, 4, -8), kafa=(6, 8, -8), cene=8, kuyruk=(12, 0, -8), kapa=0.7, ayak=yer), DAL),
            # kişner, yelesini savurur
            (0.56, P(govde=(-0.07 * h, y, -0.02 * h), boyun=(24 * kisne, 6, 10), kafa=(18 * kisne, 10, 6), cene=26 * kisne, kuyruk=(-8, 0, 10), kapa=0.85, ayak=yer, **dik), YUMUSAK),
            (0.72, P(govde=(-0.07 * h, y, -0.02 * h), boyun=(20 * kisne, -8, -12), kafa=(12 * kisne, -14, -10), cene=22 * kisne, kapa=0.95,
                     ayak={**yer, "oL": (0.02 * h, y, 0.34 * h, 70, 0)}, **dik), YUMUSAK),
            # toynağını vurur
            (0.84, P(govde=(-0.03 * h, y, -0.07 * h), egim=(-3, 0, 0), boyun=(-6, 0, 0), kafa=(-4, 0, 0), ayak={**yer, "oL": (0.05 * h, y, 0)}), DAL),
            (0.94, P(govde=(-0.03 * h, y, -0.04 * h), egim=(-2, 0, 0), boyun=(-2, 0, 0), ayak={**yer, "oL": (0.05 * h, y, 0)}), CIK),
            (1.12, P(govde=(-0.02 * h, 0.5 * y, -0.03 * h), ayak={"oL": (0.02 * h, 0.4 * y, 0.08 * h, 25), "oR": (-0.02 * h, y, 0), "aL": (-0.03 * h, y, 0), "aR": (0, 0.4 * y, 0.07 * h, 20)}), YUMUSAK),
            (1.28, P(govde=(0, 0.1 * y, -0.02 * h), ayak={"oL": (0, 0, 0), "oR": (0, 0.4 * y, 0.07 * h, 25), "aL": (0, 0.4 * y, 0.06 * h, 20), "aR": (0, 0, 0)}), YUMUSAK),
            (1.45, P(), YUMUSAK),
        ]
    return f


def olum(agir=1.0):
    def f(k):
        P, h, s = k.P, k.boy, k.s
        c = k.m["cirpis"]
        kal = lambda a, b=0: (c["orta"] + c["gen"] * a, c.get("topla", 0) + b, 0, 0, 0)  # noqa: E731
        ust, alt = ("R", "L") if s < 0 else ("L", "R")
        kp = lambda u, a: (u, a) if ust == "L" else (a, u)  # noqa: E731
        z = -k.orta[2] + k.m.get("yan_en", 0.24) * k.m.get("kalin", 1.0)
        y0 = {a: k.isk.bas(("on4_" if a[0] == "o" else "ar4_") + a[1])[1] - k.orta[1] for a in AYAK}
        by = k.m.get("boyun_yat", 0)

        def yat(q, son):
            r = {}
            for a in AYAK:
                x = (0.1 if a[0] == "o" else 0.02) * h + (0.1 * h if a[1] == ust else -0.04 * h)
                r[a] = (x, (-0.55 if a[1] == ust else -0.25) * y0[a], 0.1 * h * (1 - son), 14, 20, q)
            return r
        diz = dict(o=(-0.24 * h, 0, 0.03 * h, 62, 10), a=(0.02 * h, 0, 0))
        cokuk = dict(govde=(0.04 * h, 0, -0.34 * h), egim=(-17, 0, 0), gogus=(-6, 0, 0), ayak=diz)
        yan = lambda a, zz=0.0, **e: dict(govde=(0, -s * 0.35 * h, z + zz * h), egim=(0, a * s, 0), **e)  # noqa: E731
        l = [
            (0, P(), YUMUSAK),
            (0.1, P(govde=(-0.08 * h, 0, -0.03), egim=(5, 0, -3), gogus=(6, 3, -6), boyun=(18, 0, -10), kafa=(-16, 8, -6), cene=24, kapa=0.9), CIK),
            # ön dizleri çözülür
            (0.6, P(**cokuk, boyun=(-10, 0, 6), kafa=(-6, 0, 4), cene=10, kuyruk=(-14, 0, 0)), DAL),
            (0.95, P(**cokuk, boyun=(-20, 0, 0), kafa=(-8, 0, 0), cene=4, kuyruk=(-10, 0, 0)), YUMUSAK),
            # "Kanadım... artık görünüyor..."
            (1.6, P(**cokuk, boyun=(20, 0, 0), kafa=(12, 0, 0), cene=10, kuyruk=(-6, 0, 0), kapa=0, kanat=kal(1.15, 22)), YUMUSAK),
            (2.35, P(**{**cokuk, "govde": (0.04 * h, 0, -0.36 * h)}, boyun=(26, 0, 0), kafa=(18, 0, 0), cene=14, kuyruk=(-6, 0, 0), kapa=0, kanat=kal(1.4, 26)), YUMUSAK),
            # yanına yatar
            (2.85, P(**yan(74, 0.08), boyun=(12 + by, 0, 18 * s), kafa=(6, 0, 10 * s), cene=10, kuyruk=(0, 0, 10), kapa=kp(0.1, 0.8), kanat=kal(0.7), ayak=yat(0.95, 0)), DAL),
            (3.0, P(**yan(82, 0.02), boyun=(4 + by, 0, 4 * s), kafa=(2, 0, 2 * s), cene=8, kuyruk=(0, 0, -4), kapa=kp(0.12, 1), kanat=kal(0.6), ayak=yat(1, 0.5)), CIK),
            # kanadı ağır ağır üstüne iner, başı yere değer
            (3.55, P(**yan(87), boyun=(-6 + by, 0, -10 * s), kafa=(-6, 0, -7 * s), cene=8, kuyruk=(0, 0, -10), kapa=kp(0.55, 1), kanat=kal(0.4), ayak=yat(1, 1)), YUMUSAK),
            (4.1, P(**yan(87), boyun=(-8 + by, 0, -12 * s), kafa=(-8, 0, -8 * s), cene=5, kuyruk=(0, 0, -12), kapa=kp(1, 1), ayak=yat(1, 1)), YUMUSAK),
            (4.5, None, YUMUSAK),
        ]
        return [(round(t * agir, 3), p, e) for t, p, e in l], round(4.5 * agir, 2), round(2.82 * agir, 2)
    return f


EK = {
    1: dict(bekleme=dict(sure=5.0, canli=0.6, kanat=3, hareket=bekleme(3, 0.8, 1.0)), darbe=darbe(1.35), darbe_sure=1.45, olum=olum(0.92), yol=dict(yaklas=0.62),
            cirpis=dict(orta=4, gen=26, topla=-62), kosu_sure=0.46),
    2: dict(bekleme=dict(sure=6.4, canli=0.3, kanat=2, hareket=bekleme(2, 1.0)), darbe=darbe(1.0), darbe_sure=1.45, olum=olum(), yol=dict(yaklas=0.5),
            cirpis=dict(orta=-34, gen=40), kosu_sure=0.5),
    3: dict(bekleme=dict(sure=7.2, canli=0.2, kanat=2, hareket=bekleme(2, 1.1)), darbe=darbe(0.75, 1.15), darbe_sure=1.45, olum=olum(1.08), yol=dict(yaklas=0.5),
            cirpis=dict(orta=-34, gen=42), kosu_sure=0.52,
            simsek=dict(kemik=["yele1", "yele2", "ense", "kuyruk1", "kuyruk2", "kuyruk3"], saldiri=[(0.45, 0.95), (2.75, 3.35)], bekleme=[(2.6, 2.75), (4.55, 4.7)], olum=[(0.05, 0.25)])),
}
SALDIRI = {1: cifte, 2: dortnal, 3: firtina}
