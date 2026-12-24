"""Yelbegen'in hareketleri. Tarif (Murat onayı, 23 Ara 2026): çok başlı, hep aç yamyam dev; gövdesi tek, başları geçimsiz.

Beklerken başlar ayrı ayrı yaşar: ortadaki rakibi gözler, biri uyuklar, biri yanındakine hırlar. Ağır adımlarla gelip
kemik sopasını yandan savurur; rakip sarsılınca ortadaki baş uzanıp ısırır, ötekiler kahkaha atar. Darbede gövdesi az
sarsılır, vurulan baş savrulur, ötekiler kükrer. Düşerken başlar birer birer söner, her birinde gövde biraz daha çöker;
en son uyanık baş söner, dev yüzüstü yıkılır.
Genç Yelbegen'in küçük başı uyuklar, sopa inince uyanıp bakınır. Yedi Başlı önce boynuzunu çalar, yedi baş birden kükrer,
göğsündeki tamga parlar; zincirli gürzünü başının üstünde çevirip tepeden indirir.
"""
import math

import numpy as np

import tepegoz
from cekirdek import CIK, DAL, YUMUSAK, ara_poz
from tulpar import g, iz, kar, ornekle

TAU = 2 * math.pi


def oynat(k, p, ad, egim=0.0, yatir=0.0, cevir=0.0):
    """Yan başlardan birini çevirir. yatir ve cevir gövdenin soluna doğru artı; açı boynun halkalarına bölünür."""
    l = k.zincirler[ad]
    for a in l:
        p[a] = p[a] + np.array((egim, -yatir, cevir), float) / len(l)


def yanda(k, ad):
    """Baş gövdenin solundaysa 1, sağındaysa -1."""
    return k.m["baslar"][ad]


def ort(k, p):
    """Gövde eğilince pelerin havada kalmaz, sırtına serilir."""
    egik = -(p["kalca"][0] + p["bel"][0] + p["gogus"][0])
    for a in k.zincirler["pelerin"]:
        p[a] = p[a] + np.array((min(max(k.m.get("serili", 30) / 60 * egik, 0), k.m.get("serili", 30)) / 3, 0, 0))
    return p


def uyku(t, faz=0.0):
    """Başı önüne düşer, yavaş yavaş kalkar, birden yine düşer: (eğim, yatma)."""
    u = (t + faz) % 1.0
    return -26 + 13 * (g(u, 0.05, 0.75) - g(u, 0.8, 0.92)), 7 * math.sin(TAU * u)


def kendi_halinde(k, p, t, sure, sus=0.0):
    """Beklerken ve yürürken başların kendi canı. sus: 1 olunca hepsi durulur."""
    f, c = TAU * t / sure, 1 - sus
    for i, ad in enumerate(k.m["baslar"]):
        y = yanda(k, ad)
        if ad == k.m["uyuyan"]:
            e, ya = uyku(t / sure, 0.2)
            oynat(k, p, ad, e * c, (ya + 9 * y) * c, 0)
            continue
        fz = 1.7 * i
        oynat(k, p, ad, (4 * math.sin(2 * f + fz) + 3 * math.sin(3 * f + 2 * fz)) * c, 4 * math.sin(f + fz) * c, (11 * math.sin(f + fz) + 5 * math.sin(2 * f + 2.3 * fz)) * c)


def kavga(k, p, t, bas, son, a, b):
    """İki komşu baş birbirine diş gösterir: a döner hırlar, b irkilip karşılık verir."""
    w, w2 = g(t, bas, bas + 0.18) - g(t, son - 0.3, son), g(t, bas + 0.4, bas + 0.55) - g(t, son - 0.5, son - 0.15)
    s = math.sin(t * 34) * 2.2
    don = 1 if yanda(k, b) > yanda(k, a) or (yanda(k, a) == yanda(k, b) and k.isk.bas(b + "2")[1] > k.isk.bas(a + "2")[1]) else -1
    oynat(k, p, a, (-9 + s) * w, 0, 38 * don * w)
    oynat(k, p, b, (8 - s) * w2 - 6 * w * (1 - w2), 8 * don * w, -34 * don * w2)


