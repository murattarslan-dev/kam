"""Itbarak'ın hareketleri. Tarif (Murat onayı, 23 Ara 2026): it başlı, demir giyimli sürü savaşçısı; dişini geçirince bırakmaz.

Beklerken havayı koklar, kulakları seğirir, dişlerini gösterip hırlar. Alçaktan koşup palasıyla bir kez biçer, omza dişlerini
geçirip başını sağa sola silkeler, gözünü rakipten ayırmadan geri çekilir. Darbede başı yana savrulur, hemen yeniden hırlar.
Düşerken palası elinden kayar, diz çöküp sürüsüne son kez ulur, cevap gelmeyince yan devrilip kıvrılır.
İt Oğlan acemidir: bıçağı ıskalar, dişiyle yakalar. Barak Han iki eli baltasında dimdik bekler; uluyunca iki yanından gölge
itler fırlayıp rakibi tutar, baltasını tepeden indirir; düşerken baltasına yaslanıp çöker.

Oyun çizer:
  kap: dict(at, birak, sal): dişleri bu süre rakiptedir, rakip silkelemeyle birlikte sarsılır (sal: [(an, -1..1)])
  golge: dict(cik, var, birak): gölge itlerin fırladığı, rakibi kaptığı, dumana karıştığı an
"""
import math

import numpy as np

from bayanay import kulak
from cekirdek import CIK, DAL, YUMUSAK, ara_poz
from tulpar import g, iz, kar, ornekle

TAU = 2 * math.pi
SAKLA = (-0.55, 0.45, -0.45, -0.6, 0.35, -0.5)  # koşarken pala arkada, yere yakın


def agiz(k, p, a):
    """Çene: 0 kapalı, 1 modeldeki açıklık."""
    p["cene"] = p["cene"] + np.array([(1 - a) * k.m["kapali"], 0, 0])
    return p


def kuyruk(k, p, egim=0.0, cevir=0.0):
    for a in k.zincirler["kuyruk"]:
        p[a] = p[a] + np.array([egim, 0, cevir], float) / 2
    return p


def hirla(t, guc=1.0):
    """Hırlarken çenesinin titremesi."""
    return guc * (0.72 + 0.1 * math.sin(t * 47) + 0.06 * math.sin(t * 71))


def bekleme(dik=False):
    def f(k, p, t, f):
        """Havayı koklar, kulakları ayrı ayrı seğirir, dişlerini gösterip hırlar; kuyruğu ağır ağır sallanır."""
        s = k.m["bekleme"]["sure"]
        u = t / s
        w = lambda a, b, c, d: g(u, a, b) - g(u, c, d)  # noqa: E731
        kok, hir = w(0.08, 0.14, 0.32, 0.4), w(0.52, 0.58, 0.8, 0.9)
        solu = kok * abs(math.sin(math.pi * 10 * u)) ** 3
        az = 0.4 if dik else 1.0
        p["kafa"] = p["kafa"] + [9 * kok * az + 4 * solu + (6 + 2 * dik) * hir + 4, 0, 9 * az * kok * math.sin(TAU * (u - 0.08) / 0.32)]
        p["boyun"] = p["boyun"] + [5 * kok * az + 2, 0, 0]
        p["gogus"] = p["gogus"] + [2 * kok * az - 5 * hir * az, 0, 0]
        p["govde"] = p["govde"] + [0.03 * hir * az, 0, -0.03 * hir * az]
        seg = lambda a: w(a, a + 0.012, a + 0.014, a + 0.035)  # noqa: E731
        kulak(k, p, (-20 * hir - 8 * seg(0.2), -30 * (seg(0.2) + seg(0.44))), (-20 * hir - 8 * seg(0.27), -30 * (seg(0.27) + seg(0.47))))
        agiz(k, p, (0.12 if dik else 0.3) * (1 - kok) * (1 - hir) + 0.05 * kok + hir * hirla(t, 1.0))
        kuyruk(k, p, 5 * hir, 16 * math.sin(TAU * u * 2))
    return f


def kos(k, t, sure=0.56, silah=SAKLA):
    """Yere yakın, öne uzanmış koşu; başı rakibin hizasında."""
    p = k.kosu(t, sure)
    p["govde"] = p["govde"] + [0.04, 0, -0.07]
    for a, v in (("kalca", -8), ("bel", -6), ("gogus", -10), ("boyun", 10), ("kafa", 12)):
        p[a] = p[a] + [v, 0, 0]
    if silah:
        p["tut_L" if k.s > 0 else "tut_R"] = k.el(k.s, silah)
    kulak(k, p, (-28, 0), (-28, 0))
    return agiz(k, kuyruk(k, p, -26, 8 * math.sin(TAU * t / sure)), 0.6)


