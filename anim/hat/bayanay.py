"""Bayanay'ın hareketleri. Tarif (Murat onayı, 23 Ara 2026): ormanın ve avın sahibi; sabırlı, sessiz, ölçülü.

Avını izleyen vaşak gibi durur, kulakları sese döner. Yerinden ayrılmadan yayını acele etmeden gerer, nefesini tutup donar,
tek ok bırakır, okun gidişini izler. Darbede bağırmadan yana süzülüp çömelir, sonra doğrulur. Düşerken diz çöker, silahını
yere bırakır, elini toprağa koyar, yan yatıp kıvrılır.
Genç Bayanay yarım adım geri sekip hızlı gerer, oktan sonra başını eğip bakar. Bayanay Hatun alçalıp sokulur, mızrağıyla tek
kez dürter, yüzünü dönmeden geri çekilir. Ulu Bayanay Ana en ağırbaşlısıdır; büyük yayını uzun uzun gerer.
Yayın, kirişin ve okun kendisi yay.py'de.
"""
import math

import numpy as np

from cekirdek import CIK, DAL, YUMUSAK

NISAN = dict(kalca=(0, 0, -30), bel=(0, 0, -14))  # yan döner, yüzü rakipte
AN = {1: dict(al=0.42, tak=0.74, ger=1.0, birak=1.2), 3: dict(al=0.62, tak=1.15, ger=1.9, birak=2.5)}


def kulak(k, p, sol, sag):
    """Kulaklar: (yatma: eksi geriye yapışır, dönme: artı öne)."""
    for ad, y, (e, d) in (("kulakL", 1, sol), ("kulakR", -1, sag)):
        p[ad] = p[ad] + np.array([-e, -y * e * 0.4, -y * d])
    return p


def bekleme(k, p, t, f):
    """Gözünü rakipten ayırmaz; kulakları ayrı ayrı sese döner."""
    u = t / k.m["bekleme"]["sure"]
    g = lambda a, s: YUMUSAK(min(max((u - a) / s, 0), 1))  # noqa: E731
    sol = g(0.18, 0.03) - g(0.4, 0.04)
    sag = g(0.33, 0.03) - g(0.55, 0.04) + g(0.75, 0.02) - g(0.79, 0.02) + g(0.81, 0.02) - g(0.85, 0.03)
    kulak(k, p, (-10 * sol, -34 * sol), (-10 * sag, -34 * sag))
    p["kafa"] = p["kafa"] + np.array([0, 4 * (sol - sag), 0])
    p["bel"] = p["bel"] + [-2, 0, 0]


def yaya(p, k, son=0.0):
    return kulak(k, p, (6, 10), (6, 10))