def kahkaha(k, p, t, guc, atla=()):
    """Başlar geriye kaykılıp omuzları sarsılarak güler."""
    if guc <= 0:
        return
    p["gogus"] = p["gogus"] + np.array((1.6 * math.sin(t * 30) * guc, 0, 0))
    for i, ad in enumerate(k.m["baslar"]):
        if ad not in atla:
            oynat(k, p, ad, (15 + 9 * math.sin(t * 30 + 1.3 * i)) * guc, 6 * yanda(k, ad) * math.sin(t * 7 + i) * guc, 0)


def kukre(k, p, t, guc, atla=()):
    """Rakibe uzanıp kükrer, titrer."""
    for i, ad in enumerate(k.m["baslar"]):
        if ad not in atla:
            oynat(k, p, ad, (-4 + 3 * math.sin(t * 42 + i)) * guc, 3 * math.sin(t * 37 + 2 * i) * guc, -9 * yanda(k, ad) * guc)


def bekleme(k, p, t, f):
    sure = k.m["bekleme"]["sure"]
    kendi_halinde(k, p, t, sure)
    for a, b, bas, son in k.m["kavga"]:
        kavga(k, p, t, bas * sure, son * sure, a, b)
    bak = g(t, 0.62 * sure, 0.68 * sure) - g(t, 0.84 * sure, 0.92 * sure)  # ortadaki baş gözünü rakibinden ayırmaz
    p["gogus"] = p["gogus"] + [-6 * bak, 0, 0]
    p["kafa"] = p["kafa"] + [5 * bak, 6 * bak * math.sin(TAU * t / sure), 0]


def yuru(k, t, sure):
    p = tepegoz.adim(k, t, sure, **k.m.get("tasi", {}))
    kendi_halinde(k, p, t, sure)
    return p


def geri(k, t, sure):
    """Sırtını dönüp gider; uyumayan bir baş omzunun üstünden rakibini gözler."""
    p = tepegoz.adim(k, t, sure, **{**k.m.get("tasi", {}), **({"silah": tepegoz.SURU} if k.m.get("surur") else {})})
    kendi_halinde(k, p, t, sure)
    ad = k.m["nobetci"]
    if ad:
        oynat(k, p, ad, 6, 0, 120 * yanda(k, ad))
    return p


