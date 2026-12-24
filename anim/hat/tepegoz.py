"""Tepegöz'ün hareketleri. Tarif (Murat onayı, 23 Ara 2026): Oğuz'u haraca bağlamış tembel, obur, korkusuz dev.

Koşmaz, yeri sarsan adımlarla yürür. Sopasını acele etmeden kaldırıp tek darbeyle indirir, sonra rakibe sırtını dönüp
sopasını sürüyerek yerine gider. Yüzüğü onu korur: darbede yalnız gözünü saklar, omuz silker. Ölürken sopası elinden
kayar, iki eliyle gözünü kapatıp kör gibi sendeler, dizüstü çöker, yüzüstü devrilir.
Peri Oğlu sakardır, sopası onu savurur. Demir Dev hiç gerilemez, sopasını yandan geniş savurur.
"""
import math

import numpy as np

from cekirdek import CIK, DAL, YUMUSAK

SURU = (-0.42, 0.22, -0.82, -0.75, 0.15, -0.6)  # sopa arkadan sürünür


def goz(k, yan=0.0):
    """Elin tek gözü örttüğü yer (omuza göre). yan: gözden dışa kayma."""
    x, y, z = k.m["goz_el"]
    return (x, y + yan, z, 0.0, -0.75, 0.65)


def bekleme(k, p, t, f):
    """Karnını kaşır; sonra öne eğilip tek gözüyle rakibini tepeden tırnağa süzer."""
    u = t / k.m["bekleme"]["sure"]
    g = lambda a, s: YUMUSAK(min(max((u - a) / s, 0), 1))  # noqa: E731
    b = k.m["bekleme"]
    kasi = (g(0.08, 0.08) - g(0.36, 0.08)) * b.get("kasi", 1)
    suz = g(0.5, 0.1) - g(0.86, 0.12)
    el = "tut_" + ("R" if k.s > 0 else "L")
    ov = 0.05 * math.sin(2 * math.pi * 10 * u)
    p[el] = p[el] + (k.el(-k.s, (0.42, -0.34 + ov, -0.6 + 0.6 * ov, 0.25, -0.95, -0.1)) - p[el]) * kasi
    bak = math.sin(2 * math.pi * min(max((u - 0.6) / 0.26, 0), 1))
    p["bel"] = p["bel"] + [-7 * suz + 2 * kasi, 0, 0]
    p["gogus"] = p["gogus"] + [-9 * suz + 2 * kasi, 0, 3 * bak * suz]
    p["kafa"] = p["kafa"] + [7 * suz - 5 * kasi + 7 * bak * suz, 7 * suz, 3 * bak * suz]


def adim(k, t, sure, **poz):
    """Ağır yürüyüş: her adımda gövde yere basan ayağın üstüne yıkılır."""
    f = -2 * math.pi * t / sure
    a = k.m.get("adim", 0.27)

    def ayak(u):
        kalk = max(0, math.sin(u))
        return (a * math.cos(u), 0, 0.4 * a * kalk, 26 * kalk + 8 * max(0, -math.cos(u)), 0, 0)
    c, s = math.cos(f), math.sin(f)
    bas = abs(s) ** 0.6
    p = k.P(**{**dict(
        govde=(0.02, 0.05 * s, -0.075 + 0.045 * bas), kalca=(-2, 5 * s, 7 * c), bel=(-3, -3 * s, -6 * c), gogus=(-4 - 2 * (1 - bas), -4 * s, -8 * c),
        kafa=(7 + 3 * (1 - bas), 0, 6 * c), silah=("+", (0.06 * c, 0.02, 0.03 * bas), (0, 0, 0.05 * bas)),
        bos_el=("+", (-0.16 * c, 0.06, 0.04), (0, 0, 0.05)), ayakS=ayak(f + math.pi), ayakB=ayak(f)), **poz})
    k.dalga(p, t, sure, 1.2)
    return p


def yuru(k, t, sure):
    return adim(k, t, sure)


def geri(k, t, sure):
    """Dönüş: sırtı rakipte, sopası peşinde sürünür."""
    s = math.sin(4 * math.pi * t / sure)
    x = list(SURU)
    x[2] += 0.02 * s
    return adim(k, t, sure, silah=tuple(x))


