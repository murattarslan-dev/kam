"""Talay Han'ın hareketleri. Tarif (Murat onayı, 23 Ara 2026): on dokuz denizin hanı; sakin, ağır, heybetli.

Bağırıp çağırmaz, deniz onun yerine konuşur. Gövdesi gelgit gibi öne gelir, geri çekilir; sakalı ve örgüleri suyun
içindeymiş gibi salınır. Yerinden ayrılmaz: boş elini aşağıdan yukarı kaldırınca arkasında bir dalga yükselir, bir an tutar,
elini indirince dalga rakibin üstüne kırılır (Talay Han bunu kemik uçlu zıpkınıyla yapar; 24 Ara 2026). Darbeyi kabuk kalkanıyla karşılar, dalga gibi çekilip yerine döner. Düşerken
son bir dalga kaldırmak ister, eli havada kalır, su ayaklarının dibine dökülür; diz çöker, kalkanına yaslanır, su durulur.
Talay Oğlu dalganın üstünde kayarak gelir, zıpkınını saplar, suyla geri çekilir. Ulu Talay Han zıpkınını yere vurur,
dalgası çok daha büyüktür ve içinden bir balina gölgesi geçer; darbede yerinden oynamaz.

EK["deniz"]: oyunun çizdiği su. kalk (dalganın yükselmeye başladığı an), dolu (en yüksek hali), at (rakibe akmaya
başladığı an), boy, balina; kay (Talay Oğlu'nun altındaki dalganın yüksekliği); olum: kalk, dok (döküldüğü an).
"""
import math

import numpy as np

from cekirdek import CIK, DAL, YUMUSAK

ETEK = dict(etekon=(28, 0, 0))


def dayali(k):
    """Zıpkınının dibi yere basıyor mu."""
    return "dayak" in k.m or "zipkin" in k.m


def akinti(k, p, f, guc=1.0):
    """Saç, sakal, pelerin ve kuyruk suyun içindeymiş gibi ağır ağır salınır."""
    for ad, l in k.zincirler.items():
        a = {"sac": 7, "sakal": 9, "pelerin": 6, "kuyruk": 12, "yuzgecL": 4, "yuzgecR": 4}.get(ad, 3) * guc
        for i, b in enumerate(l):
            u = f - i * 1.0
            p[b] = p[b] + np.array([a * 0.8 * math.sin(u + 0.8), 0, a * math.sin(u)])


def bekleme(k, p, t, f):
    """Gelgit: ayakları yerinde, gövdesi ağır ağır öne gelir, geri çekilir; başı hep rakibine bakar."""
    b = k.m["bekleme"]
    s = math.sin(f) + 0.18 * math.sin(2 * f)
    a = b.get("gelgit", 1.0)
    p["govde"] = p["govde"] + np.array([0.045 * s, 0, -0.012 * abs(s)]) * a
    p["kalca"] = p["kalca"] + [-1.8 * s * a, 0, 0]
    p["bel"] = p["bel"] + [-1.6 * s * a, 0, 0]
    p["gogus"] = p["gogus"] + [-1.4 * s * a, 0, 0]
    p["kafa"] = p["kafa"] + [4.4 * s * a, 0, 0]
    akinti(k, p, f)


# ---------------------------------------------------------------- Talay Oğlu: dalganın üstünde

SORF = dict(govde=(0.0, 0, 0.12), kalca=(-6, 0, -34), bel=(-7, 0, -6), gogus=(-9, 0, -8), kafa=(16, 0, 44),
            silah=(-0.15, 0.5, -0.1, 0.96, -0.22, 0.05), bos_el=(0.7, 0.3, 0.05, 0.8, 0.2, 0.15))
KIZAK = 0.3  # altındaki suyun yüksekliği


