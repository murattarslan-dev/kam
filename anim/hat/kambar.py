"""Kambar'ın hareketleri. Tarif (Murat onayı, 23 Ara 2026): yılkının babası, bozkırın sakin bekçisi; sürüsüne el uzatılınca sel gibi akar.

Bekleyiş: kuruğu elinde dimdik, gözü rakipte; kuyruğunu savurur, ara ara ön toynağıyla toprağı eşeler.
Saldırı: kuruğunun ilmeğini başının üstünde çevirip rakibin boynuna atar, kendine çeker, şaha kalkıp toynaklarıyla iner, ipi çözüp bırakır.
Darbe: kalkanını kaldırır, toynakları toprakta geri kayar, burnundan soluyup başını silker.
Düşüş: mızrağına tutunur, önce ön dizleri sonra arkası çöker, yanına uzanır, rünleri birer birer söner.
Kara Tay Kambar yerinde duramaz, ilmeği ıskalar, dörtnala gelip arkasını döner ve çifte atar. Kambar Ata yere kök salmış gibi
bekler; mızrağını yere vurunca tozdan ve kökten bir yılkı kopar, rakibi çiğneyip geçer; düşerken dizlerinin üstünde kurumuş ağaç gibi kalır.

Oyunun çizdikleri (JSON):
  kement: dict(cevir, at, tut|dus, cek, gel, birak, topla): ilmeğin başın üstünde döndüğü, fırladığı, boyna geçtiği ya da yere düştüğü,
          rakibin çekildiği [baş, son], ne kadar geldiği (yolun payı), çözüldüğü ve kuruğa döndüğü an
  yilki: dict(vur, cik, var, bit): mızrağın yere değdiği, yılkının koptuğu, rakibe vardığı, dağıldığı an
  yesil: hareket -> [(an, güç)]: rünlerin parlaklığı;  kuru: hareket -> [(an, 0..1)]: kuruyup solan beden
"""
import math

import numpy as np

from cekirdek import CIK, DAL, YUMUSAK, ara_poz
from tulpar import AYAK, g, iz, kar, ornekle


def kos(k, t, sure):
    """Dörtnal: kuruk yerden kesik, ucu ileride; insan gövdesi rüzgâra yatar."""
    return k.tasi(k.kosu(t, sure), bel=(-6, 0, 0), ust=(-8, 0, 0), kafa=(8, 0, 0), silah=(0.3, 0.3, -0.1, 0.75, 0, 0.6), bos_el=(0.35, 0.4, -0.45, 0.7, 0.7, 0))


def don(t, t0, t1, tur):
    """Hızlanarak başlayan, tur kadar dönen açı (radyan)."""
    u = min(max((t - t0) / (t1 - t0), 0), 1)
    return 2 * math.pi * tur * (0.35 * u * u + 0.65 * u)


def cevir(k, a, egik=0.62):
    """Kuruk başın üstünde, ucu a açısında döner."""
    c, s = math.cos(a), math.sin(a)
    return (0.16 + 0.1 * c, 0.3 - 0.1 * s, 0.8, egik * c + 0.12, -egik * s, 1.0)


# ---------------------------------------------------------------- bekleyiş