def cekil(k, t, sure=0.8, boy=0.2, **poz):
    """Yüzü rakipte, adım adım geri çekilir."""
    f = TAU * t / sure

    def ayak(u):
        kalk = max(0, math.sin(u))
        return (boy * math.cos(u), 0, 0.5 * boy * kalk, 20 * kalk, 0, 0)
    c, s = math.cos(f), math.sin(f)
    p = k.P(**{**dict(govde=(0, 0.03 * s, -0.09 + 0.02 * abs(s)), kalca=(-5, 3 * s, 5 * c), bel=(-4, 0, -4 * c), gogus=(-8, -2 * s, -5 * c), kafa=(14, 0, 4 * c),
                      ayakS=ayak(f + math.pi), ayakB=ayak(f)), **poz})
    kulak(k, p, (-18, 0), (-18, 0))
    return agiz(k, kuyruk(k, p, 6, 14 * math.sin(f)), hirla(t))


def silkele(t, a, b, tur=3):
    """Dişleri rakipteyken başın savruluşu: -1..1, giderek sönmez, sonunda çekip bırakır."""
    if not a < t < b:
        return 0.0
    u = (t - a) / (b - a)
    return math.sin(TAU * tur * u) * min(1, u * 8, (1 - u) * 6)


YANDAN = (0.64, 0.31, -40)  # rakibin yanından ısırır: başı ve dişleri iki taraftan da görünür
ISIR = dict(ayakB=(0.42, 0, 0), ayakS=(0.02, 0, 0.03, 26))


def isirik(P, at, son):
    """Boynunu uzatıp omza atılır; boş eliyle tutunur. Anahtarlar: açılış, kapanış, tutuş, çekip bırakma."""
    tut = dict(bos_el=(0.85, 0.05, 0.12, 0.8, -0.2, -0.4), silah=(-0.35, 0.65, -0.35, -0.2, 0.6, -0.6), **ISIR)
    return [
        (at - 0.15, P(govde=(-0.04, 0, -0.1), kalca=(4, 0, 0), bel=(5, 0, 0), gogus=(10, 0, 0), kafa=(26, 0, 0), bos_el=(0.5, 0.45, 0.2, 0.7, 0.2, 0.5), silah=(-0.3, 0.7, -0.3, -0.2, 0.7, -0.5),
                      ayakB=(0.3, 0, 0.08, 10), ayakS=(0.02, 0, 0, 10)), YUMUSAK),
        (at, P(govde=(0.32, 0, 0.0), kalca=(-9, 0, 0), bel=(-6, 0, 0), gogus=(-8, 0, 0), kafa=(4, 10, 0), **tut), DAL),
        (at + 0.08, P(govde=(0.33, 0, -0.03), kalca=(-10, 0, 0), bel=(-7, 0, 0), gogus=(-9, 0, 0), kafa=(-4, 14, 0), **tut), CIK),
        (son - 0.08, P(govde=(0.26, 0, -0.07), kalca=(-7, 0, 0), bel=(-5, 0, 0), gogus=(-7, 0, 0), kafa=(0, 10, 0), **tut), YUMUSAK),
        (son + 0.08, P(govde=(0.0, 0, -0.13), kalca=(2, 0, 0), bel=(2, 0, 0), gogus=(4, 0, 8), kafa=(14, 0, -16), bos_el=(0.45, 0.4, -0.2, 0.7, 0.1, 0.1), silah=(-0.3, 0.6, -0.4, 0.1, 0.6, -0.6),
                       ayakB=(0.24, 0, 0), ayakS=(0.02, 0, 0)), CIK),
    ]