def sorf(k, t, sure, geri=False):
    """Dalganın üstünde yan durur, dizleri kırık, zıpkını rakipte; dönüşte su onu ayakta geri çeker."""
    f = 2 * math.pi * t / sure
    z = KIZAK + 0.03 * math.sin(f)
    y = 0.02 * math.sin(f + 1)
    s = dict(SORF)
    if geri:
        s.update(govde=(-0.02, 0, 0.16), kalca=(0, 0, -26), bel=(-2, 0, -5), gogus=(-3, 0, -6), kafa=(6, 0, 34), silah=(0.15, 0.55, -0.2, 0.75, 0.1, 0.55),
                 bos_el=(0.5, 0.45, 0.1, 0.7, 0.4, 0.2))
    p = k.P(**{**s, "govde": (s["govde"][0], y, s["govde"][2] + 0.02 * math.sin(f - 0.6))},
            ayakS=(-0.24, 0.02, z - 0.02, 0, 0, 0, 50), ayakB=(0.24, 0.0, z + 0.03, 0, 0, 0, 25))
    k.dalga(p, t, sure, 1.2)
    akinti(k, p, f, 0.8)
    return p


def sapla(k):
    """Dalga kırılırken üstünden iner, zıpkınını tek kez saplar; su geri çekilirken onu da alır."""
    P = k.P
    ust = dict(ayakS=(-0.24, 0.02, KIZAK - 0.02, 0, 0, 0, 50), ayakB=(0.24, 0.0, KIZAK + 0.03, 0, 0, 0, 25))
    vur = dict(govde=(0.36, 0, -0.17), kalca=(-14, 0, 6), bel=(-8, 0, 7), gogus=(-9, 0, 14), kafa=(24, 0, -22), ayakB=(0.5, 0, 0), ayakS=(-0.1, 0, 0.02, 28),
               bos_el=(-0.3, 0.6, -0.4, -0.5, 0.5, -0.3))
    return [
        (0, P(**SORF, **ust), YUMUSAK),
        (0.2, P(**{**SORF, "govde": (-0.05, 0, 0.17), "gogus": (-3, 0, -16), "kafa": (10, 0, 52), "silah": (-0.42, 0.5, 0.1, 0.92, -0.3, -0.12), "bos_el": (0.75, 0.1, 0.0, 0.9, 0, 0.1)}, **ust), YUMUSAK),
        (0.3, P(govde=(0.12, 0, 0.12), kalca=(-10, 0, -14), bel=(-8, 0, 0), gogus=(-8, 0, 0), kafa=(20, 0, 12), silah=(0.1, 0.45, 0.15, 0.95, -0.12, -0.2),
                bos_el=(0.4, 0.4, 0.0, 0.6, 0.4, 0), ayakS=(-0.15, 0, 0.26, 20, 0, 0, 20), ayakB=(0.42, 0, 0.2, -10)), YUMUSAK),
        (0.42, P(**vur, silah=(0.82, 0.3, 0.1, 0.96, 0.06, -0.12)), DAL),
        (0.6, P(**{**vur, "govde": (0.38, 0, -0.18)}, silah=(0.84, 0.3, 0.08, 0.96, 0.06, -0.13)), CIK),
        (0.85, P(govde=(0.2, 0, -0.1), kalca=(-8, 0, 0), bel=(-5, 0, 0), gogus=(-6, 0, 4), kafa=(16, 0, -4), silah=(0.3, 0.45, 0.0, 0.9, 0, 0.1), bos_el=(0.3, 0.5, -0.2, 0.6, 0.4, 0),
                 ayakB=(0.4, 0, 0), ayakS=(-0.1, 0, 0, 0)), YUMUSAK),
        (1.15, P(govde=(-0.02, 0, 0.1), kalca=(-2, 0, -20), bel=(-3, 0, -4), gogus=(-4, 0, -4), kafa=(8, 0, 26), silah=(0.15, 0.55, -0.2, 0.75, 0.1, 0.55), bos_el=(0.5, 0.45, 0.1, 0.7, 0.4, 0.2),
                 ayakS=(-0.24, 0.02, KIZAK - 0.06, 0, 0, 0, 50), ayakB=(0.24, 0, KIZAK - 0.02, 0, 0, 0, 25)), YUMUSAK),
    ], 1.15, 0.42, []


# ---------------------------------------------------------------- Talay Han: zıpkınıyla kaldırır

