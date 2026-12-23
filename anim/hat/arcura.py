"""Arçura'nın hareketleri. Tarif (Murat onayı, 23 Ara 2026): ormanın sinsi ve oyuncu sahibi.

Kaba güçle değil şaşırtarak avlanır. Ağaç gibi kıpırtısız durur, yalnız parmakları ve yosunu oynar; arada başını eğip
rakibini süzer. Küçülerek sokulur, dibinde birden boylanır, uzun parmaklarıyla üstüne kapanıp gıdıklar. Darbede rüzgâr
yemiş ağaç gibi esner, büzülür, yeniden boy atar. Kesilmiş ağaç gibi devrilir, en son parmakları kapanır.
Genç Arçura parmak ucunda sekip vurunca sırıtarak geri kaçar. Arçura boynuzunu eğip yürür, iki eliyle birden kapar.
Ulu Arçura hiç küçülmez; köklerini söke söke yürür, dev elini indirir, göğsündeki kor saldırıda parlar, düşünce söner.
"""
import math

import numpy as np

from cekirdek import CIK, DAL, YUMUSAK


def oyna(f, orta=0.0, gen=16.0, n=5):
    """Parmakların sırayla kıpırdaması."""
    return [orta + gen * math.sin(f - 1.1 * i) for i in range(n)]


def bekleme(k, p, t, f):
    """Ağaç gibi durur; parmakları kıpırdar, arada başını yana eğip rakibi süzer."""
    b = k.m["bekleme"]
    u = t / b["sure"]
    g = lambda a, s: YUMUSAK(min(max((u - a) / s, 0), 1))  # noqa: E731
    suz = g(0.42, 0.09) - g(0.8, 0.1)
    kip = 0.35 + 0.65 * max(0, math.sin(f + 0.6))
    q = k.P(parmakS=oyna(3 * f, -4, 15 * kip), parmakB=oyna(3 * f + 2, -4, 15 * kip))
    for a in q:
        if a.startswith("parmak"):
            p[a] = q[a]
    s = -k.s
    p["boyun"] = p["boyun"] + np.array([-3 * suz, 5 * s, 0]) * suz * b.get("eg", 1)
    p["kafa"] = p["kafa"] + np.array([-2, 13 * s, 3 * s]) * suz * b.get("eg", 1)
    p["gogus"] = p["gogus"] + np.array([-4 * suz, 0, 0])


def sek(k, t, sure, geri=False):
    """Genç Arçura: parmak ucunda, elleri önünde, sıçraya sıçraya."""
    f = (2 if geri else -2) * math.pi * t / sure
    a = 0.3

    def ayak(u):
        kalk = max(0, math.sin(u) if not geri else -math.sin(u))
        return (a * math.cos(u) + 0.05, -0.08, 0.2 * kalk, 34 + 16 * kalk)
    c, s = math.cos(f), abs(math.sin(f))
    el = lambda i: (0.5, 0.05, 0.12 + 0.1 * math.sin(2 * f + i), 0.55, -0.15, 0.8)  # noqa: E731
    p = k.P(boy=0.66, govde=(0.02, 0, -0.17 + 0.11 * s), kalca=(-14, 4 * c, 8 * c), bel=(-9, 0, -5 * c), gogus=(-13, -4 * c, -7 * c),
            kafa=(30, 9 * c, 4 * c), silah=el(0), bos_el=el(math.pi), ayakS=ayak(f + math.pi), ayakB=ayak(f),
            parmakS=oyna(4 * f, -5, 22), parmakB=oyna(4 * f + 2, -5, 22))
    k.dalga(p, t, sure, 1.6)
    return p


def yuru(k, t, sure, geri=False):
    """Ağır yürüyüş: her adımda gövde yere basan ayağın üstüne yıkılır, ayak kök söker gibi topuktan kalkar."""
    y = k.m["adim_"]
    f = (2 if geri else -2) * math.pi * t / sure
    a = y["a"]

    def ayak(u):
        kalk = max(0, math.sin(u) if not geri else -math.sin(u)) ** 0.8
        return (a * math.cos(u), 0.02, y["kalk"] * kalk, 24 * kalk * (1 if not geri else 0.4), 0, 0, 0, 6 * kalk)
    c, s = math.cos(f), math.sin(f)
    bas = abs(s) ** 0.6
    e = y["eg"]
    p = k.P(boy=y["boy"], govde=(0.02, 0.05 * s, -0.09 + 0.045 * bas), kalca=(-4 * e, 5 * s, 7 * c), bel=(-5 * e, -3 * s, -5 * c),
            gogus=(-9 * e, -4 * s, -8 * c), kafa=(6 * e, 0, 6 * c), silah=(0.12 + 0.12 * c, 0.5, -0.62, 0.45, 0.15, -0.75),
            bos_el=(0.12 - 0.12 * c, 0.5, -0.62, 0.45, 0.15, -0.75), ayakS=ayak(f + math.pi), ayakB=ayak(f),
            parmakS=oyna(2 * f, -14, 9), parmakB=oyna(2 * f + 2, -14, 9))
    k.dalga(p, t, sure, 1.4)
    return p