def bekleme(esele=2, tay=0.0):
    def f(k, p, t, faz):
        s, h = k.m["bekleme"]["sure"], k.boy
        u = t / s
        if esele:  # ön toynağıyla toprağı eşeler
            w = g(u, 0.34, 0.4) - g(u, 0.62, 0.68)
            x = min(max((u - 0.36) / 0.28, 0), 1)
            c, d = w * (0.5 - 0.5 * math.cos(2 * math.pi * esele * x)), w * math.sin(2 * math.pi * esele * x)
            p["oL"] = p["oL"] + [0.13 * h * d, 0, 0.15 * h * c, 42 * c, 14 * c, 0, 0, 0]
            p["govde"] = p["govde"] + [-0.02 * h * w, -0.02 * h * w, -0.01 * h * w]
            p["kafa"] = p["kafa"] + [-3 * w, 0, 0]
        if tay:  # yerinde duramaz: ağırlığını değiştirir, ayak ayak tepinir, başını silker
            for a, f0 in (("oL", 0.02), ("oR", 0.1), ("oL", 0.18), ("aR", 0.24), ("aL", 0.8), ("oR", 0.86), ("oL", 0.94)):
                x = (u - f0) / 0.075
                if 0 < x < 1:
                    p[a] = p[a] + [0, 0, 0.2 * h * tay * math.sin(math.pi * x), 40 * math.sin(math.pi * x), 0, 0, 0, 0]
            y = abs(math.sin(2 * math.pi * 6 * u))
            p["govde"] = p["govde"] + [0, 0.02 * h * tay * math.sin(2 * math.pi * 3 * u), 0.02 * h * tay * y]
            z = g(u, 0.68, 0.7) - g(u, 0.76, 0.79)
            p["kafa"] = p["kafa"] + [5 * z, 9 * z * math.sin(2 * math.pi * 3 * (u - 0.68) / 0.11), 10 * z * math.sin(2 * math.pi * 3 * (u - 0.68) / 0.11)]
        z = g(u, 0.14, 0.16) - g(u, 0.2, 0.26)  # kuyruğunu bir yana savurur
        for i, a in enumerate(k.zincirler["kuyruk"]):
            p[a] = p[a] + [-6 * z, 0, (15 + 4 * i) * z * math.sin(2 * math.pi * 2 * (u - 0.14) / 0.12)]
    return f


# ---------------------------------------------------------------- saldırılar

def sah(k, a, b, egim=38, **e):
    """Şaha kalkmış at; a, b: iki ön toynağın yüksekliği (kalça boyu birimiyle)."""
    h = k.boy
    return k.P(govde=(-0.06 * h, 0, 0.19 * h), egim=(egim, 0, 0), gogus=(6, 0, 0), kuyruk=(-24, 0, 0),
               ayak=dict(oL=(0.12 * h, 0, a * h, 80, 0), oR=(0.2 * h, 0, b * h, 70, 0), a=(0.06 * h, 0, 0)), **e)