def kaldir(k):
    P = k.P
    d = dict(ayakS=(-0.06, 0.04, 0, 0, 0, 0, 12), ayakB=(0.1, 0.03, 0))
    kal = dict(bos_el=("+", (0.06, 0.03, 0.04)))
    return [
        (0, P(), YUMUSAK),
        # denizi zıpkınının ucuna alır
        (0.7, P(govde=(-0.02, 0.05, -0.1), kalca=(-4, 2, 8), bel=(-5, 2, 6), gogus=(-8, 3, 9), kafa=(12, 0, -20), silah=(0.55, 0.35, -0.62, 0.92, 0.12, -0.38), **d, **kal), YUMUSAK),
        (0.95, P(govde=(-0.02, 0.05, -0.1), kalca=(-3, 2, 8), bel=(-4, 2, 6), gogus=(-6, 3, 9), kafa=(11, 0, -20), silah=(0.6, 0.35, -0.5, 0.97, 0.12, -0.2), **d, **kal), YUMUSAK),
        (1.75, P(govde=(-0.07, 0.02, 0.01), kalca=(4, 0, 5), bel=(5, 0, 4), gogus=(9, 0, 6), kafa=(-3, 0, -12), silah=(0.45, 0.4, 0.42, 0.3, 0.12, 0.95), **d, **kal), YUMUSAK),
        # bir an tutar
        (2.2, P(govde=(-0.09, 0.02, 0.02), kalca=(5, 0, 6), bel=(5, 0, 5), gogus=(11, 0, 8), kafa=(-4, 0, -15), silah=(0.3, 0.42, 0.55, -0.12, 0.14, 1.0), **d, **kal), YUMUSAK),
        (2.42, P(govde=(0.1, -0.02, -0.1), kalca=(-7, 0, -5), bel=(-7, 0, -5), gogus=(-10, 0, -10), kafa=(16, 0, 18), silah=(0.86, 0.2, -0.05, 0.97, 0, -0.1), **d, **kal), DAL),
        (2.6, P(govde=(0.11, -0.02, -0.11), kalca=(-7, 0, -6), bel=(-7, 0, -5), gogus=(-11, 0, -11), kafa=(17, 0, 20), silah=(0.84, 0.2, -0.16, 0.96, 0, -0.2), **d, **kal), CIK),
        (3.05, P(govde=(0.08, -0.01, -0.08), kalca=(-5, 0, -4), bel=(-5, 0, -4), gogus=(-8, 0, -8), kafa=(13, 0, 14), silah=(0.8, 0.22, -0.2, 0.96, 0, -0.16), **d, **kal), YUMUSAK),
        (3.8, P(), YUMUSAK),
    ], 3.8, 2.95, []


# ---------------------------------------------------------------- Ulu Talay Han: zıpkınını vurur