def isir(genc=False):
    def f(k):
        """Sopasını yandan savurur, üstüne eğilip ısırır, ötekiler güler."""
        P = k.P
        l, _, vurus, _ = tepegoz.yandan(k)
        l = [x for x in l if x[0] < 1.5]
        ac = dict(ayakS=(-0.02, 0.08, 0.02, 24), ayakB=(0.24, 0.06, 0))
        yan = dict(silah=(0.35, 0.35, -0.75, 0.5, 0.3, -0.75), bos_el=("+", (0.02, 0.1, 0.02), (0, 0, 0)))
        l += [
            (1.62, P(govde=(0.12, -0.04, -0.12), kalca=(3, -2, -14), bel=(3, 0, -8), gogus=(8, 0, -8), kafa=(18, 0, 22), **yan, **ac), YUMUSAK),
            (1.78, P(govde=(0.34, -0.02, -0.2), kalca=(-20, 0, -4), bel=(-14, 0, 0), gogus=(-16, 0, 0), kafa=(10, 0, 0), **yan, **ac), DAL),
            (1.86, P(govde=(0.37, 0, -0.22), kalca=(-22, 0, -2), bel=(-15, 0, 0), gogus=(-18, 0, 2), kafa=(-14, 0, 2), **yan, **ac), CIK),
            (1.98, P(govde=(0.34, 0, -0.2), kalca=(-20, 2, 2), bel=(-13, 0, 2), gogus=(-15, 3, 5), kafa=(-8, 14, 14), **yan, **ac), YUMUSAK),
            (2.1, P(govde=(0.33, 0, -0.2), kalca=(-19, -2, -2), bel=(-12, 0, -2), gogus=(-14, -3, -5), kafa=(-8, -14, -14), **yan, **ac), YUMUSAK),
            (2.3, P(govde=(0.12, 0, -0.1), kalca=(-2, 0, 0), bel=(2, 0, 0), gogus=(6, 0, 0), kafa=(12, 0, 0), **yan, ayakB=(0.2, 0.04, 0)), CIK),
            (3.0, P(govde=(0.06, 0, -0.06), kalca=(-1, 0, 0), bel=(1, 0, 0), gogus=(4, 0, 0), kafa=(6, 0, 0), **yan, ayakB=(0.14, 0.03, 0)), YUMUSAK),
            (3.4, P(govde=(0.02, 0, -0.04), gogus=(-3, 0, 4), kafa=(4, 0, -4), silah=tepegoz.SURU if k.m.get("surur") else None), YUMUSAK),
        ]
        uyuyan = k.m["uyuyan"]

        def p(t):
            q = dict(ara_poz(l, t))
            sus = g(t, 0, 0.3) - g(t, 2.9, 3.4)
            kendi_halinde(k, q, t, 6.0, sus)
            for i, ad in enumerate(k.m["baslar"]):  # savuruşta geride kalıp sonra yetişirler
                w = (g(t, 0.3, 0.9) - g(t, 1.0, 1.12)) * 20 - (g(t, 1.02, 1.16) - g(t, 1.4, 1.7)) * 26
                if ad != uyuyan or not genc:
                    oynat(k, q, ad, 0, 0, -w * k.s)
            if genc:  # küçük baş sopanın sesine uyanır, şaşkın şaşkın bakınır, yine dalar
                e, ya = uyku(t / 6.0, 0.2)
                irk, dal = g(t, 1.1, 1.2), g(t, 2.9, 3.35)
                oynat(k, q, uyuyan, e * sus * (1 - irk) + (20 * (irk - g(t, 1.3, 1.6)) + 4) * irk * (1 - dal) + e * dal * sus,
                      0, (34 * (g(t, 1.45, 1.6) - g(t, 1.9, 2.05)) - 34 * (g(t, 1.95, 2.1) - g(t, 2.45, 2.6)) + 26 * (g(t, 2.5, 2.65) - dal)))
            else:
                kahkaha(k, q, t, g(t, 1.95, 2.15) - g(t, 2.85, 3.15))
            return ort(k, q)
        return ornekle(p, 3.4), 3.4, vurus, []
    return f