def gidikla(k, t0, t1, adim, poz, boy, guc=1.0):
    """İki elin parmakları rakibin böğründe hızlı hızlı oynar; gövde de onunla sallanır."""
    l, i, t = [], 0, t0
    while t < t1 - 1e-6:
        y = 1 if i % 2 else -1
        q = {a: list(v) for a, v in poz.items()}
        q["silah"][2] += 0.07 * y * guc
        q["bos_el"][2] -= 0.07 * y * guc
        q["silah"][1] -= 0.04 * y
        q["bos_el"][1] -= 0.04 * y
        q["gogus"][1] += 3 * y * guc
        q["kafa"][1] -= 5 * y * guc
        ac = [44 if (i + j) % 2 else -16 for j in range(5)]
        l.append((round(t, 3), k.P(boy=boy, parmakS=ac, parmakB=ac[::-1], **q), YUMUSAK))
        t += adim
        i += 1
    return l


def genc(k):
    P = k.P
    ucta = dict(ayakS=(0.0, -0.05, 0, 30), ayakB=(0.1, -0.05, 0, 30))
    kap = dict(govde=(0.2, 0, -0.08), kalca=(-15, 0, 0), bel=(-11, 0, 0), gogus=(-12, 0, 0), kafa=(26, 0, 0),
               silah=(0.82, 0.12, 0.36, 0.8, -0.5, 0.2), bos_el=(0.82, 0.12, 0.36, 0.8, -0.5, 0.2),
               ayakS=(0, 0, 0, 16), ayakB=(0.24, 0, 0, 0))
    return [
        (0, P(boy=0.66, govde=(0, 0, -0.17), kalca=(-14, 0, 0), bel=(-9, 0, 0), gogus=(-13, 0, 0), kafa=(30, 0, 0),
              silah=(0.5, 0.05, 0.12, 0.55, -0.15, 0.8), bos_el=(0.5, 0.05, 0.12, 0.55, -0.15, 0.8), **ucta), YUMUSAK),
        (0.18, P(boy=0.56, govde=(-0.02, 0, -0.34), kalca=(-24, 0, 0), bel=(-16, 0, 0), gogus=(-22, 0, 0), kafa=(48, 0, 0),
                 silah=(0.4, 0.0, 0.0, 0.5, -0.2, 0.8), bos_el=(0.4, 0.0, 0.0, 0.5, -0.2, 0.8), parmakS=40, parmakB=40, **ucta), YUMUSAK),
        (0.42, P(boy=1.32, govde=(-0.02, 0, 0.08), kalca=(6, 0, 0), bel=(8, 0, 0), gogus=(12, 0, 0), kafa=(-14, 0, 0),
                 silah=(0.25, 0.45, 0.8, 0.3, 0.1, 0.95), bos_el=(0.25, 0.45, 0.8, 0.3, 0.1, 0.95), parmakS=-34, parmakB=-34, **ucta), CIK),
        (0.6, P(boy=1.36, govde=(0.03, 0, 0.09), kalca=(3, 0, 0), bel=(5, 0, 0), gogus=(8, 0, 0), kafa=(-16, 12, 0),
                silah=(0.3, 0.42, 0.84, 0.5, 0.0, 0.85), bos_el=(0.3, 0.42, 0.84, 0.5, 0.0, 0.85), parmakS=-38, parmakB=-38, **ucta), YUMUSAK),
        (0.74, P(boy=1.32, parmakS=30, parmakB=30, **kap), DAL),
        *gidikla(k, 0.81, 1.55, 0.07, kap, 1.3),
        # doğrulup omuzları sarsılarak güler
        (1.7, P(boy=1.12, govde=(0.02, 0, 0.0), kalca=(3, 0, 0), bel=(5, 0, 0), gogus=(9, 0, 0), kafa=(8, -10, 0),
                silah=(0.45, 0.0, 0.1, 0.35, -0.3, 0.85), bos_el=(0.45, 0.0, 0.1, 0.35, -0.3, 0.85), parmakS=20, parmakB=20, ayakS=(0, 0, 0, 0), ayakB=(0.16, 0, 0)), YUMUSAK),
        (1.8, P(boy=1.06, govde=(0.02, 0, -0.03), kalca=(0, 0, 0), bel=(1, 0, 0), gogus=(1, 0, 0), kafa=(12, -10, 0),
                silah=(0.45, 0.0, 0.05, 0.35, -0.3, 0.85), bos_el=(0.45, 0.0, 0.05, 0.35, -0.3, 0.85), parmakS=34, parmakB=34, ayakB=(0.14, 0, 0)), YUMUSAK),
        (1.9, P(boy=0.98, govde=(0.02, 0, 0.0), kalca=(3, 0, 0), bel=(4, 0, 0), gogus=(8, 0, 0), kafa=(8, 8, 0),
                silah=(0.45, 0.0, 0.1, 0.35, -0.3, 0.85), bos_el=(0.45, 0.0, 0.1, 0.35, -0.3, 0.85), parmakS=20, parmakB=20, ayakB=(0.1, 0, 0)), YUMUSAK),
        (2.12, P(boy=0.66, govde=(0, 0, -0.17), kalca=(-14, 0, 0), bel=(-9, 0, 0), gogus=(-13, 0, 0), kafa=(30, 0, 0),
                 silah=(0.5, 0.05, 0.12, 0.55, -0.15, 0.8), bos_el=(0.5, 0.05, 0.12, 0.55, -0.15, 0.8), **ucta), YUMUSAK),
    ], 2.12, 0.74, []


