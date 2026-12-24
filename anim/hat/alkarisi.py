"""Al Karısı'nın hareketleri. Tarif (Murat onayı, 23 Ara 2026): gecenin sinsi ruhu; yürümez, duman gibi süzülür.

Beklerken bedeni duman gibi salınır, gözleri ara ara kısılır. Dağılıp duman olur, rakibin arkasında belirir, göğsünden
nefesini kızıl bir ışık olarak çekip yine duman olur ve yerine döner. Darbe dumanın içinden geçer gibidir: bedeni bir an
dağılıp toplanır. Düşerken örtüsündeki demir iğneden ürker, aşağıdan yukarı dumana karışır, en son gözleri söner, boş al
örtüsü yere iner.
Al Kız nefesin bir tutamını kapıp kaçar. Al Karısı önce avucundaki ateşi üfleyip rakibi sersemletir, nefesi ibriğine
doldurur. Ulu Albastı yerinden kıpırdamaz: yerden çıkan duman eller rakibi tutar, dört koluyla nefesini uzaktan söker.

EK["duman"], oyun çizer:
  dag: hareket -> [(an, 0..1)] bedenin aşağıdan yukarı dumana karışması; pus: darbede bir anlık dağılma
  goz: hareket -> [(an, güç)]; ortu: düşüşte boş örtünün yere inişi [(an, 0..1)]
  nefes: dict(at, sure, kap: [kemik...], tutam); ates: dict(kemik, dog, ufle, sure); eller: dict(cik, tut, bat, n)
"""
import math

import numpy as np

from cekirdek import CIK, DAL, YUMUSAK
from sahmeran import salin
from talayhan import akinti


EGIL = ("karin1", "karin2", "bel", "gogus")


def dik_bak(k):
    """Pozlarda başın eğimi yere göredir: gövde ne kadar eğilirse eğilsin gözler rakibi görür."""
    def P(**e):
        p = k.P(**e)
        fark = -sum(p[a][0] for a in EGIL)
        p["boyun"] = p["boyun"] + np.array([0.4 * fark, 0, 0])
        p["kafa"] = p["kafa"] + np.array([0.6 * fark, 0, 0])
        if k.m["zincir"]["ortu"][0] == "kafa":  # başlığın eteği sırta iner, şapka gibi açılmaz
            for a in k.zincirler["ortu"]:
                p[a] = p[a] + np.array([0.75 * max(fark, 0), 0, 0])
        return p
    return P


def bekleme(k, p, t, f):
    """Dipten başa geçen yavaş dalga; başı eğik, gözü rakibinde. Kolları suyun içindeymiş gibi yüzer."""
    b = k.m["bekleme"]
    salin(p, f, b.get("salin", 5), 0.9)
    akinti(k, p, f, b.get("akinti", 1.3))
    p["karin1"] = p["karin1"] + [2.2 * math.sin(f + 1.2), 0, 0]
    p["kafa"] = p["kafa"] + [-3 + 2 * math.sin(f + 2), 0, 0]
    for i, e in enumerate(("tut_L", "tut_R")):
        p[e][:3] += np.array([0.05 * math.sin(f + 0.6 + i), 0, 0.06 * math.sin(f - 0.8 + i * 0.9)])
    for i, z in enumerate(("ustL", "ustR")):
        for j, a in enumerate(k.zincirler.get(z, ())):
            p[a] = p[a] + np.array([3 * math.sin(f - j * 0.9 + i * 1.3), 0, 0])


def suz(k, t, sure):
    f = 2 * math.pi * t / sure
    p = k.P(govde=(0.15, 0, 0), kafa=(6, 0, 0))
    salin(p, -f, 5)
    k.dalga(p, t, sure, 1.0)
    return p