def boynuz(k):
    """Boynuzunu çalar, yedi baş birden kükrer; ağır ağır yürür, gürzünü başının üstünde çevirip indirir, sırtını dönüp döner."""
    P = k.P
    cal, kuk, yol, cev, vur, don, son = 0.45, 1.15, 1.75, 2.85, 4.0, 5.0, 6.8
    uf = k.m["boynuz"]
    ger = dict(ayakS=(-0.05, 0.08, 0), ayakB=(0.2, 0.06, 0))
    duz = [
        (0, P(), YUMUSAK),
        (cal, P(govde=(-0.03, 0, -0.03), kalca=(3, 0, 0), bel=(4, 0, 0), gogus=(7, 0, 0), kafa=(4, 0, 0), bos_el=("+", uf, (0, 0, 0))), YUMUSAK),
        (kuk - 0.15, P(govde=(0.02, 0, -0.03), kalca=(-2, 0, 0), bel=(3, 0, 0), gogus=(10, 0, 0), kafa=(12, 0, 0), bos_el=("+", uf, (0, 0, 0.1))), YUMUSAK),
        (kuk + 0.08, P(govde=(0.08, 0, -0.1), kalca=(-9, 0, 0), bel=(-7, 0, 0), gogus=(-12, 0, 0), kafa=(12, 0, 0),
                       silah=("+", (0.05, 0.25, 0.12), (0, 0.5, 0)), bos_el=("+", (0.05, 0.25, 0.05), (0, 0.3, 0))), DAL),
        (yol - 0.1, P(govde=(0.07, 0, -0.09), kalca=(-8, 0, 0), bel=(-6, 0, 0), gogus=(-10, 0, 0), kafa=(11, 0, 0),
                      silah=("+", (0.05, 0.25, 0.12), (0, 0.5, 0)), bos_el=("+", (0.05, 0.25, 0.05), (0, 0.3, 0))), YUMUSAK),
        (yol + 0.3, P(), YUMUSAK),
        (cev, P(govde=(-0.02, 0, -0.06), kalca=(2, 0, 4), bel=(3, 0, 4), gogus=(5, 0, 6), kafa=(0, 0, -12), silah=(0.05, 0.5, 0.7, -0.7, 0.7, 0.2), **ger), YUMUSAK),
        (vur - 0.2, P(govde=(-0.08, 0, 0.0), kalca=(7, 0, 8), bel=(7, 0, 6), gogus=(11, 0, 8), kafa=(-6, 0, -18), silah=(-0.05, 0.3, 0.92, -0.85, 0.1, 0.5), **ger), YUMUSAK),
        (vur, P(govde=(0.22, 0, -0.19), kalca=(-15, 0, -6), bel=(-13, 0, -5), gogus=(-20, 0, -6), kafa=(18, 0, 6), silah=(0.85, 0.0, 0.05, 0.85, 0, -0.45), **ger), DAL),
        (vur + 0.1, P(govde=(0.26, 0, -0.26), kalca=(-19, 0, -9), bel=(-16, 0, -7), gogus=(-25, 0, -8), kafa=(24, 0, 8), silah=(0.8, -0.05, -0.25, 0.85, -0.05, -0.5), **ger), CIK),
        (vur + 0.45, P(govde=(0.22, 0, -0.2), kalca=(-14, 0, -8), bel=(-12, 0, -6), gogus=(-17, 0, -6), kafa=(20, 0, 6), silah=(0.75, 0.0, -0.3, 0.8, 0, -0.55), **ger), YUMUSAK),
        (don - 0.1, P(govde=(0.02, 0, -0.04), kalca=(0, 0, 0), bel=(2, 0, 0), gogus=(5, 0, 0), kafa=(5, 0, 0), silah=(0.2, 0.3, -0.85, 0.2, 0.15, -0.95)), YUMUSAK),
        (don + 0.1, P(), YUMUSAK), (son, P(), YUMUSAK),
    ]

    def p(t):
        q = dict(ara_poz(duz, t))
        if cev - 0.15 < t < vur - 0.1:  # zincir başının üstünde iki tur döner
            w, a = g(t, cev - 0.15, cev + 0.15) * (1 - g(t, vur - 0.32, vur - 0.14)), -TAU * 2 * (t - cev) / (vur - 0.2 - cev)
            r = k.el(k.s, (0.05 + 0.1 * math.cos(a), 0.3 + 0.1 * math.sin(a), 0.88, math.cos(a), math.sin(a), 0.12))
            ad = "tut_" + ("L" if k.s > 0 else "R")
            q[ad] = q[ad] * (1 - w) + r * w
            q["gogus"] = q["gogus"] + np.array((3 * math.cos(a), 3 * math.sin(a), 0)) * w
        for a, b, kac in ((yol, cev, 1), (don, son, 1)):
            w = g(t, a, a + 0.25) * (1 - g(t, b - 0.25, b))
            if w > 0:
                q = kar(q, tepegoz.adim(k, (t - a) / (b - a) * 1.1 * kac, 1.1), w)
        kendi_halinde(k, q, t, son, g(t, 0, 0.3) - g(t, don, son))
        for ad in k.m["baslar"]:  # boynuz çalınırken geriye çekilip soluk alırlar
            oynat(k, q, ad, 12 * (g(t, 0.3, kuk - 0.1) - g(t, kuk - 0.05, kuk + 0.08)), 0, 0)
        kukre(k, q, t, g(t, kuk - 0.05, kuk + 0.08) - g(t, yol - 0.15, yol + 0.1))
        kahkaha(k, q, t, g(t, vur + 0.35, vur + 0.55) - g(t, don - 0.25, don + 0.05))
        n = k.m["nobetci"]
        oynat(k, q, n, 6 * g(t, don, don + 0.3), 0, 110 * yanda(k, n) * (g(t, don, don + 0.35) - g(t, son - 0.45, son - 0.1)))
        return ort(k, q)
    k.m["yol"]["iz"] = iz((0, 0, 0, 0), (yol + 0.1, 0, 0, 0), (cev - 0.1, 1, 0, 0), (don, 1, 0, 0), (don + 0.3, 0.88, 0, 180), (son - 0.35, 0.1, 0, 180), (son, 0, 0, 0))
    return ornekle(p, son), son, vur, []