def tepeden(sakar=0.0):
    def f(k):
        P, r = k.P, sakar
        kaldir = dict(ayakB=(0.12, 0, 0.16, -10))
        vur = dict(ayakB=(0.36, 0, 0), ayakS=(0, 0, 0.02, 14))
        l = [
            (0, P(), YUMUSAK),
            (0.42, P(govde=(-0.08, 0.04, -0.09), kalca=(3, 3, 14), bel=(3, 2, 9), gogus=(5, 3, 15), kafa=(-2, 0, -28),
                     silah=(-0.45, 0.55, 0.1, -0.6, 0.4, 0.3), bos_el=(0.5, 0.1, -0.3, 0.8, 0, 0.1)), YUMUSAK),
            (0.86, P(govde=(-0.07 - 0.1 * r, 0.03, 0.02), kalca=(8 + 6 * r, 4 * r, 16), bel=(8 + 5 * r, 0, 10), gogus=(13 + 5 * r, 4 * r, 13), kafa=(-9, 0, -28),
                     silah=(-0.15 - 0.1 * r, 0.4, 0.85, -0.8, 0.15, 0.45 - 0.7 * r), bos_el=(0.5, 0.2 + 0.4 * r, 0.25, 0.8, 0.2, 0.5), **kaldir), YUMUSAK),
        ]
        t = 0.86
        if r:  # sopanın ağırlığı geriye çeker, tek ayak üstünde boş eliyle denge arar
            l += [
                (1.02, P(govde=(-0.2, -0.05, 0.0), kalca=(16, -6, 14), bel=(9, -4, 8), gogus=(12, -5, 10), kafa=(-20, 4, -20),
                         silah=(-0.35, 0.45, 0.75, -0.8, 0.2, -0.5), bos_el=(0.3, 0.85, 0.35, 0.3, 0.8, 0.5), ayakB=(0.3, 0.05, 0.3, -20), ayakS=(-0.05, 0, 0, 0)), YUMUSAK),
                (1.18, P(govde=(-0.12, 0.05, 0.02), kalca=(12, 6, 14), bel=(8, 4, 8), gogus=(12, 6, 10), kafa=(-16, -4, -20),
                         silah=(-0.25, 0.4, 0.82, -0.8, 0.1, -0.1), bos_el=(0.6, 0.6, 0.1, 0.6, 0.6, -0.2), ayakB=(0.34, 0, 0.24, -14), ayakS=(-0.05, 0, 0, 0)), YUMUSAK),
            ]
            t = 1.18
        else:
            l.append((1.02, P(govde=(-0.06, 0.03, 0.03), kalca=(9, 0, 17), bel=(9, 0, 10), gogus=(15, 0, 13), kafa=(-10, 0, -28),
                              silah=(-0.18, 0.38, 0.88, -0.85, 0.12, 0.35), bos_el=(0.55, 0.15, 0.3, 0.8, 0, 0.5), ayakB=(0.17, 0, 0.17, -10)), YUMUSAK))
            t = 1.02
        v = t + 0.17
        l += [
            (v, P(govde=(0.26, 0, -0.19), kalca=(-15, 0, -8), bel=(-14, 0, -7), gogus=(-22, 0, -8), kafa=(20, 0, 6),
                  silah=(0.88, 0.0, -0.08, 0.9, -0.05, -0.4), bos_el=(-0.3, 0.45, -0.3, 0.1, 0.5, -0.5), **vur), DAL),
            (v + 0.07, P(govde=(0.29, 0, -0.26), kalca=(-19, 0, -12), bel=(-17, 0, -9), gogus=(-27, 0, -10), kafa=(26, 0, 8),
                         silah=(0.8, -0.05, -0.34, 0.85, -0.1, -0.5), bos_el=(-0.4, 0.5, -0.2, 0, 0.6, -0.4), **vur), CIK),
        ]
        if r:  # hızını alamaz, peşinden bir adım sürüklenir
            l += [
                (v + 0.3, P(govde=(0.42, 0.06, -0.24), kalca=(-20, 8, -10), bel=(-12, 5, -6), gogus=(-18, 6, -8), kafa=(20, 0, 8),
                            silah=(0.7, 0.1, -0.5, 0.8, 0.1, -0.5), bos_el=(0.2, 0.9, 0.2, 0.3, 0.8, 0.3), ayakB=(0.36, 0, 0), ayakS=(0.4, 0.04, 0.12, 20)), YUMUSAK),
                (v + 0.46, P(govde=(0.42, -0.02, -0.2), kalca=(-12, -4, -6), bel=(-6, -2, -4), gogus=(-10, -3, -4), kafa=(14, 0, 4),
                             silah=(0.6, 0.15, -0.6, 0.7, 0.1, -0.6), bos_el=(0.1, 0.7, -0.1, 0.3, 0.8, 0.0), ayakB=(0.36, 0, 0), ayakS=(0.5, 0.04, 0)), YUMUSAK),
            ]
            v2 = v + 0.46
        else:  # sopasına yüklenip soluklanır
            l.append((v + 0.4, P(govde=(0.24, 0, -0.2), kalca=(-14, 0, -10), bel=(-13, 0, -8), gogus=(-19, 0, -8), kafa=(24, 0, 8),
                                 silah=(0.8, -0.05, -0.3, 0.88, -0.1, -0.5), bos_el=(-0.2, 0.4, -0.4, 0, 0.5, -0.6), **vur), YUMUSAK))
            v2 = v + 0.4
        x = 0.3 if r else 0.0
        l += [
            (v2 + 0.4, P(govde=(0.14 + x * 0.5, 0, -0.1), kalca=(-4, 0, 2), bel=(-4, 0, 2), gogus=(-6, 0, 6), kafa=(8, 0, 0),
                         silah=(0.3, 0.3, -0.8, 0.4, 0.2, -0.8), ayakB=(0.36, 0, 0), ayakS=(x, 0, 0.06 if r else 0, 12)), YUMUSAK),
            (v2 + 0.8, P(govde=(0.02, 0, -0.04), gogus=(-3, 0, 8), kafa=(4, 0, -6), silah=SURU, ayakB=(0.02, 0, 0)), YUMUSAK),
        ]
        return l, round(v2 + 0.8, 2), round(v + 0.03, 2), []
    return f