def genc(k):
    P = lambda **a: yaya(k.P(**a), k)  # noqa: E731
    geri = dict(ayakS=(-0.1, 0.03, 0, 0), ayakB=(-0.24, 0.02, 0, 0, 0, 0, 30))
    dur = dict(govde=(-0.17, 0, -0.06), **NISAN, silah=(0.33, 0.88, 0.2, 0.1, 0.4, 0.9), **geri)
    return [
        (0, k.P(), YUMUSAK),
        (0.12, P(govde=(-0.02, 0, -0.1), kalca=(-3, 0, -8), gogus=(-4, 0, -6), kafa=(6, 0, 12), bos_el=(0.0, 0.35, 0.3, -0.3, 0, 0.9), ayakS=(0, 0, 0, 10), ayakB=(0, 0, 0, 10)), YUMUSAK),
        (0.26, P(govde=(-0.12, 0, 0.05), kalca=(3, 0, -20), bel=(2, 0, -8), gogus=(4, 0, -12), kafa=(0, 0, 38), silah=(0.45, 0.6, -0.1, 0.1, 0.3, 0.9),
                 bos_el=(-0.12, 0.38, 0.55, -0.5, -0.35, -0.6), ayakS=(-0.05, 0, 0.09, 14), ayakB=(-0.16, 0, 0.12, 20)), CIK),
        (0.42, P(govde=(-0.17, 0, -0.09), kalca=(0, 0, -28), bel=(0, 0, -12), gogus=(3, 0, -18), kafa=(0, 0, 56), silah=(0.38, 0.75, 0.05, 0.1, 0.4, 0.9),
                 bos_el=(-0.16, 0.36, 0.5, -0.5, -0.35, -0.7), **geri), YUMUSAK),
        (0.74, P(**dur, gogus=(1, 0, -22), kafa=(0, 0, 64), bos_el=(0.5, 0.5, 0.15, 0.9, -0.4, 0)), YUMUSAK),
        (1.0, P(**{**dur, "govde": (-0.19, 0, -0.08)}, gogus=(3, 0, -27), kafa=(-2, 4, 70), bos_el=(0.1, 0.6, 0.15, 0.9, -0.4, 0)), YUMUSAK),
        (1.2, P(**{**dur, "govde": (-0.195, 0, -0.085)}, gogus=(4, 0, -28), kafa=(-2, 5, 71), bos_el=(0.05, 0.6, 0.15, 0.9, -0.4, 0)), YUMUSAK),
        (1.28, P(**{**dur, "govde": (-0.16, 0, -0.06)}, gogus=(1, 0, -28), kafa=(0, 3, 70), bos_el=(-0.3, 0.85, 0.15, -0.3, 0.8, 0.4)), CIK),
        (1.6, P(**{**dur, "govde": (-0.15, 0, -0.05), "silah": (0.4, 0.7, -0.15, 0.3, 0.45, 0.85)}, gogus=(-2, 0, -22), kafa=(2, 0, 62), bos_el=(-0.2, 0.6, -0.4, -0.1, 0.6, -0.6)), YUMUSAK),
        # başını eğip merakla okun ardından bakar
        (1.95, P(govde=(-0.13, 0, -0.05), kalca=(-3, 0, -18), bel=(-3, 0, -8), gogus=(-7, 0, -10), kafa=(3, 26, 32), silah=(0.5, 0.45, -0.45, 0.35, 0.3, 0.9), **geri), YUMUSAK),
        (2.25, P(govde=(-0.13, 0, -0.05), kalca=(-3, 0, -18), bel=(-3, 0, -8), gogus=(-7, 0, -10), kafa=(3, 26, 32), silah=(0.5, 0.45, -0.45, 0.35, 0.3, 0.9), **geri), YUMUSAK),
        (2.5, P(govde=(-0.05, 0, -0.02), kalca=(0, 0, -6), ayakS=(-0.05, 0, 0, 0), ayakB=(-0.1, 0, 0.07, 12)), YUMUSAK),
        (2.75, k.P(), YUMUSAK),
    ], 2.75, 1.2, []


def ulu(k):
    P = lambda **a: yaya(k.P(**a), k)  # noqa: E731
    ayak = dict(ayakS=(0.06, 0.04, 0), ayakB=(-0.16, 0.06, 0, 0, 0, 0, 35))
    dur = dict(govde=(-0.05, 0, -0.06), **NISAN, silah=(0.33, 0.86, 0.3, 0.1, 0.4, 0.9), **ayak)
    return [
        (0, k.P(), YUMUSAK),
        (0.36, P(govde=(-0.03, 0, -0.03), kalca=(1, 0, -14), bel=(1, 0, -6), gogus=(3, 0, -10), kafa=(0, 0, 28), silah=(0.4, 0.6, -0.2, 0.05, 0.3, 0.95),
                 bos_el=(-0.05, 0.4, 0.45, -0.4, -0.3, 0.3), ayakS=(0.03, 0.02, 0, 0), ayakB=(-0.1, 0.04, 0.05, 10, 0, 0, 20)), YUMUSAK),
        (0.62, P(govde=(-0.05, 0, -0.05), kalca=(1, 0, -24), bel=(1, 0, -10), gogus=(5, 0, -14), kafa=(-2, 0, 46), silah=(0.4, 0.65, -0.1, 0.05, 0.35, 0.95),
                 bos_el=(-0.16, 0.36, 0.5, -0.5, -0.35, -0.7), **ayak), YUMUSAK),
        (1.15, P(**dur, gogus=(1, 0, -22), kafa=(0, 0, 64), bos_el=(0.5, 0.5, 0.2, 0.9, -0.4, 0)), YUMUSAK),
        (1.9, P(**{**dur, "govde": (-0.08, 0, -0.08)}, gogus=(5, 0, -28), kafa=(-3, 3, 72), bos_el=(0.05, 0.6, 0.2, 0.9, -0.4, 0)), YUMUSAK),
        (2.5, P(**{**dur, "govde": (-0.085, 0, -0.085)}, gogus=(6, 0, -28), kafa=(-3, 3, 72), bos_el=(0.05, 0.6, 0.2, 0.9, -0.4, 0)), YUMUSAK),
        (2.6, P(**{**dur, "govde": (-0.02, 0, -0.05)}, gogus=(0, 0, -30), kafa=(1, 2, 72), bos_el=(-0.35, 0.85, 0.2, -0.4, 0.8, 0.4), pelerin=(-16, 0, 0)), CIK),
        (3.0, P(**{**dur, "govde": (-0.03, 0, -0.05)}, gogus=(1, 0, -28), kafa=(1, 0, 70), bos_el=(-0.3, 0.75, -0.1, -0.3, 0.8, 0.0)), YUMUSAK),
        # yayını indirir, okun gidişini izler
        (3.45, P(govde=(-0.03, 0, -0.03), kalca=(0, 0, -16), bel=(0, 0, -7), gogus=(-1, 0, -10), kafa=(1, 0, 33), silah=(0.35, 0.6, -0.55, 0.05, 0.25, 0.97), **ayak), YUMUSAK),
        (3.75, P(govde=(-0.02, 0, -0.02), kalca=(0, 0, -8), gogus=(0, 0, -5), kafa=(0, 0, 13), ayakS=(0.03, 0.02, 0.02, 6), ayakB=(-0.07, 0.02, 0.04, 8, 0, 0, 15)), YUMUSAK),
        (4.1, k.P(), YUMUSAK),
    ], 4.1, 2.5, []