def darbe(guc=1.0):
    def f(k):
        P = k.P
        l = [
            (0, P(), YUMUSAK),
            (0.08, P(govde=(-0.04 * guc, 0, -0.02), kalca=(3 * guc, 0, -2), gogus=(6 * guc, 2, -5), kafa=(34, 10, 16)), CIK),
            (0.24, P(govde=(-0.06 * guc, 0, -0.05), kalca=(1, 0, -3), gogus=(-2, 3, -6), kafa=(22, 14, 24), silah=("+", (0, 0.06, 0.04), (0, 0.1, 0)), bos_el=("+", (0, 0.06, 0.04), (0, 0.1, 0))), YUMUSAK),
            (0.5, P(govde=(-0.01, 0, -0.07), kalca=(-4, 0, 0), bel=(-4, 0, 0), gogus=(-9, 0, 0), kafa=(12, -10, -8), silah=("+", (0, 0.14, 0.06), (0, 0.2, 0)), bos_el=("+", (0, 0.14, 0.06), (0, 0.2, 0))), YUMUSAK),
            (0.8, P(govde=(0.02, 0, -0.06), kalca=(-4, 0, 0), bel=(-3, 0, 0), gogus=(-8, 0, 0), kafa=(12, 0, 0), silah=("+", (0, 0.12, 0.05), (0, 0.2, 0)), bos_el=("+", (0, 0.12, 0.05), (0, 0.2, 0))), YUMUSAK),
            (1.2, P(), YUMUSAK),
        ]

        def p(t):
            q = dict(ara_poz(l, t))
            kendi_halinde(k, q, t, 6.0, g(t, 0, 0.08) - g(t, 0.95, 1.2))
            for i, ad in enumerate(k.m["baslar"]):
                oynat(k, q, ad, 12 * (g(t, 0, 0.09) - g(t, 0.12, 0.3)), 0, -16 * yanda(k, ad) * (g(t, 0.04, 0.16) - g(t, 0.25, 0.4)))
            kukre(k, q, t, g(t, 0.3, 0.42) - g(t, 0.85, 1.05))
            return q
        return ornekle(p, 1.2)
    return f