def yandan(k):
    """Demir Dev: topuzunu arkasına alır, belinden dönerek önündeki her şeyi biçer."""
    P = k.P
    ac = dict(ayakS=(-0.12, 0.08, 0), ayakB=(0.24, 0.06, 0))
    return [
        (0, P(), YUMUSAK),
        (0.5, P(govde=(-0.05, 0.08, -0.1), kalca=(0, 4, 20), bel=(2, 2, 16), gogus=(2, 4, 24), kafa=(0, 0, -46),
                silah=(-0.5, 0.75, -0.15, -0.8, 0.5, 0.15), bos_el=(0.5, 0.0, -0.25, 0.9, -0.2, 0.1), ayakS=(-0.12, 0.08, 0), ayakB=(0.18, 0.06, 0.08, -8)), YUMUSAK),
        (0.92, P(govde=(-0.08, 0.1, -0.13), kalca=(0, 5, 26), bel=(2, 3, 19), gogus=(3, 5, 29), kafa=(0, 0, -56),
                 silah=(-0.6, 0.72, -0.05, -0.9, 0.35, 0.3), bos_el=(0.55, -0.05, -0.2, 0.9, -0.2, 0.1), **ac), YUMUSAK),
        (1.08, P(govde=(0.1, 0.0, -0.17), kalca=(-4, 0, -2), bel=(-4, 0, 0), gogus=(-6, 0, 2), kafa=(4, 0, 0),
                 silah=(0.45, 0.8, -0.2, 0.5, 0.85, -0.05), bos_el=(0.1, 0.5, -0.4, 0.4, 0.6, -0.3), **ac), DAL),
        (1.16, P(govde=(0.2, -0.06, -0.18), kalca=(-7, -3, -20), bel=(-6, -2, -14), gogus=(-10, -3, -18), kafa=(8, 0, 30),
                 silah=(0.9, 0.25, -0.22, 0.95, -0.1, -0.05), bos_el=(-0.3, 0.6, -0.4, -0.1, 0.7, -0.4), ayakS=(-0.1, 0.08, 0.02, 20), ayakB=(0.24, 0.06, 0)), CIK),
        (1.34, P(govde=(0.2, -0.1, -0.17), kalca=(-6, -5, -34), bel=(-5, -3, -20), gogus=(-8, -4, -26), kafa=(6, 0, 50),
                 silah=(0.55, -0.55, -0.15, 0.3, -0.95, 0.1), bos_el=(-0.45, 0.6, -0.35, -0.3, 0.7, -0.3), ayakS=(-0.08, 0.08, 0.03, 30), ayakB=(0.24, 0.06, 0)), CIK),
        (1.6, P(govde=(0.18, -0.09, -0.14), kalca=(-5, -4, -32), bel=(-4, -3, -18), gogus=(-7, -4, -22), kafa=(5, 0, 46),
                silah=(0.5, -0.5, -0.25, 0.3, -0.9, -0.1), bos_el=(-0.35, 0.5, -0.5, -0.2, 0.6, -0.5), ayakS=(-0.08, 0.08, 0.02, 24), ayakB=(0.24, 0.06, 0)), YUMUSAK),
        (2.05, P(govde=(0.08, 0, -0.08), kalca=(-2, 0, -6), bel=(-2, 0, -4), gogus=(-4, 0, -2), kafa=(4, 0, 6),
                 silah=(0.25, 0.3, -0.85, 0.4, 0.3, -0.8), ayakS=(-0.04, 0.03, 0), ayakB=(0.2, 0.03, 0.05, 8)), YUMUSAK),
        (2.4, P(govde=(0.02, 0, -0.04), gogus=(-3, 0, 8), kafa=(4, 0, -6), silah=SURU), YUMUSAK),
    ], 2.4, 1.14, []