def iki_el(k):
    """Arçura: çömelip boylanır, iki kolunu yanlara açar, rakibin iki yanından birden kapanır."""
    P = k.P
    bekle = dict(boy=0.8, govde=(0.02, 0, -0.09), kalca=(-4, 0, 0), bel=(-5, 0, 0), gogus=(-9, 0, 0), kafa=(6, 0, 0),
                 silah=(0.12, 0.5, -0.62, 0.45, 0.15, -0.75), bos_el=(0.12, 0.5, -0.62, 0.45, 0.15, -0.75), parmakS=-14, parmakB=-14)
    kap = dict(govde=(0.24, 0, -0.14), kalca=(-14, 0, 0), bel=(-11, 0, 0), gogus=(-15, 0, 0), kafa=(20, 0, 0),
               silah=(0.84, 0.02, 0.32, 0.75, -0.55, 0.2), bos_el=(0.84, 0.02, 0.32, 0.75, -0.55, 0.2), ayakB=(0.26, 0, 0), ayakS=(0, 0, 0.02, 12))
    ac = lambda y, g: dict(silah=(0.2, 0.85, y, 0.5, 0.5, 0.5), bos_el=(0.2, 0.85, y, 0.5, 0.5, 0.5), parmakS=g, parmakB=g)  # noqa: E731
    return [
        (0, P(**bekle), YUMUSAK),
        (0.28, P(boy=0.74, govde=(-0.02, 0, -0.2), kalca=(-10, 0, 0), bel=(-10, 0, 0), gogus=(-16, 0, 0), kafa=(-4, 0, 0),
                 silah=(-0.1, 0.55, -0.6, 0.3, 0.3, -0.8), bos_el=(-0.1, 0.55, -0.6, 0.3, 0.3, -0.8), parmakS=24, parmakB=24), YUMUSAK),
        (0.62, P(boy=1.2, govde=(-0.07, 0, 0.02), kalca=(6, 0, 0), bel=(7, 0, 0), gogus=(12, 0, 0), kafa=(2, 0, 0), **ac(0.35, -26)), CIK),
        (0.82, P(boy=1.24, govde=(-0.09, 0, 0.03), kalca=(8, 0, 0), bel=(8, 0, 0), gogus=(14, 0, 0), kafa=(-2, 0, 0), ayakB=(0.12, 0, 0.12, -8), **ac(0.45, -32)), YUMUSAK),
        (0.98, P(boy=1.22, parmakS=34, parmakB=34, **kap), DAL),
        *gidikla(k, 1.06, 1.72, 0.09, kap, 1.2, 0.8),
        (1.95, P(boy=1.08, govde=(0.08, 0, -0.08), kalca=(-4, 0, 0), bel=(-3, 0, 0), gogus=(-4, 0, 0), kafa=(6, 0, 0),
                 silah=(0.5, 0.45, -0.3, 0.7, 0.2, -0.3), bos_el=(0.5, 0.45, -0.3, 0.7, 0.2, -0.3), parmakS=-20, parmakB=-20, ayakB=(0.18, 0, 0.05, 8)), YUMUSAK),
        (2.4, P(**bekle), YUMUSAK),
    ], 2.4, 0.98, []