def vur(k):
    P = k.P
    d = dict(ayakB=(0.08, 0.03, 0))
    return [
        (0, P(), YUMUSAK),
        (0.7, P(govde=(-0.03, 0.02, 0.0), kalca=(3, 0, 5), bel=(4, 0, 4), gogus=(7, 0, 6), kafa=(-2, 0, -12), silah=("+", (0.02, 0.03, 0.42), (0, 0, 0)), bos_el=("+", (0.05, 0.05, 0.05)), kuyruk=(0, 0, 14), **d), YUMUSAK),
        (1.0, P(govde=(-0.04, 0.02, 0.02), kalca=(4, 0, 6), bel=(5, 0, 5), gogus=(9, 0, 7), kafa=(-4, 0, -14), silah=("+", (0.02, 0.03, 0.5), (0, 0, 0)), bos_el=("+", (0.05, 0.05, 0.05)), kuyruk=(0, 0, 18), **d), YUMUSAK),
        (1.14, P(govde=(0.03, 0, -0.1), kalca=(-5, 0, 0), bel=(-6, 0, 0), gogus=(-9, 0, -2), kafa=(13, 0, 2), bos_el=("+", (0.05, 0.05, -0.02)), kuyruk=(0, 0, -24), **d), DAL),
        (1.35, P(govde=(0.03, 0, -0.09), kalca=(-4, 0, 0), bel=(-5, 0, 0), gogus=(-7, 0, -1), kafa=(11, 0, 1), bos_el=("+", (0.05, 0.05, 0.0)), kuyruk=(0, 0, -16), **d), YUMUSAK),
        # arkasında dağ gibi yükselirken doğrulur; kalkanlı kolunu açıp denize yol verir
        (2.1, P(govde=(-0.05, 0, 0.0), kalca=(3, 0, -4), bel=(4, 0, -4), gogus=(8, 0, -7), kafa=(0, 0, 12), bos_el=(0.15, 0.75, 0.05, 0.2, 0.9, 0.3), kuyruk=(0, 0, 12), **d), YUMUSAK),
        (2.45, P(govde=(-0.06, 0, 0.01), kalca=(4, 0, -5), bel=(4, 0, -5), gogus=(9, 0, -8), kafa=(-1, 0, 14), bos_el=(0.05, 0.8, 0.15, 0.05, 0.9, 0.4), kuyruk=(0, 0, 16), **d), YUMUSAK),
        (2.7, P(govde=(0.09, 0, -0.08), kalca=(-6, 0, 4), bel=(-6, 0, 4), gogus=(-9, 0, 8), kafa=(14, 0, -14), bos_el=(0.8, 0.15, 0.0, 0.9, -0.2, 0.1), kuyruk=(0, 0, -30), **d), DAL),
        (3.3, P(govde=(0.08, 0, -0.07), kalca=(-5, 0, 4), bel=(-5, 0, 3), gogus=(-8, 0, 7), kafa=(12, 0, -12), bos_el=(0.76, 0.18, -0.06, 0.9, -0.15, 0.0), kuyruk=(0, 0, -20), **d), YUMUSAK),
        (4.1, P(), YUMUSAK),
    ], 4.1, 3.3, []


# ---------------------------------------------------------------- darbe

def darbe(g=1.0, kalkan=None):
    """Dalga gibi: vuruşla geri çekilir, sonra ağır ağır yerine döner. g=0: hiç oynamaz."""
    def f(k):
        P = k.P
        if kalkan is None:  # Talay Oğlu zıpkınını çapraz tutar, suyun üstünde gibi arkaya kayar
            el = dict(silah=(0.55, 0.1, 0.05, 0.15, 0.6, 1.0), bos_el=(0.55, 0.1, -0.05, 0.3, -0.5, 0.3))
            return [
                (0, P(), YUMUSAK),
                (0.09, P(govde=(-0.06, 0, -0.05), kalca=(4, 0, -10), bel=(3, 0, -4), gogus=(8, 3, -8), kafa=(-6, 0, 16), **el, ayakB=(0.02, 0, 0), ayakS=(-0.1, 0, 0.03, 10)), CIK),
                (0.36, P(govde=(-0.22, 0, -0.13), kalca=(2, 0, -18), bel=(0, 0, -6), gogus=(-3, 0, -10), kafa=(4, 0, 32), **el, ayakB=(-0.02, 0.02, 0), ayakS=(-0.38, 0.03, 0, 0, 0, 0, 25)), CIK),
                (0.6, P(govde=(-0.2, 0, -0.12), kalca=(0, 0, -16), bel=(-2, 0, -6), gogus=(-4, 0, -9), kafa=(6, 0, 29), **el, ayakB=(-0.02, 0.02, 0), ayakS=(-0.38, 0.03, 0, 0, 0, 0, 25)), YUMUSAK),
                (0.95, P(govde=(0.0, 0, -0.03), kalca=(-2, 0, -4), gogus=(-3, 0, -2), kafa=(5, 0, 5), ayakS=(-0.12, 0, 0.05, 12)), YUMUSAK),
                (1.3, P(), YUMUSAK),
            ]
        sp = dict(silah=("+", (-0.05, 0.04, 0.03))) if not dayali(k) else {}
        kk = lambda x: dict(bos_el=(kalkan[0] - x, *kalkan[1:]))  # noqa: E731
        d = dict(ayakS=(-0.22 * g, 0.02, 0)) if g else {}
        return [
            (0, P(), YUMUSAK),
            (0.13, P(govde=(0.03, 0, -0.05), kalca=(-2, 0, 3), bel=(-2, 0, 8), gogus=(-5, 0, 18), kafa=(4, 0, -26), **kk(0), **sp), CIK),
            (0.18, P(govde=(0.03, 0, -0.05), kalca=(-2, 0, 3), bel=(-2, 0, 8), gogus=(-5, 0, 18), kafa=(4, 0, -26), **kk(0), **sp), YUMUSAK),
            (0.3, P(govde=(-0.13 * g - 0.015, 0, -0.08), kalca=(1 + 2 * g, 0, 2), bel=(0, 0, 6), gogus=(1 + 3 * g, 0, 14), kafa=(-4, 0, -20), **kk(0.1), **sp, **({"ayakS": (-0.14, 0.02, 0.03, 10)} if g else {})), CIK),
            (0.62, P(govde=(-0.18 * g - 0.01, 0, -0.1), kalca=(-1, 0, 2), bel=(-2, 0, 7), gogus=(-3, 0, 16), kafa=(2, 0, -23), **kk(0.06), **sp, **d), YUMUSAK),
            (1.05, P(govde=(0.03 * g, 0, -0.04), kalca=(-3 * g, 0, 0), bel=(-2, 0, 2), gogus=(-3, 0, 4), kafa=(7, 0, -6), bos_el=("+", (0.1, 0, 0.06)), **({"ayakS": (-0.08, 0, 0.04, 10)} if g else {})), YUMUSAK),
            (1.5, P(), YUMUSAK),
        ]
    return f