def kapis(k, duz, kos0, kos1, at, son, cek1, sure, acik):
    """Koşu + anahtar pozlar + ısırık + geri çekilme. acik: [(an, çene)]."""
    ka, kb = zip(*acik)

    def p(t):
        q = dict(ara_poz(duz, t))
        if t <= son + 0.1:
            kulak(k, q, (-26 * g(t, 0, 0.25), 0), (-26 * g(t, 0, 0.25), 0))
            agiz(k, q, float(np.interp(t, ka, kb)) + (0.12 * math.sin(t * 47) if t < kos0 + 0.1 else 0))
            kuyruk(k, q, -14 * g(t, 0.1, 0.4), 0)
        else:
            kulak(k, q, (-18, 0), (-18, 0))
            agiz(k, q, hirla(t))
        w = g(t, kos0, kos0 + 0.14) * (1 - g(t, kos1 - 0.12, kos1 + 0.04))
        if w > 0:
            q = kar(q, kos(k, t - kos0), w)
        x = silkele(t, at + 0.12, son)
        # ısırığı belli eden kendi başıdır: boynundan savrulur, göğsü ve beli ardından gelir
        y = silkele(t - 0.04, at + 0.12, son)
        q["kafa"] = q["kafa"] + [0, 26 * x, 40 * x]
        q["boyun"] = q["boyun"] + [0, 6 * x, 26 * x]
        q["gogus"] = q["gogus"] + [0, 5 * y, 15 * y]
        q["bel"] = q["bel"] + [0, 0, 7 * y]
        kuyruk(k, q, 0, -34 * x)
        w = g(t, son + 0.05, son + 0.3) * (1 - g(t, cek1 - 0.15, cek1 + 0.1))
        if w > 0:
            q = kar(q, cekil(k, t - son), w)
        w = g(t, cek1 - 0.1, sure)
        return kar(q, dinlen(k), w)
    s = [round(at + 0.12 + i / 30, 3) for i in range(round((son - at - 0.12) * 30) + 1)]
    k.m["kap"] = dict(at=at, birak=son, sal=[(t, round(silkele(t, at + 0.12, son), 3)) for t in s])
    return ornekle(p, sure), sure


def dinlen(k):
    """Bekleyişin ilk karesi: saldırı ve darbe buraya döner."""
    p = k.bekleme(0.0, k.m["bekleme"]["sure"])
    return p


def bicme(k):
    """Itbarak: alçaktan koşar, palasıyla yandan bir kez biçer, omza atılıp silkeler, geri çekilir."""
    P = k.P
    bic, at, son, cek1, sure = 1.16, 1.66, 2.7, 3.95, 4.25
    don = dict(ayakS=(-0.05, 0.05, 0), ayakB=(0.28, 0.04, 0))
    duz = [
        (0, dinlen(k), YUMUSAK),
        (0.3, P(govde=(-0.12, 0, -0.17), kalca=(-4, 0, 8), bel=(-6, 0, 4), gogus=(-10, 0, 6), kafa=(20, 0, -12), silah=SAKLA, bos_el=(0.45, 0.4, -0.45, 0.7, 0.1, -0.3)), YUMUSAK),
        (1.0, P(govde=(-0.02, 0.03, -0.14), kalca=(-2, 0, 20), bel=(-2, 0, 13), gogus=(-4, 0, 22), kafa=(12, 0, -44), silah=(-0.5, 0.75, 0.1, -0.7, 0.6, 0.35), bos_el=(0.55, 0.1, -0.1, 0.8, -0.1, 0.1),
                ayakS=(-0.05, 0.05, 0), ayakB=(0.2, 0.04, 0.06, 8)), YUMUSAK),
        (bic, P(govde=(0.14, 0, -0.2), kalca=(-9, 0, -8), bel=(-6, 0, -6), gogus=(-10, 0, -10), kafa=(14, 0, 16), silah=(0.9, 0.3, -0.12, 0.95, 0.15, 0.0), bos_el=(-0.2, 0.6, -0.3, 0, 0.7, -0.3), **don), DAL),
        (bic + 0.1, P(govde=(0.16, 0, -0.21), kalca=(-9, 0, -22), bel=(-6, 0, -14), gogus=(-9, 0, -22), kafa=(12, 0, 40), silah=(0.45, -0.5, -0.1, 0.3, -0.95, 0.1), bos_el=(-0.4, 0.6, -0.25, -0.2, 0.7, -0.3), **don), CIK),
        (bic + 0.22, P(govde=(0.12, 0, -0.18), kalca=(-7, 0, -20), bel=(-5, 0, -12), gogus=(-7, 0, -18), kafa=(14, 0, 36), silah=(0.4, -0.4, -0.2, 0.3, -0.9, -0.1), bos_el=(-0.2, 0.6, -0.25, 0, 0.7, -0.2), **don), YUMUSAK),
        *isirik(P, at, son), (sure, dinlen(k), YUMUSAK)]
    k.m["yol"] = dict(yaklas=1.0, iz=iz((0, 0, 0, 0), (0.35, 0, 0, 0), (1.05, 0.47, 0.1, -12), (bic + 0.12, 0.49, 0.12, -15), (at, *YANDAN), (son, *YANDAN), (son + 0.2, 0.57, 0.26, -38), (cek1, 0, 0, 0), (sure, 0, 0, 0)))
    a = [(0, 0.3), (0.2, 0.8), (0.9, 0.6), (bic, 0.95), (at - 0.24, 0.6), (at - 0.13, 1.5), (at - 0.03, 1.5), (at + 0.05, 0.42), (son, 0.42), (son + 0.1, 0.9)]
    return *kapis(k, duz, 0.32, 1.02, at, son, cek1, sure, a), bic + 0.03, []