def olum(sira, ara=0.6):
    """sira: yan başların sönme sırası; ortadaki en son söner. ara: iki sönüş arası."""
    def f(k):
        P, h, n = k.P, k.hz, len(sira)
        bas = 0.55
        an = [bas + ara * i for i in range(n)]
        diz_an = an[-1] + max(ara, 0.45)
        dus = diz_an + 1.35
        diz = dict(ayakS=(-0.5 * h, 0.02, 0.1, 62), ayakB=(-0.5 * h, 0.02, 0.1, 62))
        yat = dict(govde=(0.32 * h, 0, -h + 0.02), kalca=(-82, 0, -4), bel=(-2, 0, -3), gogus=(-2, 0, -4),
                   ayakS=(-0.08, 0.05, 0.1, 40, 0, 1), ayakB=(-0.1, 0.03, 0.16, 40, 0, 1))
        yer = dict(silah=(0.3, 0.8, 0.45, 0.25, 0.95, 0.1), bos_el=(0.35, 0.65, 0.5, 0.4, 0.5, 0.6))
        sark = lambda c: dict(silah=(0.1, 0.32, -0.85, 0.2, 0.2, -0.95), bos_el=(0.12, 0.3 + 0.05 * c, -0.82, 0.3, 0.2, -0.9))  # noqa: E731
        l = [(0, P(), YUMUSAK),
             (0.1, P(govde=(-0.08, 0, -0.03), kalca=(6, 0, -4), bel=(5, 0, -3), gogus=(11, 3, -7), kafa=(18, 4, 8), silah=("+", (0.05, 0.1, 0.08), (0, 0.2, 0))), CIK)]
        for i, (t, ad) in enumerate(zip(an, sira)):  # her sönen baş gövdeyi kendi yanına çeker
            c, y = (i + 1) / n, yanda(k, ad) * k.s
            l.append((t + 0.22, P(govde=(-0.02, 0.05 * y, -0.05 - 0.15 * h * c), kalca=(-3 * c, 4 * y, 0), bel=(-5 * c, 4 * y, 3 * y), gogus=(-8 * c, 5 * y, 5 * y), kafa=(4, -4 * y, 10 * y),
                                  **sark(c), ayakS=(-0.04, 0.05, 0), ayakB=(0.06, 0.05, 0)), DAL))
            if ara > 0.4:
                l.append((t + ara * 0.8, P(govde=(-0.02, 0.02 * y, -0.03 - 0.13 * h * c), kalca=(-2 * c, 2 * y, 0), bel=(-3 * c, 2 * y, 0), gogus=(-3 * c, 2 * y, 0), kafa=(10, 0, 0),
                                           **sark(c), ayakS=(-0.04, 0.05, 0), ayakB=(0.06, 0.05, 0)), YUMUSAK))
        l += [
            (diz_an + 0.12, P(govde=(-0.02, 0, -0.5 * h), bel=(-5, 0, 0), gogus=(-12, 0, 0), kafa=(4, 0, 0), **sark(1), **diz), DAL),
            (diz_an + 0.24, P(govde=(-0.01, 0, -0.47 * h), kalca=(-2, 0, 0), bel=(-8, 0, 0), gogus=(-15, 0, 0), kafa=(6, 0, 0), **sark(1), **diz), CIK),
            (diz_an + 0.75, P(govde=(-0.03, 0, -0.49 * h), kalca=(4, 0, 0), bel=(3, 0, 0), gogus=(6, 0, 0), kafa=(24, 0, -6), **sark(1), **diz), YUMUSAK),  # son baş göğe bakar
            (diz_an + 1.0, P(govde=(-0.02, 0, -0.5 * h), kalca=(1, 0, 0), bel=(-2, 0, 0), gogus=(-4, 0, 0), kafa=(-30, 6, 0), **sark(1), **diz), DAL),
            (dus, P(**{**yat, "govde": (0.3 * h, 0, -h + 0.08), "kalca": (-76, 0, -3)}, kafa=(4, 0, -6), **yer), DAL),
            (dus + 0.12, P(**{**yat, "govde": (0.32 * h, 0, -h + 0.06), "kalca": (-79, 0, -4)}, kafa=(10, 0, -12), **yer), CIK),
            (dus + 0.3, P(**yat, kafa=(4, 0, -18), **yer), DAL),
        ]
        son = round(dus + 0.8, 2)

        def p(t):
            q = dict(ara_poz(l, min(t, dus + 0.3)))
            kendi_halinde(k, q, t, 6.0, g(t, 0, 0.15))
            for i, (ad, s) in enumerate(zip(sira, an)):
                w = g(t, s - 0.12, s) * (1 - g(t, s, s + 0.2))  # son bir irkilme, sonra düşer
                d = g(t, s, s + 0.26) + 0.18 * math.sin(max(t - s - 0.26, 0) * 11) * math.exp(-max(t - s - 0.26, 0) * 5) * (t > s + 0.26)
                kalan = (1 - g(t, dus - 0.15, dus + 0.05) * 0.7) * d
                oynat(k, q, ad, 20 * w - 50 * kalan + 14 * (g(t, 0, 0.1) - g(t, 0.15, 0.4)), (12 * yanda(k, ad)) * kalan, 8 * yanda(k, ad) * kalan)
                if t < s:  # sağ kalanlar sönen komşuya bakar
                    for s2, a2 in zip(an[:i], sira[:i]):
                        yon = 1 if k.isk.bas(a2 + "2")[1] > k.isk.bas(ad + "2")[1] else -1
                        oynat(k, q, ad, -8 * (g(t, s2 + 0.1, s2 + 0.25) - g(t, s2 + 0.45, s2 + 0.6)), 0, 26 * yon * (g(t, s2 + 0.1, s2 + 0.25) - g(t, s2 + 0.45, s2 + 0.6)))
            return ort(k, q)
        return ornekle(p, son), son, round(dus - 0.05, 2)
    return f