# ---------------------------------------------------------------- düşüş

def olum(kalkan, son, otur=0.52, oglu=False, bas=(-30, 0, 0)):
    """Son dalgası için elini kaldırır, eli havada kalır, su dökülür. kalkan: tek dizdeyken dayandığı kol, son: yığıldığı duruş."""
    def f(k):
        P, h = k.P, k.hz
        el = "bos_el" if "dayak" in k.m else "silah"  # denizi çağıran el
        x = {} if "dayak" not in k.m else dict(silah=("dik", *k.m["dayan"]))
        kal = lambda *v: {el: v, **x}  # noqa: E731
        tek = dict(ayakS=(-0.5 * h, 0.02, 0.15, 68), ayakB=(0.2, 0.05, 0), **ETEK)
        return [
            (0, P(), YUMUSAK),
            (0.1, P(govde=(-0.06, 0, -0.03), kalca=(3, 0, -3), bel=(3, 0, -4), gogus=(8, 3, -8), kafa=(6, 0, 4)), CIK),
            (0.5, P(govde=(-0.02, 0.02, -0.12), kalca=(-4, 2, 0), bel=(-6, 2, 0), gogus=(-10, 2, 0), kafa=(-2, 0, 0), **kal(0.35, 0.4, -0.75, 0.7, 0.2, -0.5)), YUMUSAK),
            (1.25, P(govde=(-0.05, 0, -0.03), kalca=(3, 0, 0), bel=(3, 0, 0), gogus=(6, 0, 0), kafa=(4, 0, 0), **kal(0.42, 0.35, 0.55, 0.5, 0.2, 0.85)), YUMUSAK),
            # eli havada titrer
            (1.4, P(govde=(-0.05, 0, -0.04), kalca=(3, 0, 0), bel=(3, 0, 0), gogus=(6, 1, 0), kafa=(4, 0, 0), **kal(0.44, 0.33, 0.5, 0.55, 0.2, 0.8)), YUMUSAK),
            (1.55, P(govde=(-0.05, 0, -0.04), kalca=(3, 0, 0), bel=(3, 0, 0), gogus=(7, -1, 0), kafa=(5, 0, 0), **kal(0.42, 0.35, 0.57, 0.5, 0.2, 0.85)), YUMUSAK),
            (1.7, P(govde=(-0.04, 0, -0.05), kalca=(2, 0, 0), bel=(1, 0, 0), gogus=(3, 0, 0), kafa=(0, 0, 0), **kal(0.46, 0.33, 0.45, 0.6, 0.2, 0.7)), YUMUSAK),
            (2.3, P(govde=(-0.04, 0.02, -0.5 * h), kalca=(-2, 3, 0), bel=(-5, 0, 0), gogus=(-10, 0, 0), kafa=(-6, 0, 0), **kalkan, **tek), DAL),
            (2.42, P(govde=(-0.04, 0.02, -0.48 * h), kalca=(-3, 3, 0), bel=(-7, 0, 0), gogus=(-13, 0, 0), kafa=(-9, 0, 0), **kalkan, **tek), CIK),
            # rakibine son kez bakar
            (2.95, P(govde=(-0.04, 0.02, -0.49 * h), kalca=(-2, 3, 0), bel=(-4, 0, 0), gogus=(-6, 0, 0), kafa=(12, 0, 0), **kalkan, **tek), YUMUSAK),
            (3.7, P(govde=(-0.02, 0.0, -otur * h), kalca=(-6, 2, 0), bel=(-11, 0, 0), gogus=(-17, 0, 0), kafa=bas, **son, **tek), YUMUSAK),
            (3.95, P(govde=(-0.02, 0.0, -otur * h), kalca=(-6, 2, 0), bel=(-10, 0, 0), gogus=(-16, 0, 0), kafa=(bas[0] + 5, *bas[1:]), **son, **tek), YUMUSAK),
            (4.3, P(govde=(-0.02, 0.0, -otur * h), kalca=(-6, 2, 0), bel=(-11, 0, 0), gogus=(-17, 0, 0), kafa=bas, **son, **tek), YUMUSAK),
            (4.7, None, YUMUSAK),
        ], 4.7, 2.3
    return f