def kapma(k):
    """İt Oğlan: aceleyle koşar, bıçağı boşa savurup dengesini yitirir, son anda dişiyle yakalar."""
    P = k.P
    bos, at, son, cek1, sure = 0.88, 1.5, 2.35, 3.3, 3.6
    duz = [
        (0, dinlen(k), YUMUSAK),
        (0.18, P(govde=(-0.1, 0, -0.16), kalca=(-4, 0, 6), gogus=(-8, 0, 6), kafa=(16, 0, -10), silah=SAKLA, bos_el=(0.45, 0.4, -0.4, 0.7, 0.1, -0.3)), YUMUSAK),
        (0.74, P(govde=(-0.02, 0, -0.04), kalca=(4, 0, 14), bel=(4, 0, 8), gogus=(8, 0, 16), kafa=(4, 0, -28), silah=(-0.2, 0.5, 0.75, -0.6, 0.3, 0.7), bos_el=(0.6, 0.2, 0.0, 0.8, 0, 0.2), ayakB=(0.24, 0, 0.1, 10)), YUMUSAK),
        (bos, P(govde=(0.16, 0, -0.16), kalca=(-12, 0, -14), bel=(-9, 0, -10), gogus=(-14, 0, -18), kafa=(18, 0, 26), silah=(0.7, -0.1, -0.35, 0.7, -0.4, -0.6), bos_el=(-0.4, 0.7, 0, -0.3, 0.8, 0), ayakB=(0.34, 0, 0), ayakS=(0, 0, 0.03, 24)), DAL),
        # hızını alamaz, kendi etrafında savrulup tökezler
        (bos + 0.14, P(govde=(0.24, -0.06, -0.24), kalca=(-14, -8, -30), bel=(-10, -4, -16), gogus=(-16, -4, -26), kafa=(14, 0, 34), silah=(0.1, -0.55, -0.6, -0.2, -0.9, -0.4), bos_el=(-0.4, 0.8, 0.3, -0.3, 0.8, 0.4),
                       ayakB=(0.36, 0, 0), ayakS=(0.16, 0, 0.14, 26)), CIK),
        (bos + 0.34, P(govde=(0.2, 0.05, -0.14), kalca=(-6, 8, -10), bel=(-4, 4, -4), gogus=(-4, 4, -4), kafa=(8, -4, 14), silah=(0.0, 0.6, -0.4, 0.1, 0.8, -0.4), bos_el=(0.2, 0.85, 0.25, 0.3, 0.8, 0.3),
                       ayakB=(0.36, 0, 0), ayakS=(0.3, 0.06, 0)), YUMUSAK),
        *isirik(P, at, son), (sure, dinlen(k), YUMUSAK)]
    k.m["yol"] = dict(yaklas=1.0, iz=iz((0, 0, 0, 0), (0.2, 0, 0, 0), (0.78, 0.42, 0.06, -8), (bos + 0.3, 0.5, 0.16, -22), (at - 0.15, 0.53, 0.19, -30), (at, *YANDAN), (son, *YANDAN), (son + 0.2, 0.57, 0.26, -38), (cek1, 0, 0, 0), (sure, 0, 0, 0)))
    a = [(0, 0.3), (0.15, 0.8), (0.7, 0.6), (bos, 1.0), (bos + 0.3, 0.3), (at - 0.24, 0.6), (at - 0.13, 1.5), (at - 0.03, 1.5), (at + 0.05, 0.42), (son, 0.42), (son + 0.1, 0.9)]
    return *kapis(k, duz, 0.18, 0.74, at, son, cek1, sure, a), at, []


def ulut(k, p, w, t, acik=1.9):
    """Başını göğe kaldırıp ulur: sesi göğsünden titreyerek çıkar."""
    ti = 1.2 * math.sin(t * 38) * w
    for a, v in (("bel", 3), ("gogus", 9), ("boyun", 22), ("kafa", 30)):
        p[a] = p[a] + [v * w + (ti if a == "kafa" else 0), 0, 0]
    kulak(k, p, (-34 * w, 0), (-34 * w, 0))
    return p