def dev_el(k):
    """Ulu Arçura: elini göğe kaldırır, koru parlar, bütün ağırlığıyla rakibin üstüne indirir ve avucunun altında ezer."""
    P = k.P
    in_ = dict(govde=(0.24, 0, -0.2), kalca=(-12, 0, -6), bel=(-11, 0, -5), gogus=(-18, 0, -7), kafa=(30, 0, 8), ayakB=(0.3, 0, 0), ayakS=(0, 0, 0.02, 10),
               silah=(0.84, -0.08, 0.36, 0.85, -0.2, -0.2), bos_el=(-0.1, 0.62, -0.5, 0.2, 0.5, -0.7))

    def ez(z, p, g=0.0):
        q = {**in_, "silah": (0.84, -0.08 - g, 0.36 + z, 0.85, -0.2, -0.2)}
        return P(boy=1.12, parmakS=p, parmakB=-10, **q)
    return [
        (0, P(silah=(0.2, 0.5, -0.4, 0.5, 0.15, -0.6), bos_el=(0.12, 0.5, -0.62, 0.45, 0.15, -0.75), gogus=(-5, 0, 0)), YUMUSAK),
        (0.55, P(boy=1.05, govde=(-0.06, 0.03, -0.05), kalca=(4, 3, 10), bel=(4, 2, 7), gogus=(6, 3, 12), kafa=(-6, 0, -20),
                 silah=(0.15, 0.6, 0.55, 0.2, 0.2, 0.9), bos_el=(0.45, 0.35, -0.4, 0.8, 0.1, -0.2), parmakS=20, parmakB=-14), YUMUSAK),
        (1.0, P(boy=1.14, govde=(-0.1, 0.04, 0.03), kalca=(8, 4, 13), bel=(8, 3, 9), gogus=(13, 4, 15), kafa=(-12, 0, -26),
                silah=(0.0, 0.42, 0.88, 0.2, 0.1, 0.95), bos_el=(0.6, 0.3, -0.2, 0.9, 0, 0.1), parmakS=-34, parmakB=-24, ayakB=(0.14, 0, 0.14, -8)), YUMUSAK),
        (1.16, P(boy=1.15, govde=(-0.11, 0.04, 0.04), kalca=(9, 4, 14), bel=(9, 3, 9), gogus=(15, 4, 16), kafa=(-13, 0, -28),
                 silah=(-0.05, 0.42, 0.9, 0.1, 0.1, 0.97), bos_el=(0.6, 0.3, -0.15, 0.9, 0, 0.1), parmakS=-40, parmakB=-24, ayakB=(0.18, 0, 0.16, -8)), YUMUSAK),
        (1.34, ez(0.0, -10), DAL),
        (1.44, ez(-0.12, 26), CIK),
        (1.62, ez(-0.04, [50, 20, 45, 15, 30], 0.03), YUMUSAK),
        (1.8, ez(-0.14, [20, 50, 15, 45, 50], -0.03), YUMUSAK),
        (1.98, ez(-0.06, [50, 20, 45, 15, 30], 0.03), YUMUSAK),
        (2.16, ez(-0.12, [25, 50, 20, 45, 50]), YUMUSAK),
        (2.6, P(boy=1.05, govde=(0.08, 0, -0.08), kalca=(-4, 0, 0), bel=(-4, 0, 0), gogus=(-6, 0, 0), kafa=(8, 0, 0),
                silah=(0.45, 0.4, -0.2, 0.7, 0.1, -0.1), bos_el=(0.1, 0.55, -0.55, 0.4, 0.3, -0.7), ayakB=(0.14, 0, 0.05, 8)), YUMUSAK),
        (3.0, P(silah=(0.2, 0.5, -0.4, 0.5, 0.15, -0.6), bos_el=(0.12, 0.5, -0.62, 0.45, 0.15, -0.75), gogus=(-5, 0, 0)), YUMUSAK),
    ], 3.0, 1.36, []