def sokul(git=0.62, var=0.98, tut=1.5, cek=1.95, don=2.3, son=3.1, once=(), dolu=None, uzan=0.0):
    """Duman olup rakibin arkasına geçer (git: kaybolduğu, var: belirdiği an), nefesini çeker, duman olup döner.
    once: gitmeden önceki pozlar; dolu: nefesi çekerken öbür elin (ibriğin) duruşu."""
    def f(k):
        P = dik_bak(k)
        ib = dict(bos_el=dolu) if dolu else {}
        k.m["yol"] = dict(yaklas=1.0, bak=True, iz=[(0, 0, 0, 0), (git, 0, 0, 0), (git + 0.01, 1.25, 0.42, 0), (don, 1.25, 0.42, 0), (don + 0.01, 0, 0, 0), (son, 0, 0, 0)])
        return [
            (0, P(), YUMUSAK),
            *once,
            # öne süzülürken dağılır
            (git - 0.35, P(govde=(-0.1, 0, 0.02), gogus=(8, 0, 8), kafa=(-6, 0, -6), silah=(0.1, 0.5, -0.5, 0.4, 0.4, -0.5)), YUMUSAK),
            (git, P(govde=(0.4, 0, 0), gogus=(-12, 0, -12), kafa=(-2, 0, 6), silah=(0.7, 0.1, 0.1, 0.9, 0, 0.2)), CIK),
            # tepesinde belirir, kolunu omzunun üstünden göğsüne uzatır
            (var - 0.2, P(govde=(-0.15, 0, 0.1), gogus=(12, 0, 10), kafa=(-7, 0, -8), silah=(-0.1, 0.55, 0.7, 0.3, 0.3, 0.9), **ib), DAL),
            (var + 0.12, P(govde=(-0.12, 0, 0.1), gogus=(10, 0, 12), kafa=(-8, 0, -10), silah=(0.0, 0.5, 0.75, 0.4, 0.2, 0.9), **ib), YUMUSAK),
            (tut - 0.05, P(govde=(0.3, 0, 0.02), gogus=(-18, 0, -14), kafa=(-3, 0, 10), silah=(0.95 + uzan, -0.12, 0.05, 0.9, -0.2, -0.4), **ib), DAL),
            (tut + 0.08, P(govde=(0.32, 0, 0.0), gogus=(-20, 0, -16), kafa=(-3, 0, 12), silah=(0.93 + uzan, -0.18, 0.0, 0.8, -0.4, -0.4), **ib), CIK),
            # nefesi kendine çeker
            (cek, P(govde=(-0.12, 0, 0.08), gogus=(12, 0, 16), kafa=(-9, 0, -14), silah=(0.35, 0.05, 0.15, 0.6, -0.3, 0.7), **ib), YUMUSAK),
            (don, P(govde=(-0.2, 0, 0.06), gogus=(10, 0, 10), kafa=(-6, 0, -8), silah=(0.35, 0.0, 0.1, 0.6, -0.3, 0.7), **ib), YUMUSAK),
            (don + 0.25, P(govde=(0.12, 0, 0.0), gogus=(-6, 0, -4), kafa=(-3, 0, 2), silah=(0.4, 0.0, 0.05, 0.6, -0.3, 0.7), **ib), DAL),
            (son, P(), YUMUSAK),
        ], son, tut, []
    return f


def ufle_sokul(k):
    """Avucundaki ateşi yüzüne kaldırıp üfler; rakip sersemken arkasına geçer, nefesini ibriğine doldurur."""
    P = dik_bak(k)
    once = [
        (0.45, P(govde=(-0.05, 0, 0.03), gogus=(5, 0, 6), kafa=(-4, 0, -6), silah=(0.55, -0.12, 0.12, 0.8, -0.1, 0.6)), YUMUSAK),
        (0.62, P(govde=(-0.12, 0, 0.06), gogus=(11, 0, 8), kafa=(4, 0, -8), silah=(0.5, -0.16, 0.16, 0.8, -0.1, 0.6)), YUMUSAK),
        (0.8, P(govde=(0.18, 0, 0.0), gogus=(-10, 0, 0), kafa=(-5, 0, 0), silah=(0.72, -0.1, 0.1, 0.9, 0, 0.45)), DAL),
        (1.1, P(govde=(0.2, 0, -0.01), gogus=(-11, 0, 0), kafa=(-5, 0, 0), silah=(0.74, -0.08, 0.08, 0.9, 0, 0.45)), CIK),
    ]
    return sokul(1.72, 2.1, 2.6, 3.15, 3.55, 4.4, once, dolu=(0.6, 0.1, -0.12, 0.5, 0.2, -0.85))(k)