def agir(k, t, sure, boy=0.24, **poz):
    """Barak Han'ın ağır adımı: her adımda gövde basan ayağın üstüne oturur."""
    f = -TAU * t / sure

    def ayak(u):
        kalk = max(0, math.sin(u))
        return (boy * math.cos(u), 0, 0.42 * boy * kalk, 24 * kalk + 6 * max(0, -math.cos(u)), 0, 0)
    c, s = math.cos(f), math.sin(f)
    bas = abs(s) ** 0.6
    return k.P(**{**dict(govde=(0.02, 0.04 * s, -0.07 + 0.04 * bas), kalca=(-2, 4 * s, 6 * c), bel=(-3, -2 * s, -5 * c), gogus=(-4, -3 * s, -6 * c), kafa=(8, 0, 5 * c),
                         ayakS=ayak(f + math.pi), ayakB=ayak(f)), **poz})


OMUZDA = (0.5, 0.0, -0.15, 0.25, 0.55, 0.8)  # balta gövdesinin önünde çapraz, ağzı omzunun üstünde


def surek(k):
    """Barak Han: ulur, gölge itler rakibi tutar; ağır ağır gelip baltasını tepeden indirir, yüzünü dönmeden yerine döner."""
    P = k.P
    ulu, kal, git, var, vur, don, son, sure = 0.35, 1.45, 1.7, 3.15, 3.75, 4.35, 5.75, 6.3
    ger = dict(ayakS=(-0.05, 0.04, 0), ayakB=(0.24, 0.04, 0))
    duz = [
        (0, dinlen(k), YUMUSAK), (kal - 0.1, dinlen(k), YUMUSAK),
        (git + 0.1, P(govde=(-0.02, 0, -0.03), gogus=(2, 0, 4), silah=OMUZDA), YUMUSAK),
        (var, P(govde=(-0.02, 0, -0.06), kalca=(0, 0, 6), gogus=(0, 0, 8), kafa=(6, 0, -8), silah=OMUZDA, **ger), YUMUSAK),
        (vur - 0.2, P(govde=(-0.09, 0, 0.02), kalca=(8, 0, 3), bel=(8, 0, 2), gogus=(14, 0, 4), kafa=(-12, 0, -4), silah=(0.18, -0.25, 0.85, -0.7, -0.05, 0.7), ayakS=(-0.05, 0.04, 0), ayakB=(0.2, 0.04, 0.08, 8)), YUMUSAK),
        (vur - 0.12, P(govde=(-0.09, 0, 0.03), kalca=(9, 0, 3), bel=(9, 0, 2), gogus=(16, 0, 4), kafa=(-14, 0, -4), silah=(0.14, -0.25, 0.87, -0.8, -0.05, 0.55), ayakS=(-0.05, 0.04, 0), ayakB=(0.2, 0.04, 0.08, 8)), YUMUSAK),
        (vur, P(govde=(0.2, 0, -0.17), kalca=(-15, 0, 0), bel=(-11, 0, 0), gogus=(-17, 0, 0), kafa=(28, 0, 0), silah=(0.78, -0.28, 0.0, 0.95, 0, -0.25), **ger), DAL),
        (vur + 0.08, P(govde=(0.23, 0, -0.24), kalca=(-19, 0, 0), bel=(-14, 0, 0), gogus=(-22, 0, 0), kafa=(36, 0, 0), silah=(0.72, -0.28, -0.25, 0.88, 0, -0.45), **ger), CIK),
        (vur + 0.35, P(govde=(0.2, 0, -0.21), kalca=(-16, 0, 0), bel=(-12, 0, 0), gogus=(-18, 0, 0), kafa=(32, 0, 0), silah=(0.7, -0.28, -0.25, 0.88, 0, -0.45), **ger), YUMUSAK),
        (don, P(govde=(0.02, 0, -0.06), gogus=(0, 0, 4), kafa=(6, 0, -4), silah=OMUZDA, **ger), YUMUSAK),
        (son, P(govde=(-0.02, 0, -0.03), silah=OMUZDA), YUMUSAK), (sure, dinlen(k), YUMUSAK)]

    def p(t):
        q = dict(ara_poz(duz, t))
        w = g(t, git - 0.05, git + 0.25) * (1 - g(t, var - 0.25, var))
        if w > 0:
            q = kar(q, agir(k, t - git, 0.95, silah=OMUZDA), w)
        w = g(t, don - 0.05, don + 0.25) * (1 - g(t, son - 0.25, son))
        if w > 0:
            q = kar(q, agir(k, don - t, 0.95, boy=0.2, silah=OMUZDA), w)
        u = g(t, 0.05, ulu) * (1 - g(t, 1.1, kal))
        ulut(k, q, u, t)
        ac = max(1.9 * u, 0.12 + 1.5 * (g(t, vur - 0.3, vur - 0.05) - g(t, vur + 0.3, vur + 0.6)))
        # ilk ve son kare bekleyişle aynı çeneyi taşır
        e = 1 - g(t, 0, 0.1) + g(t, son, sure)
        agiz(k, q, ac * (1 - e) + e)
        return q
    k.m["yol"] = dict(yaklas=1.0, iz=iz((0, 0, 0, 0), (git, 0, 0, 0), (var, 0.45, 0, 0), (don, 0.45, 0, 0), (son, 0, 0, 0), (sure, 0, 0, 0)))
    k.m["golge"] = dict(cik=0.55, var=1.35, birak=round(vur + 0.2, 2))
    return ornekle(p, sure), sure, vur + 0.05, []