def darbe(buz, g=1.0):
    """buz: küçüldüğü boy (1: hiç küçülmez, kökü yerde salınır)."""
    def f(k):
        P = k.P
        es = lambda a, **e: dict(kalca=(5 * a, 0, -2 * a), bel=(8 * a, 0, -2 * a), gogus=(13 * a, 2 * a, -3 * a), kafa=(10 * a, 0, 0), govde=(-0.04 * a, 0, -0.01), **e)  # noqa: E731
        dal = lambda x: dict(silah=("+", (0.12 * x, 0.2 * x, 0.14 * x), (0.2 * x, 0.3 * x, 0.1)), bos_el=("+", (0.12 * x, 0.2 * x, 0.14 * x), (0.2 * x, 0.3 * x, 0.1)))  # noqa: E731
        l = [
            (0, P(), YUMUSAK),
            (0.08, P(**es(0.8 * g), **dal(1), parmakS=-25, parmakB=-25), CIK),
            (0.24, P(**es(1.5 * g), **dal(1.4), parmakS=-35, parmakB=-35), CIK),
        ]
        if buz == 1:  # ulu ağaç: sallanır, gıcırdar, durulur
            return l + [
                (0.55, P(**es(-0.55), **dal(0.3), parmakS=10, parmakB=10), YUMUSAK),
                (0.85, P(**es(0.35), **dal(0.2)), YUMUSAK),
                (1.12, P(**es(-0.15)), YUMUSAK),
                (1.4, P(), YUMUSAK),
            ]
        kapan = dict(silah=(0.5, -0.1, -0.05, 0.1, -0.6, 0.75), bos_el=(0.45, -0.12, -0.12, 0.1, -0.6, 0.75))
        buzul = dict(boy=buz, govde=(-0.06, 0, -0.16), kalca=(-10, 0, 0), bel=(-13, 0, 0), gogus=(-20, 0, 0), kafa=(-8, 4, 0), parmakS=40, parmakB=40, **kapan)
        return l + [
            (0.46, P(**buzul), YUMUSAK),
            (0.64, P(**{**buzul, "kafa": (30, -8, 0)}), YUMUSAK),
            (0.96, P(boy=1.07, govde=(0, 0, 0.02), bel=(3, 0, 0), gogus=(6, 0, 0), kafa=(4, 0, 0), **dal(0.5), parmakS=-25, parmakB=-25), CIK),
            (1.25, P(), YUMUSAK),
        ]
    return f