# ---------------------------------------------------------------- Bayanay Hatun: mızrak

PELERIN = (0, 0, -40)
ALCAK = dict(silah=(-0.05, 0.45, -0.42, 0.97, -0.12, 0.12), bos_el=(0.5, 0.3, -0.45, 0.7, 0.1, -0.3))


def sokul(k, t, sure, geri=False):
    """Vaşak gibi alçalıp sessizce yürür; başı hiç inip kalkmaz."""
    f = (2 if geri else -2) * math.pi * t / sure
    a = 0.26

    def ayak(u):
        kalk = max(0, math.sin(u) if not geri else -math.sin(u))
        return (a * math.cos(u), -0.03, 0.11 * kalk, 22 * kalk)
    c, s = math.cos(f), math.sin(f)
    p = k.P(govde=(0.04, 0, -0.2), kalca=(-12, 2 * s, 7 * c), bel=(-9, 0, -5 * c), gogus=(-11, -2 * s, -7 * c), kafa=(28, 0, 5 * c),
            ayakS=ayak(f + math.pi), ayakB=ayak(f), **ALCAK)
    k.dalga(p, t, sure, 1.3)
    return kulak(k, p, (8, 12), (8, 12))


def durt(k):
    P = lambda **a: kulak(k, k.P(**a), (-22, 0), (-22, 0))  # noqa: E731
    cok = dict(govde=(0.04, 0, -0.2), kalca=(-12, 0, 7), bel=(-9, 0, -5), gogus=(-11, 0, -7), kafa=(28, 0, 5))
    hedef = dict(govde=(0.34, 0, -0.24), kalca=(-14, 0, -12), bel=(-8, 0, -9), gogus=(-9, 0, -16), kafa=(24, 0, 34), ayakB=(0.5, 0, 0), ayakS=(-0.06, 0, 0.03, 30),
                 bos_el=(-0.3, 0.6, -0.4, -0.5, 0.5, -0.3))
    return [
        (0, P(**cok, **ALCAK, ayakS=(-0.1, 0, 0), ayakB=(0.12, 0, 0)), YUMUSAK),
        (0.34, P(govde=(-0.08, 0, -0.27), kalca=(-10, 0, 12), bel=(-8, 0, 8), gogus=(-12, 0, 14), kafa=(28, 0, -32), silah=(-0.42, 0.5, -0.25, 0.88, -0.42, 0.22),
                 bos_el=(0.7, 0.05, -0.2, 0.9, -0.2, 0.1), ayakS=(-0.14, 0, 0), ayakB=(0.14, 0, 0)), YUMUSAK),
        (0.56, P(govde=(-0.09, 0, -0.28), kalca=(-10, 0, 13), bel=(-8, 0, 9), gogus=(-12, 0, 15), kafa=(28, 0, -35), silah=(-0.45, 0.5, -0.25, 0.87, -0.44, 0.22),
                 bos_el=(0.7, 0.05, -0.2, 0.9, -0.2, 0.1), ayakS=(-0.14, 0, 0), ayakB=(0.14, 0, 0)), YUMUSAK),
        (0.68, P(**hedef, silah=(0.8, 0.45, 0.2, 0.78, 0.55, 0.3)), DAL),
        (0.84, P(**{**hedef, "govde": (0.36, 0, -0.25)}, silah=(0.81, 0.45, 0.18, 0.78, 0.55, 0.29)), CIK),
        (1.1, P(govde=(0.14, 0, -0.2), kalca=(-10, 0, 0), bel=(-7, 0, 0), gogus=(-9, 0, 0), kafa=(24, 0, 0), silah=(0.15, 0.42, -0.2, 0.98, -0.1, 0.14),
                bos_el=(0.4, 0.3, -0.4, 0.7, 0.1, -0.2), ayakB=(0.4, 0, 0), ayakS=(-0.05, 0, 0)), YUMUSAK),
        (1.4, P(**cok, **ALCAK, ayakS=(-0.1, 0, 0), ayakB=(0.12, 0, 0.03, 8)), YUMUSAK),
    ], 1.4, 0.68, []