def darbe(guc=1.0, dik=False):
    def f(k):
        """Başı yana savrulur, hemen dişlerini gösterip rakibe döner."""
        P, u = k.P, guc
        ek = {} if dik else dict(silah=("+", (-0.1, 0.12, 0.05), (-0.2, 0.2, 0)), bos_el=("+", (0.05, 0.15, 0.15), (0.1, 0.3, 0.2)))
        l = [
            (0, dinlen(k), YUMUSAK),
            (0.09, P(govde=(-0.07 * u, -0.02, -0.03), kalca=(5 * u, 0, -5), bel=(4 * u, 2, -5), gogus=(7 * u, 4, -14 * u), kafa=(4, 16 * u, -46 * u), **ek), CIK),
            (0.24, P(govde=(-0.1 * u, -0.02, -0.08), kalca=(2, 0, -7), bel=(0, 2, -5), gogus=(-2, 4, -14 * u), kafa=(6, 12 * u, -38 * u), **ek), YUMUSAK),
            (0.46, P(govde=(-0.03 * u, 0, -0.12), kalca=(-5, 0, 2), bel=(-4, 0, 2), gogus=(-9, 0, 4), kafa=(16, 0, 4), ayakS=(-0.06, 0, 0)), DAL),
            (0.95, P(govde=(0.0, 0, -0.1), kalca=(-5, 0, 2), bel=(-4, 0, 1), gogus=(-9, 0, 2), kafa=(17, 0, 0), ayakS=(-0.06, 0, 0)), YUMUSAK),
            (1.25, dinlen(k), YUMUSAK)]

        def p(t):
            q = dict(ara_poz(l, t))
            w = g(t, 0, 0.08) * (1 - g(t, 0.95, 1.25))
            kulak(k, q, (-30 * w, 0), (-30 * w, 0))
            h = g(t, 0.34, 0.44)
            agiz(k, q, (1 - w) + w * ((0.75 * (1 - g(t, 0.12, 0.3)) + 0.1) * (1 - h) + h * (hirla(t) + 0.4 * (g(t, 0.38, 0.46) - g(t, 0.5, 0.7)))))
            return kuyruk(k, q, 10 * w, 24 * (g(t, 0.02, 0.12) - g(t, 0.2, 0.5)))
        return ornekle(p, 1.25)
    return f