def darbe(g=1.0):
    def f(k):
        """Kıpırdamaz sayılır: gözünü saklar, vurulan yerine bakar, omuz silker."""
        P = k.P
        return [
            (0, P(), YUMUSAK),
            (0.08, P(govde=(-0.035 * g, 0, -0.02), kalca=(2 * g, 0, -2), gogus=(5 * g, 2, -6), kafa=(-6, 6, 6), bos_el=(0.5, -0.1, 0.0, 0.3, -0.5, 0.8)), CIK),
            (0.2, P(govde=(-0.05 * g, 0, -0.05), kalca=(1, 0, -3), gogus=(-3, 3, -8), kafa=(-14, 8, 6), bos_el=goz(k)), CIK),
            (0.42, P(govde=(-0.045 * g, 0, -0.05), gogus=(-4, 3, -7), kafa=(-14, 8, 5), bos_el=goz(k)), YUMUSAK),
            (0.62, P(govde=(-0.02 * g, 0, -0.02), gogus=(-2, 0, 2), kafa=(-24, 4, 10), bos_el=(0.45, 0.25, -0.35, 0.8, 0.3, 0.1)), YUMUSAK),
            (0.8, P(govde=(0, 0, 0.012), gogus=(5, 0, 3), kafa=(2, 10, 0), silah=("+", (0, 0.03, 0.1)), bos_el=(0.4, 0.55, -0.35, 0.7, 0.6, 0.3)), YUMUSAK),
            (1.1, P(), YUMUSAK),
        ]
    return f