def kement(k):
    """Kambar: ilmek boynuna geçer, çeker, şaha kalkıp iner."""
    P, h = k.P, k.boy
    at, tut, cek, vur, birak, sure = 1.3, 1.56, (1.72, 2.3), 2.86, 3.12, 5.0
    hazir = dict(govde=(-0.02 * h, 0, -0.04 * h), egim=(1, 0, 0), ust=(5, 0, 6), bos_el=(0.3, 0.45, -0.45, 0.5, 0.8, 0.1))
    fir = P(govde=(0.08 * h, 0, -0.06 * h), egim=(-3, 0, 0), bel=(-6, 0, 6), ust=(-10, 0, 16), kafa=(4, 0, -14), silah=(0.86, 0.1, 0.32, 1, 0.02, 0.02), bos_el=(0.0, 0.5, -0.5, 0.2, 1, 0), kuyruk=(-12, 0, 0))
    ger = P(govde=(-0.02 * h, 0, -0.06 * h), bel=(4, 0, 0), ust=(4, 0, 4), kafa=(-4, 0, -4), silah=(0.72, 0.12, 0.12, 1, 0, 0.3), bos_el=(0.3, 0.4, -0.4, 0.6, 0.8, 0.1))
    asil = P(govde=(-0.2 * h, 0, -0.16 * h), egim=(5, 0, 0), bel=(11, 0, -6), ust=(13, 0, -22), kafa=(-14, 0, 18), silah=(0.2, 0.3, -0.05, 0.8, -0.12, 0.75), bos_el=(0.4, 0.3, -0.55, 0.8, 0.6, 0),
             kuyruk=(-20, 0, 0), ayak=dict(oL=(-0.05 * h, 0, 0), oR=(-0.2 * h, 0, 0), aL=(-0.02 * h, 0, 0), aR=(-0.14 * h, 0, 0)))
    yuk = dict(silah=(0.25, 0.4, 0.55, 0.75, -0.15, 0.9), bos_el=(0.35, 0.5, -0.4, 0.6, 0.8, 0))
    ezer = P(govde=(0.14 * h, 0, 0.12 * h), egim=(8, 0, 0), gogus=(-4, 0, 0), bel=(-6, 0, 0), ust=(-10, 0, 0), kafa=(-4, 0, 0), silah=(0.45, 0.35, 0.2, 0.9, -0.1, 0.55), bos_el=(0.25, 0.5, -0.5, 0.5, 0.9, 0), kuyruk=(14, 0, 0),
             ayak=dict(oL=(0.46 * h, 0, 0.42 * h, 0), oR=(0.54 * h, 0, 0.36 * h, 0), a=(0.02 * h, 0, 0.04 * h, 18)))
    otur = P(govde=(0.12 * h, 0, -0.13 * h), egim=(-7, 0, 0), gogus=(-4, 0, 0), bel=(-8, 0, 0), ust=(-14, 0, 0), kafa=(-2, 0, 0), silah=(0.5, 0.35, -0.05, 0.9, -0.1, 0.4), bos_el=(0.2, 0.5, -0.6, 0.4, 0.9, 0), kuyruk=(20, 0, 0),
             ayak=dict(oL=(0.32 * h, 0, 0), oR=(0.4 * h, 0, 0), a=(0.1 * h, 0, 0)))
    dik = P(silah=(0.3, 0.35, 0.25, 0.35, 0, 1), bos_el=(0.2, 0.4, -0.55, 0.4, 0.9, 0), ust=(3, 0, 0), kafa=(-3, 0, 0))

    def f(t):
        a = don(t, 0.32, at, 3)
        p = kar(P(), P(silah=cevir(k, a), kafa=(4, 0, 0), kuyruk=(-6, 0, 10 * math.sin(a)), **hazir), g(t, 0.05, 0.42))
        p = kar(p, fir, CIK(min(max((t - at + 0.1) / 0.24, 0), 1)))
        p = kar(p, ger, g(t, tut, cek[0]))
        p = kar(p, asil, g(t, cek[0], cek[0] + 0.3))
        r = 0.5 - 0.5 * math.cos(2 * math.pi * 2.6 * (t - 2.3))
        p = kar(p, kar(sah(k, 0.8, 1.02, bel=(-4, 0, 0), ust=(-4, 0, 0), kafa=(-4, 0, 0), **yuk), sah(k, 1.02, 0.84, bel=(-4, 0, 0), ust=(-4, 0, 0), kafa=(-4, 0, 0), **yuk), r), g(t, 2.24, 2.6))
        p = kar(p, ezer, DAL(min(max((t - vur + 0.2) / 0.2, 0), 1)))
        p = kar(p, otur, CIK(min(max((t - vur) / 0.13, 0), 1)))
        p = kar(p, dik, g(t, birak + 0.06, birak + 0.44))
        w = g(t, 3.5, 3.66) - g(t, 4.2, 4.36)  # adım adım yerine çekilir
        p = kar(p, k.tasi(k.kosu(-(t - 3.5), 0.62), silah=(0.3, 0.35, 0.25, 0.35, 0, 1), bos_el=(0.2, 0.4, -0.55, 0.4, 0.9, 0)), 0.62 * w)
        return kar(p, P(), g(t, 4.4, sure - 0.1))
    k.m["yol"] = dict(yaklas=1.0, iz=iz((0, 0, 0, 0), (2.2, 0, 0, 0), (2.6, 0.09, 0, 0), (vur, 0.17, 0, 0), (3.5, 0.17, 0, 0), (4.3, 0, 0, 0), (sure, 0, 0, 0)))
    k.m["kement"] = dict(cevir=0.3, at=at, tut=tut, cek=cek, gel=0.38, vur=vur, birak=birak, topla=birak + 0.5)
    k.m["yesil"] = {**k.m["yesil"], "saldiri": [(0, 1), (at, 1.5), (cek[1], 1.6), (vur, 2.4), (vur + 0.6, 1.2), (sure, 1)]}
    return ornekle(f, sure), sure, vur, []