def olum(agir=1.0, don=0):
    """Kesilmiş ağaç: gövdesi donar, gıcırdayarak yatar, sonra boylu boyunca devrilir; en son parmakları kapanır.
    don: devrilirken yana dönüşü."""
    def f(k):
        P, h = k.P, k.hz
        dal = lambda z, x=0.1: dict(silah=(x, 0.8, z, 0.15, 0.85, z), bos_el=(x, 0.75, z + 0.12, 0.2, 0.75, z + 0.3))  # noqa: E731

        def yat(a, kafa=(0, 0, 0), kir=0.0, z=0.0, **e):
            r = math.radians(a)
            v = YUMUSAK(min(max((a - 5) / 60, 0), 1))  # yatarken ayakları öne kayar, dizleri açılır
            y = math.radians(don * v)
            ayak = (-0.13 * v, -0.09 * v, -0.09 * v, 0, 0, 1 if a > 3 else 0)
            return P(govde=(0.85 * v - h * math.sin(r) * math.cos(y), -h * math.sin(r) * math.sin(y), h * (math.cos(r) - 1) + z), kalca=(a, 0, don * v), bel=(kir, 0, 0),
                     gogus=(kir, 0, 0), kafa=kafa, ayakS=ayak, ayakB=ayak, **e)
        par = lambda s, b: dict(parmakS=s, parmakB=b)  # noqa: E731
        yer = dal(0.12, -0.05)
        l = [
            (0, P(), YUMUSAK),
            (0.1, P(govde=(-0.04, 0, -0.01), kalca=(4, 0, 0), bel=(7, 0, 0), gogus=(13, 0, 0), kafa=(12, 0, 0),
                    silah=("+", (0.12, 0.2, 0.14), (0.2, 0.3, 0.1)), bos_el=("+", (0.12, 0.2, 0.14), (0.2, 0.3, 0.1)), **par(-30, -30)), CIK),
            (0.5, yat(1, (4, 0, 0), 2, **dal(0.3), **par(-20, -20)), YUMUSAK),
            (0.95, yat(5, (2, 3, 0), 1, **dal(0.36), **par(-22, -18)), YUMUSAK),
            (1.05, yat(4, (2, 3, 0), 1, **dal(0.35), **par(-22, -18)), YUMUSAK),
            (1.5, yat(11, (-4, 0, 0), 0, **dal(0.42), **par(-26, -26)), YUMUSAK),
            (1.58, yat(10, (-3, 0, 0), 0, **dal(0.42), **par(-26, -26)), YUMUSAK),
            (2.2, yat(86, (-10, 0, 0), -2, **dal(0.5, 0.15), **par(-30, -30)), DAL),
            (2.32, yat(83, (6, 0, 0), 3, **dal(0.3, 0.05), **par(-5, -5)), CIK),
            (2.46, yat(88, (3, 0, 6), 1, **yer, **par(-18, -18)), DAL),
            (2.9, yat(88, (2, 0, 9), 1, **yer, **par(-16, -16)), YUMUSAK),
            (3.15, yat(88, (2, 0, 9), 1, **yer, **par([10, 0, -10, -16, 10], [-14, -16, -16, -16, -16])), YUMUSAK),
            (3.5, yat(88, (2, 0, 9), 1, **yer, **par([48, 48, 40, 30, 45], [10, 0, -10, -16, 5])), YUMUSAK),
            (3.8, yat(88, (2, 0, 9), 1, **yer, **par([50, 50, 48, 46, 48], [46, 46, 42, 38, 44])), YUMUSAK),
            (4.0, None, YUMUSAK),
        ]
        return [(round(t * agir, 3), p, e) for t, p, e in l], round(4.0 * agir, 2), round(2.12 * agir, 2)
    return f


SONER = dict(olum=[(0, 1), (0.2, 1.4), (2.2, 0.9), (3.6, 0.1)], darbe=[(0, 1), (0.12, 1.5), (0.6, 0.6), (1.2, 1)])
EK = {
    1: dict(bekleme=dict(sure=6.0, canli=0, agir=0.35, hareket=bekleme), kosu=sek, kosu_sure=0.5, ek={"geri": (lambda k, t, sure: sek(k, t, sure, True), 0.5)},
            yol=dict(git=1.0, don=0.8, yaklas=0.5, donus="geri"), darbe=darbe(0.72), darbe_sure=1.25, olum=olum(0.92),
            kor=dict(SONER, saldiri=[(0, 1), (0.42, 1.8), (1.5, 1.8), (2.1, 1)])),
    2: dict(bekleme=dict(sure=6.6, canli=0, agir=0.2, hareket=bekleme), kosu=yuru, kosu_sure=1.0, ek={"geri": (lambda k, t, sure: yuru(k, t, sure, True), 1.0)},
            adim_=dict(a=0.26, kalk=0.13, eg=1.6, boy=0.8), yol=dict(git=1.2, don=1.2, yaklas=0.48, donus="geri"), darbe=darbe(0.8), darbe_sure=1.25, olum=olum(1.0, 38),
            kor=dict(SONER, saldiri=[(0, 1), (0.62, 2), (1.7, 2), (2.4, 1)])),
    3: dict(bekleme=dict(sure=7.0, canli=0, agir=0.15, eg=0.7, hareket=bekleme), kosu=yuru, kosu_sure=1.5, ek={"geri": (lambda k, t, sure: yuru(k, t, sure, True), 1.5)},
            adim_=dict(a=0.24, kalk=0.12, eg=0.8, boy=1.0), yol=dict(git=1.5, don=1.7, yaklas=0.44, donus="geri"), darbe=darbe(1, 0.7), darbe_sure=1.4, olum=olum(1.1, -22),
            kor=dict(olum=[(0, 1), (0.2, 1.5), (2.4, 0.9), (4.2, 0.05)], darbe=SONER["darbe"], saldiri=[(0, 1), (1.0, 2.2), (1.34, 2.6), (2.2, 1.6), (3.0, 1)])),
}
SALDIRI = {1: genc, 2: iki_el, 3: dev_el}