def sok(k):
    """Alt elleriyle yeri çağırır, dört kolunu rakibe uzatıp ip çeker gibi nefesini söker."""
    P = dik_bak(k)
    u = lambda e, d=0, c=0: dict(ustL=(e, d, c), ustR=(e, -d, -c))  # noqa: E731
    iki = lambda v: dict(silah=v, bos_el=v)  # noqa: E731
    return [
        (0, P(), YUMUSAK),
        (0.35, P(govde=(0.04, 0, -0.03), gogus=(-6, 0, 0), kafa=(-4, 0, 0), ortu=(4, 0, 0), **iki((0.35, 0.55, -0.7, 0.5, 0.3, -0.8)), **u(-5)), YUMUSAK),
        # elleri yukarı kaldırdıkça yerdekiler yükselir
        (0.85, P(govde=(-0.12, 0, 0.08), gogus=(12, 0, 0), kafa=(-6, 0, 0), ortu=(-8, 0, 0), **iki((0.55, 0.6, 0.35, 0.5, 0.3, 0.8)), **u(8)), YUMUSAK),
        (1.05, P(govde=(-0.14, 0, 0.09), gogus=(14, 0, 0), kafa=(-7, 0, 0), ortu=(-10, 0, 0), **iki((0.5, 0.62, 0.4, 0.4, 0.3, 0.85)), **u(10)), YUMUSAK),
        # hepsini birden uzatır
        (1.3, P(govde=(0.24, 0, -0.01), gogus=(-15, 0, 0), kafa=(-2, 0, 0), ortu=(8, 0, 0), **iki((0.95, 0.22, 0.05, 0.95, -0.1, 0.1)), **u(-26, 0, 8)), DAL),
        (1.6, P(govde=(0.27, 0, -0.02), gogus=(-17, 0, 0), kafa=(-2, 0, 0), ortu=(6, 0, 0), **iki((0.94, 0.2, 0.05, 0.95, -0.2, 0.0)), **u(-28, 0, 9)), CIK),
        # ağır ağır, direnen bir şeyi çeker gibi söker
        (2.15, P(govde=(0.0, 0, 0.04), gogus=(2, 0, 10), kafa=(-4, 0, -8), ortu=(-4, 0, 0), silah=(0.45, 0.4, 0.0, 0.8, 0, 0.3), bos_el=(0.8, 0.3, 0.05, 0.9, 0, 0.2), **u(-14, 0, 4)), YUMUSAK),
        (2.7, P(govde=(-0.18, 0, 0.1), gogus=(16, 0, 0), kafa=(-4, 0, 0), ortu=(-10, 0, 0), **iki((0.35, 0.3, 0.05, 0.4, -0.3, 0.8)), **u(4)), DAL),
        (3.05, P(govde=(-0.18, 0, 0.1), gogus=(17, 0, 0), kafa=(2, 0, 0), ortu=(-10, 0, 0), **iki((0.34, 0.25, 0.1, 0.4, -0.3, 0.8)), **u(6)), YUMUSAK),
        (3.9, P(), YUMUSAK),
    ], 3.9, 1.6, []


def darbe(guc=1.0):
    """Darbe içinden geçer: gövdesi yelde duman gibi geriye uzar, dağılır, dipten başa yeniden toplanır."""
    def f(k):
        P, g = dik_bak(k), guc
        ac = lambda x: dict(silah=("+", (-0.1 * x, 0.25 * x, 0.2 * x), (-0.2 * x, 0.4 * x, 0)), bos_el=("+", (-0.1 * x, 0.25 * x, 0.2 * x), (-0.2 * x, 0.4 * x, 0)))  # noqa: E731
        return [
            (0, P(), YUMUSAK),
            (0.1, P(govde=(-0.22 * g, 0, 0), gogus=(12 * g, 0, -14 * g), kafa=(-7, 0, 14 * g), **ac(0.6)), CIK),
            (0.32, P(govde=(-0.34 * g, 0.05, 0.02), gogus=(20 * g, 0, -26 * g), kafa=(-9, 0, 22 * g), **ac(1)), YUMUSAK),
            (0.75, P(govde=(-0.08 * g, 0, 0.04), gogus=(2, 0, 10 * g), kafa=(-6, 0, -8 * g), **ac(0.3)), YUMUSAK),
            (1.35, P(), YUMUSAK),
        ]
    return f