def olum(agir=1.0):
    def f(k):
        P, h, a = k.P, k.hz, agir
        el = dict(silah=goz(k), bos_el=goz(k, 0.04))
        diz = dict(ayakS=(-0.5 * h, 0.02, 0.1, 62), ayakB=(-0.5 * h, 0.02, 0.1, 62))
        yat = dict(govde=(0.32 * h, 0, -h + 0.02), kalca=(-82, 0, -4), bel=(-2, 0, -3), gogus=(-2, 0, -4),
                   ayakS=(-0.08, 0.05, 0.1, 40, 0, 1), ayakB=(-0.1, 0.03, 0.16, 40, 0, 1))
        son = dict(silah=(0.1, 0.42, 0.72, 0.1, -0.5, 0.8), bos_el=(0.1, 0.42, 0.72, 0.1, -0.5, 0.8))
        l = [
            (0, P(), YUMUSAK),
            (0.1, P(govde=(-0.08, 0, -0.03), kalca=(6, 0, -5), bel=(6, 0, -4), gogus=(12, 4, -8), kafa=(18, 4, 8),
                    silah=(0.2, 0.55, -0.6, 0.5, 0.3, -0.7), bos_el=(0.5, 0.1, 0.1, 0.2, -0.4, 0.8)), CIK),
            (0.36, P(govde=(-0.1, 0, -0.06), kalca=(3, 0, 0), bel=(2, 0, 0), gogus=(4, 0, 0), kafa=(10, 0, 0), silah=(0.45, 0.1, -0.05, 0.3, -0.5, 0.6), bos_el=goz(k)), YUMUSAK),
            # kör gibi sendeler
            (0.7, P(govde=(-0.16, -0.1, -0.07), kalca=(4, -7, -10), bel=(2, -5, -6), gogus=(-4, -6, -10), kafa=(-8, -8, -10), **el,
                    ayakS=(-0.1, 0, 0.1, 16), ayakB=(-0.05, 0.12, 0)), YUMUSAK),
            (1.08, P(govde=(-0.02, 0.12, -0.07), kalca=(-3, 8, 12), bel=(-3, 6, 7), gogus=(-9, 7, 12), kafa=(-4, 8, 14), **el,
                     ayakS=(0.02, 0.14, 0), ayakB=(0.04, 0.12, 0.1, 16)), YUMUSAK),
            (1.4, P(govde=(-0.02, 0, -0.1), kalca=(-2, -2, 0), bel=(-6, 0, 0), gogus=(-12, 0, 0), kafa=(-10, 0, -6), **el,
                    ayakS=(0.02, 0.1, 0), ayakB=(0.1, 0.08, 0)), YUMUSAK),
            (1.72, P(govde=(-0.02, 0, -0.5 * h), kalca=(0, 0, 0), bel=(-6, 0, 0), gogus=(-14, 0, 0), kafa=(-14, 0, 0), **el, **diz), DAL),
            (1.82, P(govde=(-0.01, 0, -0.47 * h), kalca=(-2, 0, 0), bel=(-9, 0, 0), gogus=(-19, 0, 0), kafa=(-18, 0, 0), **el, **diz), CIK),
            (2.3, P(govde=(-0.03, 0, -0.49 * h), kalca=(5, 0, 0), bel=(3, 0, 0), gogus=(5, 0, 0), kafa=(12, 0, 0), **el, **diz), YUMUSAK),
            (2.72, P(**{**yat, "govde": (0.3 * h, 0, -h + 0.08), "kalca": (-76, 0, -3)}, kafa=(16, 0, 0), **son), DAL),
            (2.84, P(**{**yat, "govde": (0.32 * h, 0, -h + 0.06), "kalca": (-79, 0, -4)}, kafa=(6, 0, -8), **son), CIK),
            (3.02, P(**yat, kafa=(4, 0, -16), **son), DAL),
            (3.5, None, YUMUSAK),
        ]
        return [(round(t * a, 3), p, e) for t, p, e in l], round(3.5 * a, 2), round(2.66 * a, 2)
    return f


def _ek(**e):
    return dict(kosu=yuru, kosu_sure=1.1, ek={"geri": (geri, 1.1)}, yol=dict(git=1.05, don=1.35, yaklas=0.42, donus="sirt"), **e)


EK = {
    1: dict(bekleme=dict(sure=6.0, canli=0.4, agir=1.3, hareket=bekleme), goz_el=(0.45, -0.42, 0.22), darbe=darbe(1.4), olum=olum(0.9),
            birak=(("gurz", "sap"), 0.16), **_ek()),
    2: dict(bekleme=dict(sure=6.0, canli=0.25, agir=1.3, hareket=bekleme), goz_el=(0.45, -0.42, 0.22), darbe=darbe(0.9), olum=olum(1.0),
            birak=(("gurz", "sap"), 0.16, 0.22), **_ek()),
    3: dict(bekleme=dict(sure=6.6, canli=0.15, agir=1.0, kasi=0, hareket=bekleme), goz_el=(0.45, -0.42, 0.22), darbe=darbe(0.0), olum=olum(1.15),
            birak=(("gurz",), 0.18), **_ek()),
}
SALDIRI = {1: tepeden(1.0), 2: tepeden(), 3: yandan}