def darbe(g=1.0):
    def f(k):
        """Vaşak gibi: irkilir, yana süzülüp çömelir, kulaklarını yatırır, gözü rakipte, sonra doğrulur."""
        P = k.P
        yap = lambda p, e: kulak(k, p, (-e, -10), (-e, -10))  # noqa: E731
        asa = "dayak" in k.m
        el = lambda x, z, y: dict(silah=("+", (x, 0.02, z), y)) if not asa else dict(silah=("dik", 0.05, 0.28, 0.25, -0.1, 1.0))  # noqa: E731
        a = dict(ayakS=(-0.05, -0.1, 0), ayakB=(-0.16, 0.2, 0))
        com = dict(govde=(-0.1 * g, -0.15 * g, -0.24 * g), kalca=(-12, 8, 6), bel=(-10, 4, 4), gogus=(-10, 2, 5), kafa=(28, -8, -14), bos_el=(0.35, 0.3, -0.75, 0.5, 0.1, -0.8), **a)
        return [
            (0, P(), YUMUSAK),
            (0.08, yap(P(govde=(-0.04, -0.02, -0.03), kalca=(3, 0, -3), bel=(4, 2, -3), gogus=(7, 4, -6), kafa=(-2, 4, 4), **el(0.03, 0.03, (0.05, 0, 0))), 45), CIK),
            (0.34, yap(P(**com, **el(0.05, 0.1, (0.1, 0, 0.1))), 60), YUMUSAK),
            (0.68, yap(P(**{**com, "govde": (-0.1 * g, -0.155 * g, -0.25 * g)}, **el(0.05, 0.1, (0.1, 0, 0.1))), 55), YUMUSAK),
            (0.98, yap(P(govde=(-0.05, -0.07, -0.06), kalca=(-3, 3, 2), bel=(-2, 0, 0), gogus=(-3, 0, 0), kafa=(8, 0, -2), ayakS=(-0.02, -0.04, 0.05, 8), ayakB=(-0.1, 0.1, 0)), 15), YUMUSAK),
            (1.25, P(), YUMUSAK),
        ]
    return f