def _ek(**e):
    return dict(gerilme=1.0, kosu=yuru, kosu_sure=1.1, ek={"geri": (geri, 1.1)}, yol=dict(git=1.05, don=1.35, yaklas=0.5, donus="sirt"), **e)


EK = {
    1: dict(bekleme=dict(sure=6.0, canli=0.35, agir=1.2, hareket=bekleme), darbe=darbe(1.2), darbe_sure=1.2, olum=olum(["basB"], 0.7), baslar={"basB": -1}, uyuyan="basB", nobetci=None, kavga=[],
            surur=True, **_ek()),
    2: dict(bekleme=dict(sure=7.0, canli=0.25, agir=1.2, hareket=bekleme), darbe=darbe(0.8), darbe_sure=1.2, olum=olum(["basC", "basB"], 0.65), baslar={"basB": -1, "basC": 1}, uyuyan="basC", nobetci="basB",
            kavga=[("basB", "basC", 0.3, 0.55)], surur=True, **_ek()),
    3: dict(bekleme=dict(sure=8.0, canli=0.15, agir=1.0, hareket=bekleme), darbe=darbe(0.3), darbe_sure=1.2, olum=olum(["basA", "basF", "basB", "basE", "basC", "basD"], 0.3),
            baslar={"basA": -1, "basB": -1, "basC": -1, "basD": 1, "basE": 1, "basF": 1}, uyuyan="basF", nobetci="basA",
            kavga=[("basB", "basC", 0.12, 0.34), ("basE", "basD", 0.5, 0.74)], boynuz=(0.06, -0.61, 0.16), gerilme=0.5, serili=60, kosu=yuru, kosu_sure=1.1, yol=dict(yaklas=0.5),
            kor=dict(saldiri=[[0, 1], [0.6, 1.1], [1.1, 1.3], [1.25, 2.3], [1.75, 1.9], [2.6, 1.4], [3.9, 1.6], [4.05, 2.2], [4.6, 1.2], [5.2, 1]],
                     darbe=[[0, 1], [0.12, 1.6], [0.8, 1.2], [1.2, 1]], olum=[[0, 1], [0.55, 0.9], [2.3, 0.45], [3.4, 0.35], [3.9, 0]])),
}
SALDIRI = {1: isir(True), 2: isir(), 3: boynuz}