def olum(agirlik=1.0):
    def f(k):
        """Palası düşer, diz çöker, sürüsüne ulur; kulak kesilir, cevap gelmez, yan devrilip kıvrılır."""
        P, h, a = k.P, k.hz, agirlik
        diz = dict(ayakS=(-0.42 * h, 0.02, 0.06, 58), ayakB=(-0.42 * h, 0.02, 0.06, 58))
        kol = dict(silah=(0.15, 0.3, -0.85, 0.2, 0.1, -0.95), bos_el=(0.15, 0.3, -0.85, 0.2, 0.1, -0.95))
        yat = dict(govde=(-0.05, 0.38 * h, -h + 0.04), kalca=(-4, 82, 12), bel=(-20, -2, 4), gogus=(-24, 0, 4),
                   ayakS=(0.34, -0.3, 0.3, 30, 20, 1), ayakB=(0.5, -0.46, 0.3, 30, 20, 1))
        ic = dict(silah=(0.55, -0.1, -0.3, 0.3, -0.7, 0.5), bos_el=(0.6, -0.25, -0.4, 0.3, -0.7, 0.4))
        dz, u0, u1, dus, son = 1.15 * a, 1.65 * a, 2.75 * a, 4.1 * a, 5.1 * a
        l = [
            (0, dinlen(k), YUMUSAK),
            (0.1, P(govde=(-0.1, 0, -0.04), kalca=(7, 0, -5), bel=(6, 0, -4), gogus=(12, 4, -10), kafa=(-10, 10, -24), silah=("+", (0.1, 0.15, 0.1), (0.2, 0.2, 0)), bos_el=("+", (0.15, 0.2, 0.2), (0.3, 0.3, 0.2))), CIK),
            (0.5 * a, P(govde=(-0.12, 0.05, -0.1), kalca=(0, 5, 0), bel=(-6, 4, 0), gogus=(-12, 5, 4), kafa=(4, 6, 6), silah=(0.15, 0.4, -0.75, 0.3, 0.2, -0.9), bos_el=(0.4, -0.25, -0.4, 0.2, -0.95, 0.1), ayakS=(-0.12, 0, 0)), YUMUSAK),
            (dz - 0.1, P(govde=(-0.02, 0, -0.42 * h), kalca=(-2, 0, 0), bel=(-8, 0, 0), gogus=(-16, 0, 0), kafa=(-8, 0, 0), **kol, **diz), DAL),
            (dz, P(govde=(-0.02, 0, -0.4 * h), kalca=(-3, 0, 0), bel=(-10, 0, 0), gogus=(-19, 0, 0), kafa=(-12, 0, 0), **kol, **diz), CIK),
            (u0, P(govde=(-0.04, 0, -0.42 * h), kalca=(6, 0, 0), bel=(6, 0, 0), gogus=(12, 0, 0), kafa=(14, 0, 0), **kol, **diz), YUMUSAK),
            (u1, P(govde=(-0.05, 0, -0.42 * h), kalca=(6, 0, 0), bel=(7, 0, 0), gogus=(13, 0, 0), kafa=(14, 0, 0), **kol, **diz), YUMUSAK),
            (u1 + 0.4 * a, P(govde=(-0.03, 0, -0.43 * h), kalca=(0, 0, 0), bel=(-4, 0, 0), gogus=(-8, 0, 4), kafa=(4, 0, 18), **kol, **diz), YUMUSAK),
            (u1 + 0.75 * a, P(govde=(-0.03, 0.02, -0.44 * h), kalca=(-2, 3, 0), bel=(-8, 2, 0), gogus=(-16, 3, 0), kafa=(-20, 4, 0), **kol, **diz), YUMUSAK),
            (dus, P(**{**yat, "govde": (-0.05, 0.36 * h, -h + 0.09), "kalca": (-4, 76, 12)}, kafa=(-16, -14, 0), **ic), DAL),
            (dus + 0.12, P(**yat, kafa=(-20, 6, 0), **ic), CIK),
            (dus + 0.6 * a, P(**{**yat, "bel": (-26, -2, 4), "gogus": (-30, 0, 4)}, kafa=(-34, 8, 0), **ic), YUMUSAK),
            (son, None, YUMUSAK)]

        def p(t):
            q = dict(ara_poz(l, t))
            u = g(t, u0 - 0.1, u0 + 0.25) * (1 - g(t, u1 - 0.15, u1 + 0.15))
            ulut(k, q, u, t)
            sus = g(t, u1, u1 + 0.4)
            din = g(t, u1 + 0.1, u1 + 0.25) - g(t, u1 + 0.45 * a, u1 + 0.7 * a)  # kulak kesilir
            kulak(k, q, (10 * din - 32 * (sus - din), 20 * din), (10 * din - 32 * (sus - din), 20 * din))
            agiz(k, q, (1 - g(t, 0, 0.1)) + g(t, 0, 0.1) * max(1.15 * u, 0.7 * (1 - g(t, 0.15, 0.4)), 0.22))
            return kuyruk(k, q, 12 * g(t, dz - 0.4, dz), 44 * g(t, dus - 0.3, dus + 0.6))
        return ornekle(p, son), son, round(dus - 0.1, 2)
    return f