def iska(k):
    """Kara Tay: ilmek boşa düşer, bir an bakakalır, dörtnala gelip arkasını döner, çifte atar, sekerek kaçar."""
    P, h = k.P, k.boy
    at, dus, kos0, kos1, vur, sure = 0.98, 1.3, 1.62, 2.2, 2.52, 4.3
    hazir = dict(govde=(0, 0, -0.03 * h), ust=(5, 0, 6), bos_el=(0.3, 0.55, -0.35, 0.5, 0.8, 0.1))
    fir = P(govde=(0.12 * h, 0, -0.07 * h), egim=(-5, 0, 0), bel=(-9, 0, 8), ust=(-14, 0, 20), kafa=(6, 0, -18), silah=(0.88, 0.0, 0.25, 1, 0.05, -0.1), bos_el=(-0.2, 0.6, -0.3, 0, 1, 0), kuyruk=(-20, 0, 0), ayak=dict(oL=(0.1 * h, 0, 0.0)))
    sas = P(govde=(-0.03 * h, 0, -0.02 * h), egim=(2, 0, 0), ust=(6, 0, 0), boyun=(6, 0, 0), kafa=(-14, 12, 14), silah=(0.6, 0.3, -0.1, 0.9, 0.1, 0.2), bos_el=(0.4, 0.6, -0.3, 0.6, 0.7, 0.3), kuyruk=(-10, 0, 0))
    kol = dict(silah=(0.0, 0.5, 0.35, 0.5, 0.1, 0.9), bos_el=(0.35, 0.4, -0.3, 0.8, 0.6, 0.1))
    one = P(govde=(0.1 * h, 0, -0.06 * h), egim=(-22, 0, 0), gogus=(-4, 0, 0), bel=(6, 0, 0), ust=(-2, 0, 0), kafa=(0, 0, 30), kuyruk=(24, 0, 0), dik=0.5, **kol,
            ayak=dict(o=(0.08 * h, 0, 0), a=(0.22 * h, 0, 0.6 * h, 60)))
    tep = P(govde=(0.0, 0, 0.1 * h), egim=(-33, 0, 0), gogus=(-3, 0, 0), bel=(10, 0, 10), ust=(2, 0, 20), boyun=(0, 0, 16), kafa=(0, 0, 40), kuyruk=(50, 0, 0), dik=0.5, **kol,
            ayak=dict(o=(0.06 * h, 0, 0), aL=(-0.64 * h, 0, 0.98 * h, 70), aR=(-0.58 * h, 0, 0.9 * h, 70)))
    cok = P(govde=(0, 0, -0.12 * h), ust=(-6, 0, 0), kafa=(2, 0, 10), **kol)

    def f(t):
        a = don(t, 0.18, at, 2.6)
        y = abs(math.sin(2 * math.pi * 2.5 * t))
        p = kar(P(), P(silah=cevir(k, a, 0.8), kafa=(4, 6 * math.sin(a), 0), kuyruk=(-10, 0, 14 * math.sin(a)), **hazir), g(t, 0.02, 0.28))
        w = g(t, 0.1, 0.3) - g(t, 0.84, 0.96)  # çevirirken yerinde tepinir
        for j, b in enumerate(("oL", "aR", "oR", "aL")):
            p[b] = p[b] + [0, 0, 0.13 * h * w * max(0, math.sin(2 * math.pi * 2.5 * t + (j // 2) * math.pi)), 0, 0, 0, 0, 0]
        p["govde"] = p["govde"] + [0, 0, 0.03 * h * w * y]
        p = kar(p, fir, CIK(min(max((t - at + 0.08) / 0.2, 0), 1)))
        p = kar(p, sas, g(t, dus - 0.02, dus + 0.14))
        q = k.tasi(k.kosu(t - kos0, 0.42), bel=(-8, 0, 0), ust=(-10, 0, 0), kafa=(10, 0, 0), **kol)
        p = kar(p, q, g(t, kos0 - 0.08, kos0 + 0.1))
        p = kar(p, one, g(t, kos1, kos1 + 0.2))
        p = kar(p, tep, DAL(min(max((t - vur + 0.12) / 0.12, 0), 1)))
        p = kar(p, cok, g(t, vur + 0.12, vur + 0.32))
        q = k.tasi(k.kosu(t - 2.8, 0.44), ust=(-6, 0, 0), kafa=(4, 0, 26 * (1 - g(t, 3.2, 3.5))), **kol)
        p = kar(p, q, g(t, 2.8, 2.92))
        p = kar(p, P(govde=(-0.03 * h, 0, -0.07 * h), egim=(3, 0, 0), silah=(0.3, 0.35, 0.25, 0.35, 0, 1)), g(t, 3.62, 3.82))
        return kar(p, P(), g(t, 3.84, sure - 0.06))
    k.m["yol"] = dict(yaklas=1.0, iz=iz((0, 0, 0, 0), (kos0, 0, 0, 0), (1.95, 0.3, -0.02, 0), (2.08, 0.44, -0.04, 25), (2.36, 0.52, 0, 180), (2.8, 0.52, 0, 180), (3.2, 0.24, 0.0, 180), (3.45, 0.04, 0, 190), (3.75, 0, 0, 360), (sure, 0, 0, 360)))
    k.m["kement"] = dict(cevir=0.15, at=at, dus=dus, birak=dus + 0.25, topla=dus + 0.6)
    k.m["yesil"] = {**k.m["yesil"], "saldiri": [(0, 1), (at, 1.3), (dus, 0.7), (vur, 2.2), (vur + 0.5, 1), (sure, 1)]}
    return ornekle(f, sure), sure, vur, []


def yilki(k):
    """Kambar Ata: yerinden kıpırdamaz; mızrağını kaldırıp yere vurur, yılkı topraktan kopar."""
    P, h = k.P, k.boy
    vur, sure = 1.3, 4.4
    x, y = k.m["dur_silah"][1:3]
    kal = P(govde=(-0.03 * h, 0, 0.015 * h), egim=(1.5, 0, 0), bel=(5, 0, 0), ust=(8, 0, 0), kafa=(-6, 0, 0), silah=(0.55, 0.22, 0.42, 0.04, 0, 1), bos_el=(0.15, 0.62, -0.45, 0.3, 1, 0.1), kuyruk=(-8, 0, 0))
    ind = P(govde=(0.02 * h, 0, -0.035 * h), egim=(-1.5, 0, 0), bel=(-6, 0, 0), ust=(-9, 0, 0), kafa=(6, 0, 0), silah=("dik", x, y, 0.03, 0, 1), bos_el=(0.1, 0.5, -0.65, 0.2, 1, 0), kuyruk=(10, 0, 0))
    buyur = P(ust=(-3, 0, 0), bel=(-2, 0, 0), kafa=(3, 0, 0), silah=("dik", x, y, 0.03, 0, 1), bos_el=(0.55, 0.5, -0.05, 0.75, 0.75, 0.1))

    def f(t):
        p = kar(P(), kal, g(t, 0.05, 0.85))
        p["govde"] = p["govde"] + [0, 0, 0.004 * h * math.sin(40 * t) * (g(t, 0.6, 0.9) - g(t, 1.1, 1.2))]
        p = kar(p, ind, DAL(min(max((t - 1.08) / (vur - 1.08), 0), 1)))
        p = kar(p, buyur, g(t, vur + 0.18, vur + 0.7))
        return kar(p, P(), g(t, 3.3, sure - 0.1))
    k.m["yilki"] = dict(vur=vur, cik=vur + 0.05, var=vur + 0.95, bit=vur + 1.9, yer=[x, -y])
    k.m["yesil"] = {**k.m["yesil"], "saldiri": [(0, 1), (0.9, 1.8), (vur, 3.0), (vur + 1.0, 1.9), (3.6, 1), (sure, 1)]}
    return ornekle(f, sure), sure, vur + 0.95, []


# ---------------------------------------------------------------- darbe

def darbe(guc=1.0, silk=1.0):
    def f(k):
        """Kalkanını kaldırır, toynakları toprakta geri kayar, burnundan soluyup başını silker, yerine yürür."""
        P, h, a = k.P, k.boy, guc
        siper = dict(bos_el=(0.55, 0.0, -0.32, 1, 0.12, 0.12))
        kay = lambda x: {b: (-x * h * a, 0, 0) for b in AYAK}  # noqa: E731
        mz = lambda x=0.0: dict(silah=("dik", k.m["dur_silah"][1] - x * h * a, k.m["dur_silah"][2], 0.12, 0, 1))  # noqa: E731
        d = 0.24
        return [
            (0, P(), YUMUSAK),
            (0.1, P(govde=(-0.02 * h, 0, -0.08 * h), egim=(-2, 0, 0), bel=(-5, 0, -10), ust=(-8, 0, -20), kafa=(-4, 0, 22), **siper, **mz()), CIK),
            (0.17, P(govde=(-0.08 * h * a, 0, -0.1 * h), egim=(4 * a, 0, 0), gogus=(2, 0, 0), bel=(4, 0, -8), ust=(4, 0, -16), kafa=(-8, 0, 20), **siper, **mz(0.03), ayak=kay(0.05)), CIK),
            (0.44, P(govde=(-(d + 0.06) * h * a, 0, -0.13 * h), egim=(3, 0, 0), bel=(-4, 0, -8), ust=(-6, 0, -16), kafa=(-4, 0, 20), kuyruk=(-16, 0, 0), **siper, **mz(d), ayak=kay(d)), YUMUSAK),
            (0.58, P(govde=(-d * h * a, 0, -0.06 * h), egim=(-1, 0, 0), bel=(-3, 0, -4), ust=(-5, 0, -8), boyun=(-8, 0, 0), kafa=(-10, 0, 8), bos_el=(0.42, 0.2, -0.45, 0.9, 0.4, 0.1), **mz(d), ayak=kay(d)), YUMUSAK),
            *[(0.58 + 0.09 * (i + 1), P(govde=(-d * h * a, 0, -0.03 * h), ust=(1, 0, -4), boyun=(4, 6 * y * silk, 4 * y * silk), kafa=(6, 12 * y * silk, 9 * y * silk), kuyruk=(-6, 0, -14 * y), bos_el=(0.35, 0.3, -0.5, 0.8, 0.55, 0.1), **mz(d), ayak=kay(d)), YUMUSAK)
              for i, y in enumerate((1, -1, 0.7, -0.4))],
            (1.1, P(govde=(-0.6 * d * h * a, 0, -0.02 * h), **mz(0.5 * d), ayak={"oL": (-0.3 * d * h * a, 0, 0.1 * h, 28), "aR": (-0.4 * d * h * a, 0, 0.08 * h, 22), "oR": (-d * h * a, 0, 0), "aL": (-d * h * a, 0, 0)}), YUMUSAK),
            (1.24, P(govde=(-0.25 * d * h * a, 0, -0.02 * h), ayak={"oL": (0, 0, 0), "aR": (0, 0, 0), "oR": (-0.4 * d * h * a, 0, 0.1 * h, 28), "aL": (-0.4 * d * h * a, 0, 0.08 * h, 22)}), YUMUSAK),
            (1.4, P(), YUMUSAK),
        ]
    return f


# ---------------------------------------------------------------- düşüş

def _diz(h, o=1.0, a=0.0):
    """Ön dizleri (o) ve arkası (a) kırılmış ayaklar."""
    return dict(o=(-0.24 * h * o, 0, 0.03 * h * o, 62 * o, 10 * o), a=(0.3 * h * a, 0, 0.03 * h * a, 14 * a, 0))


def olum(agir=1.0):
    def f(k):
        P, h, s = k.P, k.boy, k.s
        x, y = k.m["dur_silah"][1:3]
        on = lambda dx=0.12, ex=-0.12: dict(silah=("dik", x + dx, y - 0.04, ex, 0.0, 1))  # noqa: E731
        ust, alt = ("R", "L") if s < 0 else ("L", "R")
        z = -k.orta[2] + k.m.get("yan_en", 0.24)
        y0 = {a: k.isk.bas(("on4_" if a[0] == "o" else "ar4_") + a[1])[1] - k.orta[1] for a in AYAK}
        cb = k.m.get("cokus", 0.6)

        def yat(q, son):
            r = {}
            for a in AYAK:
                r[a] = ((0.02 if a[0] == "o" else 0.08) * h + (0.1 * h if a[1] == ust else -0.04 * h), (-0.55 if a[1] == ust else -0.25) * y0[a], (0.16 if a[0] == "o" else 0.1) * h * (1.2 - son), 30 if a[0] == "o" else 14, 20, q)
            return r
        yan = lambda a, zz=0.0, **e: dict(govde=(0, -s * 0.35 * h, z + zz * h), egim=(0, a * s, 0), dik=0, **e)  # noqa: E731
        c1 = dict(govde=(0.03 * h, 0, -0.32 * h), egim=(-15, 0, 0), gogus=(-4, 0, 0), ayak=_diz(h))
        c2 = dict(govde=(0.02 * h, 0, -cb * h), egim=(-2, 3 * s, 0), ayak=_diz(h, 1.05, 1.0))
        sark = dict(bos_el=(0.08, 0.3, -0.85, 0.2, 1, 0.1))
        kol = dict(silah=(0.45, 0.25, -0.55, 0.9, -0.2, 0.1), bos_el=(0.3, 0.12, -0.68, 0.12, 1, -0.05))
        l = [
            (0, P(), YUMUSAK),
            (0.1, P(govde=(-0.08 * h, 0, -0.03 * h), egim=(4, 0, -3), bel=(4, 0, -4), ust=(10, 0, -12), kafa=(-14, 8, 0), silah=("dik", x, y, 0, 0, 1), bos_el=(0.4, 0.6, 0.1, 0.8, 0.6, 0.3)), CIK),
            # mızrağına tutunur
            (0.5, P(govde=(-0.02 * h, 0, -0.08 * h), egim=(-2, 3, 0), bel=(-5, 0, 0), ust=(-8, 0, 6), kafa=(2, -6, -6), **on(), **sark, ayak=dict(oL=(0.08 * h, 0.03 * h, 0))), YUMUSAK),
            # önce ön dizleri
            (1.0, P(**c1, bel=(-6, 0, 0), ust=(-12, 0, 6), kafa=(-14, 0, -4), kuyruk=(-12, 0, 0), **on(), **sark), DAL),
            (1.12, P(**{**c1, "govde": (0.03 * h, 0, -0.3 * h)}, bel=(-7, 0, 0), ust=(-15, 0, 6), kafa=(-20, 0, -4), kuyruk=(-8, 0, 0), **on(), **sark), CIK),
            # "Yılkı... dağılmasın..."
            (1.65, P(**c1, bel=(2, 0, 0), ust=(3, 0, 2), kafa=(12, 0, 0), kuyruk=(-6, 0, 0), **on(), **sark), YUMUSAK),
            (2.3, P(**c1, bel=(3, 0, 0), ust=(4, 0, 0), kafa=(14, 0, 0), kuyruk=(-6, 0, 0), **on(), **sark), YUMUSAK),
            # sonra arkası çöker
            (2.8, P(**c2, bel=(-4, 0, 0), ust=(-10, 0, 4), kafa=(-8, 0, 0), kuyruk=(4, 0, 8), **on(0.4, -0.36), **sark), DAL),
            (2.92, P(**{**c2, "govde": (0.02 * h, 0, (-cb + 0.02) * h)}, bel=(-6, 0, 0), ust=(-14, 0, 4), kafa=(-16, 0, 0), kuyruk=(2, 0, 8), **on(0.4, -0.36), **sark), CIK),
            (3.3, P(**c2, bel=(-4, 4 * s, 0), ust=(-12, 6 * s, 0), kafa=(-18, 6 * s, 0), kuyruk=(2, 0, 6), silah=(0.55, 0.2, -0.4, 0.8, 0, 0.5), **sark), YUMUSAK),
            # yanına uzanır
            (3.85, P(**yan(76, 0.06), bel=(0, 4 * s, 0), ust=(-4, 2 * s, 0), boyun=(0, 12 * s, 0), kafa=(-4, 14 * s, 0), kuyruk=(0, 0, 10), ayak=yat(0.95, 0), **kol), DAL),
            (4.0, P(**yan(83, 0.02), bel=(-2, 4 * s, 0), ust=(-6, 4 * s, 0), boyun=(-4, -6 * s, 0), kafa=(-6, -8 * s, 0), kuyruk=(0, 0, -6), ayak=yat(1, 0.5), **kol), CIK),
            (4.5, P(**yan(87), bel=(-6, 4 * s, 0), ust=(-10, 4 * s, 0), boyun=(-6, 8 * s, 0), kafa=(-12, 10 * s, 0), kuyruk=(0, 0, -10), ayak=yat(1, 1), **kol), YUMUSAK),
            (5.2, None, YUMUSAK),
        ]
        return [(round(t * agir, 3), p, e) for t, p, e in l], round(5.2 * agir, 2), round(3.85 * agir, 2)
    return f


def kuruyan(k):
    """Kambar Ata: dizleri kök gibi yere iner, mızrağına yaslanır, başı eğilir; kurumuş ağaç gibi öyle kalır."""
    P, h = k.P, k.boy
    x, y = k.m["dur_silah"][1:3]
    cb = k.m.get("cokus", 0.6)
    on = lambda dx=0.0, ex=0.02: dict(silah=("dik", x + dx, y, ex, 0.0, 1))  # noqa: E731
    sark = dict(bos_el=(0.12, 0.3, -0.8, 0.3, 1, 0.05))
    c1 = dict(govde=(0.02 * h, 0, -0.32 * h), egim=(-14, 0, 0), gogus=(-4, 0, 0), ayak=_diz(h))
    c2 = dict(govde=(0.02 * h, 0, -cb * h), egim=(-1, 0, 0), ayak=_diz(h, 1.05, 1.0))
    l = [
        (0, P(), YUMUSAK),
        (0.14, P(govde=(-0.05 * h, 0, -0.02 * h), egim=(2, 0, -2), bel=(3, 0, -3), ust=(7, 0, -8), kafa=(-10, 5, 0), **on(), bos_el=(0.35, 0.55, -0.1, 0.8, 0.6, 0.2)), CIK),
        (0.7, P(govde=(0, 0, -0.06 * h), egim=(-2, 2, 0), bel=(-4, 0, 0), ust=(-6, 0, 4), kafa=(0, -4, -4), **on(), **sark), YUMUSAK),
        (1.35, P(**c1, bel=(-4, 0, 0), ust=(-8, 0, 3), kafa=(-10, 0, 0), kuyruk=(-10, 0, 0), **on(), **sark), DAL),
        (1.5, P(**{**c1, "govde": (0.02 * h, 0, -0.305 * h)}, bel=(-5, 0, 0), ust=(-10, 0, 3), kafa=(-14, 0, 0), kuyruk=(-8, 0, 0), **on(), **sark), CIK),
        (2.05, P(**c1, bel=(2, 0, 0), ust=(3, 0, 0), kafa=(9, 0, 0), kuyruk=(-6, 0, 0), **on(0.1, -0.1), **sark), YUMUSAK),
        (2.75, P(**c1, bel=(2, 0, 0), ust=(3, 0, 0), kafa=(10, 0, 0), kuyruk=(-6, 0, 0), **on(), **sark), YUMUSAK),
        (3.4, P(**c2, bel=(-2, 0, 0), ust=(-6, 0, 0), kafa=(-6, 0, 0), kuyruk=(6, 0, 0), **on(0.38, -0.34), **sark), DAL),
        (3.55, P(**{**c2, "govde": (0.02 * h, 0, (-cb + 0.015) * h)}, bel=(-3, 0, 0), ust=(-9, 0, 0), kafa=(-12, 0, 0), kuyruk=(4, 0, 0), **on(0.38, -0.34), **sark), CIK),
        (4.4, P(**c2, bel=(-4, 0, 0), ust=(-13, 0, 2), boyun=(-8, 0, 0), kafa=(-20, 0, 0), kuyruk=(4, 0, 0), **on(0.38, -0.34), **sark), YUMUSAK),
        (5.4, None, YUMUSAK)]
    return ornekle(lambda t: dict(ara_poz(l, t)), 5.4), 5.4, 3.4


SALDIRI = {1: iska, 2: kement, 3: yilki}
_sonen = lambda a: [(0, 1), (0.1 * a, 1.7), (0.5 * a, 0.9), (1.65 * a, 1.0), (2.3 * a, 0.95), (4.9 * a, 0)]  # noqa: E731
EK = {
    1: dict(siper=0.1, kement_yer=0.85, kosu=kos, taban=0.04, bekleme=dict(sure=4.8, canli=1.6, savur=10, hareket=bekleme(0, 1.0)), darbe=darbe(1.35, 1.3), darbe_sure=1.4, olum=olum(0.94), kosu_sure=0.46, yesil={"olum": _sonen(0.94)}),
    2: dict(siper=0.1, kement_yer=0.78, kosu=kos, taban=0.04, bekleme=dict(sure=6.4, canli=1.0, savur=9, hareket=bekleme(2)), darbe=darbe(1.0), darbe_sure=1.4, olum=olum(), kosu_sure=0.52, yesil={"olum": _sonen(1)}),
    3: dict(siper=0.1, kosu=kos, taban=0.04, bekleme=dict(sure=8.0, canli=0.35, savur=5, hareket=bekleme(0)), darbe=darbe(0.45, 0.6), darbe_sure=1.4, olum=kuruyan, kosu_sure=0.56,
            yesil={"olum": _sonen(1.04)}, kuru={"olum": [(0, 0), (3.2, 0), (5.2, 1)]}),
}