def _bek(sure, gelgit, **e):
    return dict(sure=sure, canli=0.0, agir=0.15, gelgit=gelgit, hareket=bekleme, **e)


DUS = dict(kalk=0.55, dok=1.7)
EK = {
    1: dict(bekleme=_bek(5.5, 1.1), darbe=darbe(1), darbe_sure=1.3, dayan=(0.5, 0.12, -0.12, 0.0, 1.0),
            olum=olum(dict(silah=("dik", 0.5, 0.12, -0.15, 0.05, 1.0), bos_el=(0.55, -0.1, 0.1, 0.4, -0.7, 0.5)),
                      dict(silah=("dik", 0.5, 0.12, -0.2, 0.05, 1.0), bos_el=(0.5, -0.1, 0.0, 0.4, -0.7, 0.5))),
            kosu=sorf, kosu_sure=0.9, ek={"geri": (lambda k, t, sure: sorf(k, t, sure, True), 1.1)}, yol=dict(git=0.75, don=1.0, yaklas=0.34, donus="geri"),
            deniz=dict(kay=0.3, boy=0.8, olum=DUS)),
    2: dict(bekleme=_bek(7.0, 1.0), siper=0.15, dayan=(0.4, 0.72, -0.05, -0.12, 1.0), darbe=darbe(1.0, (0.62, 0.0, -0.22, 0.5, -0.5, -0.6)), darbe_sure=1.5,
            olum=olum(dict(silah=("dik", 0.4, 0.72, -0.08, -0.1, 1.0), bos_el=(0.6, 0.05, -0.25, 0.5, -0.5, -0.6)), dict(silah=("dik", 0.4, 0.72, -0.14, -0.1, 1.0), bos_el=(0.6, 0.0, -0.2, 0.5, -0.5, -0.6))),
            deniz=dict(kalk=0.85, dolu=1.85, at=2.32, boy=1.0, olum=DUS)),
    3: dict(bekleme=_bek(8.0, 0.7), siper=0.15, darbe=darbe(0.0, (0.58, 0.0, -0.42, 0.5, -0.4, -0.75)), darbe_sure=1.5, dayan=(0.42, 0.45, -0.08, -0.1, 1.0),
            olum=olum(dict(silah=("dik", 0.42, 0.45, -0.1, -0.08, 1.0), bos_el=(0.6, 0.05, -0.2, 0.5, -0.5, -0.6)), dict(silah=("dik", 0.42, 0.45, -0.14, -0.08, 1.0), bos_el=(0.6, 0.0, -0.15, 0.5, -0.5, -0.6))),
            deniz=dict(kalk=1.12, dolu=2.2, at=2.6, boy=1.6, balina=True, olum=DUS)),
}
SALDIRI = {1: sapla, 2: kaldir, 3: vur}