def yaslan(k):
    """Barak Han: baltasını yere dayar, dizleri çözülür; sapına tutunup bir kez ulur, alnını ellerine dayayıp öyle kalır."""
    P, h = k.P, k.hz
    diz = dict(ayakS=(-0.42 * h, 0.04, 0.06, 58), ayakB=(-0.42 * h, 0.04, 0.06, 58))
    b = lambda x=0.0, y=0.0: dict(silah=("dik", 0.42 + x, -0.1 + y, -0.06, 0.0, -1.0))  # noqa: E731
    dz, u0, u1, son = 1.5, 2.1, 3.0, 5.0
    l = [
        (0, dinlen(k), YUMUSAK),
        (0.12, P(govde=(-0.07, 0, -0.03), kalca=(5, 0, -4), bel=(4, 0, -3), gogus=(8, 3, -8), kafa=(-8, 8, -20)), CIK),
        (0.6, P(govde=(-0.02, 0.04, -0.1), kalca=(-3, 4, 0), bel=(-6, 3, 0), gogus=(-8, 3, 0), kafa=(-4, 4, 4), ayakS=(-0.1, 0, 0)), YUMUSAK),
        (1.0, P(govde=(0.0, -0.03, -0.14), kalca=(-3, -3, 0), bel=(-6, -2, 0), gogus=(-8, -2, 0), kafa=(4, -4, -4), ayakS=(-0.14, 0, 0)), YUMUSAK),
        (dz, P(govde=(0.04, 0, -0.42 * h), kalca=(-4, 0, 0), bel=(-5, 0, 0), gogus=(-8, 0, 0), kafa=(-6, 0, 0), **diz), DAL),
        (dz + 0.12, P(govde=(0.04, 0, -0.4 * h), kalca=(-6, 0, 0), bel=(-7, 0, 0), gogus=(-11, 0, 0), kafa=(-10, 0, 0), **diz), CIK),
        (u0, P(govde=(-0.02, 0, -0.42 * h), kalca=(2, 0, 0), bel=(2, 0, 0), gogus=(4, 0, 0), kafa=(6, 0, 0), **diz), YUMUSAK),
        (u1, P(govde=(-0.02, 0, -0.42 * h), kalca=(2, 0, 0), bel=(2, 0, 0), gogus=(4, 0, 0), kafa=(6, 0, 0), **diz), YUMUSAK),
        (u1 + 0.9, P(govde=(0.0, 0, -0.42 * h), kalca=(-2, 0, 0), bel=(-4, 0, 0), gogus=(-5, 0, 0), kafa=(-2, 0, 0), **diz), YUMUSAK),
        (u1 + 1.5, P(govde=(0.0, 0, -0.42 * h), kalca=(-2, 0, 0), bel=(-5, 0, 0), gogus=(-6, 0, 0), kafa=(-10, 0, 0), **diz), YUMUSAK),
        (son, None, YUMUSAK)]

    def p(t):
        q = dict(ara_poz(l, t))
        u = g(t, u0 - 0.1, u0 + 0.3) * (1 - g(t, u1 - 0.2, u1 + 0.2))
        ulut(k, q, u * 0.9, t)
        sus = g(t, u1, u1 + 0.8)
        kulak(k, q, (-34 * sus, 0), (-34 * sus, 0))
        agiz(k, q, (1 - g(t, 0, 0.1)) + g(t, 0, 0.1) * max(1.7 * u, 0.15))
        return kuyruk(k, q, 10 * g(t, dz - 0.5, dz), 0)
    return ornekle(p, son), son, dz - 0.1


def _bekle(dik=False, **e):
    return dict(bekleme=dict(sure=6.0, hareket=bekleme(dik), **e))


EK = {
    1: dict(**_bekle(canli=0.25, agir=0.9), kapali=26, darbe=darbe(1.25), darbe_sure=1.25, olum=olum(0.92), birak=(("kilic", "kabza"), 0.5, 0.2, 0.34, 0.05, 0.12), kosu=lambda k, t, s: kos(k, t, s), kosu_sure=0.54),
    2: dict(**_bekle(canli=0.15, agir=0.9), kapali=30, darbe=darbe(0.9), darbe_sure=1.25, olum=olum(1.0), birak=(("kilic", "kabza"), 0.55, 0.2, 0.34, 0.05, 0.12), kosu=lambda k, t, s: kos(k, t, s), kosu_sure=0.6),
    3: dict(**_bekle(True, canli=0.0, agir=0.2), kapali=9, darbe=darbe(0.45, True), darbe_sure=1.25, olum=yaslan, kosu=lambda k, t, s: agir(k, t, s, silah=OMUZDA), kosu_sure=0.95),
}
SALDIRI = {1: kapma, 2: bicme, 3: surek}