def olum(agir=1.0):
    def f(k):
        P, h = k.P, k.hz
        yap = lambda p, e: kulak(k, p, (-e, -8), (-e, -8))  # noqa: E731
        asa = "dayak" in k.m
        diz = dict(ayakS=(-0.5 * h, 0.02, 0.1, 62), ayakB=(-0.5 * h, 0.02, 0.1, 62))
        uzat = (0.55, 0.12, -0.7, 0.9, -0.1, -0.1) if asa else (0.45, 0.5, -0.7, 0.4, 0.8, 0.15)
        yat = dict(govde=(-0.02, -0.4 * h, -h + 0.03), kalca=(4, -84, -10))
        kiv = dict(bel=(-14, 4, 0), gogus=(-20, 2, 0), ayakS=(0.3, -0.12, 0.3, 0, 40, 1), ayakB=(0.2, -0.24, 0.22, 0, 40, 1),
                   silah=(0.55, -0.1, -0.35, 0.5, -0.5, 0.5), bos_el=(0.5, -0.1, 0.1, 0.2, -0.6, 0.7))
        if "pelerin" in k.m["zincir"]:  # pelerin sırtından yere sarkar
            kiv["pelerin"] = PELERIN
        l = [
            (0, P(), YUMUSAK),
            (0.1, yap(P(govde=(-0.05, 0, -0.03), kalca=(4, 0, -3), bel=(5, 0, -3), gogus=(9, 3, -6), kafa=(4, 4, 4)), 40), CIK),
            (0.5, yap(P(govde=(-0.02, 0.02, -0.1), kalca=(-3, 2, 0), bel=(-6, 0, 0), gogus=(-10, 0, 0), kafa=(-6, 4, 0), bos_el=(0.4, -0.25, -0.35, 0.1, -0.9, 0.2)), 30), YUMUSAK),
            (1.0, yap(P(govde=(-0.02, 0, -0.5 * h), kalca=(0, 0, 0), bel=(-4, 0, 0), gogus=(-9, 0, 0), kafa=(4, 0, 0), bos_el=(0.45, -0.1, -0.55, 0.4, -0.5, -0.5), **diz,
                        **(dict(silah=(0.4, 0.4, 0.1, 0.35, 0.05, 1)) if asa else {})), 25), YUMUSAK),
            # silahını önüne, yere bırakır
            (1.55, yap(P(govde=(0.04, 0, -0.5 * h), kalca=(-18, 0, 0), bel=(-18, 0, 0), gogus=(-22, 0, 0), kafa=(10, 0, 0), silah=uzat, bos_el=(0.5, 0.1, -0.75, 0.6, -0.1, -0.7), **diz), 20), YUMUSAK),
            # elini toprağa koyar, başını eğer
            (2.0, yap(P(govde=(0.06, 0, -0.5 * h), kalca=(-20, 0, 0), bel=(-20, 0, 0), gogus=(-24, 0, 0), kafa=(-16, 0, 0), silah=(0.45, 0.2, -0.85, 0.7, 0, -0.6), bos_el=(0.45, 0.15, -0.85, 0.7, 0, -0.6), **diz), 20), YUMUSAK),
            (2.4, yap(P(govde=(0.06, 0, -0.5 * h), kalca=(-20, -2, 0), bel=(-20, 0, 0), gogus=(-24, 0, 0), kafa=(-18, 0, 0), silah=(0.45, 0.2, -0.85, 0.7, 0, -0.6), bos_el=(0.45, 0.15, -0.85, 0.7, 0, -0.6), **diz), 20), YUMUSAK),
            (3.0, yap(P(**{**yat, "govde": (0.0, -0.36 * h, -h + 0.08)}, **{**kiv, "ayakS": (0.1, -0.1, 0.12, 0, 40, 1), "ayakB": (0.05, -0.2, 0.08, 0, 40, 1)}, kafa=(-8, 8, 0)), 15), YUMUSAK),
            (3.7, yap(P(**yat, **kiv, kafa=(-18, -8, 0)), 10), YUMUSAK),
            (4.2, None, YUMUSAK),
        ]
        return [(round(t * agir, 3), p, e) for t, p, e in l], round(4.2 * agir, 2), round(2.8 * agir, 2)
    return f


EK = {
    1: dict(bekleme=dict(sure=6.0, canli=0, agir=0.7, hareket=bekleme), darbe=darbe(), darbe_sure=1.25, olum=olum(0.95), birak=(("yayust", "yayalt", "kiris"), 1.52, 0.0, 0.16, 0.05, 0.1)),
    2: dict(bekleme=dict(sure=6.4, canli=0, agir=0.5, hareket=bekleme), darbe=darbe(), darbe_sure=1.25, olum=olum(), birak=(("sap", "uc"), 1.6, 0.0, 0.16, 0.05, 0.1),
            kosu=sokul, kosu_sure=0.85, ek={"geri": (lambda k, t, sure: sokul(k, t, sure, True), 0.85)}, yol=dict(git=0.95, don=1.0, yaklas=0.3, donus="geri")),
    3: dict(bekleme=dict(sure=7.0, canli=0, agir=0.35, hareket=bekleme), darbe=darbe(0.75), darbe_sure=1.25, olum=olum(1.1), birak=(("yayust", "yayalt", "kiris"), 1.76, 0.0, 0.16, 0.05, 0.1)),
}
SALDIRI = {1: genc, 2: durt, 3: ulu}