def olum(igne=(0.42, -0.32, -0.02, 0.2, -0.95, 0.1), ust=False, asagi=False):
    """Göğsündeki demir iğneyi duyar, eli değince ürküp ondan kaçmaya çalışır; bedeni dağılırken örtüsünün altında çöker.
    igne: iğneye giden elin yeri. asagi: öbür eli ibriğini ters çevirmez."""
    def f(k):
        P = dik_bak(k)
        u = lambda e: dict(ustL=(e, 0, 0), ustR=(e, 0, 0)) if ust else {}  # noqa: E731
        ib = (0.3, 0.45, -0.85) if asagi else (0.1, 0.7, 0.6)
        kac = dict(silah=(0.1, 0.8, 0.25, 0.1, 0.7, 0.6), bos_el=(0.15, 0.8, 0.2, *ib))
        return [
            (0, P(), YUMUSAK),
            (0.12, P(govde=(-0.15, 0, 0), gogus=(10, 0, -6), kafa=(-4, 0, 8), **u(6)), CIK),
            (0.6, P(govde=(-0.05, 0, -0.02), gogus=(-6, 0, 6), kafa=(-11, 0, -10), silah=igne, **u(2)), YUMUSAK),
            (0.95, P(govde=(-0.05, 0, -0.02), gogus=(-7, 0, 6), kafa=(-12, 0, -10), silah=igne, **u(0)), YUMUSAK),
            # demire değer, irkilir
            (1.12, P(govde=(-0.28, 0, 0.06), gogus=(22, 0, -4), kafa=(6, 0, 14), **kac, **u(12)), CIK),
            (1.7, P(govde=(-0.2, 0.06, 0.02), gogus=(14, 4, 4), kafa=(2, 0, -12), silah=(0.2, 0.7, 0.35, 0.3, 0.3, 0.8), bos_el=(0.3, 0.6, 0.05 if asagi else 0.45, *ib), **u(8)), YUMUSAK),
            (2.5, P(govde=(-0.05, -0.03, -0.02), gogus=(-4, -3, 0), kafa=(-4, 0, 6), silah=(0.5, 0.35, 0.2, 0.7, 0, 0.6), bos_el=(0.4, 0.45, -0.1, *ib), **u(-8)), YUMUSAK),
            (3.2, P(govde=(0, 0, -0.05), gogus=(-8, 0, 0), kafa=(-8, 0, 0), silah=(0.5, 0.2, -0.1, 0.7, 0, 0.2), bos_el=(0.5, 0.2, 0, 0.7, 0, 0.2), **u(-12)), YUMUSAK),
            (4.6, None, YUMUSAK),
        ], 4.6, 4.5
    return f


_GOZ = {"olum": [(0, 1), (0.6, 0.6), (1.1, 1.8), (2.6, 1.2), (3.0, 1.0), (3.35, 0)], "darbe": [(0, 1), (0.1, 1.6), (0.5, 0.7), (1.2, 1)]}


def _duman(saldiri_dag, goz, pus=0.52, **e):
    return dict(dag=dict(saldiri=saldiri_dag, olum=[(0, 0), (1.12, 0), (3.1, 0.92), (3.4, 1)]), pus=dict(darbe=[(0, 0), (0.1, pus), (0.4, pus * 0.9), (1.0, 0)]),
                goz={**_GOZ, "saldiri": goz}, ortu=[(3.25, 0), (4.35, 1)], **e)


def _gec(git, var, don, var2):
    """Kaybolup belirme çizelgesi."""
    return [(0, 0), (git - 0.36, 0), (git, 1), (var - 0.28, 1), (var + 0.08, 0), (don - 0.33, 0), (don, 1), (don + 0.14, 1), (var2, 0)]


_ORTAK = dict(kosu=suz, darbe_sure=1.35, gerilme=0.9, gizli=0.004, gizli_iki=True)
EK = {
    1: dict(_ORTAK, bekleme=dict(sure=5.4, canli=0.15, agir=0.2, salin=6, hareket=bekleme), darbe=darbe(1.15), olum=olum(),
            duman=_duman(_gec(0.62, 0.98, 2.3, 2.75), [(0, 1), (0.3, 1.5), (1.4, 1.3), (1.9, 2), (3, 1)], 0.56,
                         nefes=dict(at=1.5, sure=0.42, kap=["el_R"], tutam=True))),
    2: dict(_ORTAK, bekleme=dict(sure=6.2, canli=0.1, agir=0.2, salin=5, hareket=bekleme), darbe=darbe(), olum=olum(asagi=True),
            duman=_duman(_gec(1.72, 2.1, 3.55, 4.0), [(0, 1), (0.6, 1.6), (1.2, 1), (2.5, 1.4), (3.1, 2.2), (4.3, 1)],
                         nefes=dict(at=2.6, sure=0.8, kap=["ibrik"]), ates=dict(kemik="el_R", ufle=0.72, sure=0.42))),
    3: dict(_ORTAK, bekleme=dict(sure=7.0, canli=0.05, agir=0.2, salin=3.2, akinti=0.9, hareket=bekleme), darbe=darbe(0.6), olum=olum(ust=True),
            duman=_duman([(0, 0)], [(0, 1), (0.9, 1.6), (1.5, 2.2), (2.7, 2.6), (3.8, 1)], 0.5,
                         nefes=dict(at=1.6, sure=1.1, kap=["el_L", "el_R", "ustL3", "ustR3"]), eller=dict(cik=0.55, tut=1.32, bat=2.75, n=6))),
}
SALDIRI = {1: sokul(), 2: ufle_sokul, 3: sok}
