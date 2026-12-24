"""Yalçuk'un hareketleri. Tarif (Murat onayı, 23 Ara 2026): Ay'ın tanrıçası; ağırbaşlı, soğuk, sessiz.

Acele etmez, yerinden ayrılmaz. Dimdik durur; saçı, eteği ve pelerini suyun içindeymiş gibi ağır ağır dalgalanır, kalkanındaki
ay ışığı nefes gibi artıp azalır. Kolunu geniş bir yayla savurur: ışıktan bir hilal döne döne gidip rakibi keser, eline geri döner.
Darbede kalkanını önüne alır, kalkanda ay ışığı halkaları açılır, yarım adım geri kayar. Düşerken kalkanının ışığı ay tutulur gibi
bir uçtan kararır; dizlerinin üstüne iner, başını kalkanına yaslayıp söner.
Kara Ay'ın hilali ince ve karanlıktır, rakibe değince parlar. Dolunay Yalçuk kalkanını göğe kaldırır, ortalık geceye döner,
rakibin üstüne koca bir ay ışığı sütunu iner.

EK["ay"]: oyunun çizdiği ışık. renk: kalkanın ışığı; hilal: kemik, uc (kemiğin başından kaç birim), dog (elde belirdiği an),
at (elden çıktığı an), vur (rakibi kestiği an), don (ele döndüğü an), sonra (elde söndüğü an), boy, kara; sutun: bas, vur, son;
isik: hareket -> [(an, güç)] kalkanın parlaklığı; tut: hareket -> [(an, pay)] kalkanı örten karanlık (1: tamamen tutuldu).
"kalkan" kemiği kalkanın ortasından dışa bakar.
"""
import numpy as np

from cekirdek import CIK, DAL, YUMUSAK
from talayhan import akinti

ETEK = dict(etekon=(28, 0, 0))


def bekleme(k, p, t, f):
    """Kıpırtısız durur, yalnız saçı ve kumaşı akar; göğsü belli belirsiz nefes alır."""
    p["gogus"] = p["gogus"] + [1.2 * np.sin(f), 0, 0]
    p["kafa"] = p["kafa"] + [1.5 - 1.0 * np.sin(f), 0, 0]
    akinti(k, p, f, k.m["bekleme"].get("akinti", 0.8))


def savur(k):
    """Boş eliyle: kolunu geriden geniş bir yayla savurur, hilali bırakır; eli havada bekler ve dönen hilali tutar."""
    P = k.P
    d = dict(ayakS=(-0.1, 0.04, 0, 0, 0, 0, 14), ayakB=(0.1, 0.02, 0))
    kal = dict(bos_el=("+", (0.05, 0.02, 0.05)))
    ac = dict(govde=(0.05, 0, -0.04), kalca=(-3, 0, -6), bel=(-3, 0, -6), gogus=(-5, 0, -14), kafa=(10, 0, 25))
    return [
        (0, P(), YUMUSAK),
        # ışığı avucunda toplar
        (0.55, P(govde=(-0.01, 0, -0.02), kalca=(0, 0, 3), bel=(-1, 0, 2), gogus=(-2, 0, 4), kafa=(4, 0, -8), silah=(0.55, 0.15, -0.35, 0.8, 0, 0.5), **kal), YUMUSAK),
        (1.05, P(govde=(-0.05, 0.03, -0.03), kalca=(2, 0, 16), bel=(2, 0, 12), gogus=(4, 0, 24), kafa=(1, 0, -50), silah=(-0.4, 0.8, 0.12, -0.7, 0.7, 0.2), **d, **kal), YUMUSAK),
        (1.2, P(govde=(-0.055, 0.035, -0.035), kalca=(2, 0, 18), bel=(2, 0, 13), gogus=(4, 0, 26), kafa=(1, 0, -55), silah=(-0.48, 0.78, 0.15, -0.8, 0.6, 0.25), **d, **kal), YUMUSAK),
        (1.38, P(govde=(0.06, 0, -0.06), kalca=(-4, 0, -4), bel=(-4, 0, -4), gogus=(-6, 0, -8), kafa=(12, 0, 15), silah=(0.92, 0.25, 0.05, 0.95, 0.1, 0.1), **d, **kal), DAL),
        (1.52, P(govde=(0.06, -0.02, -0.06), kalca=(-4, 0, -12), bel=(-4, 0, -9), gogus=(-6, 0, -20), kafa=(12, 0, 40), silah=(0.62, -0.5, 0.12, 0.4, -0.9, 0.2), **d, **kal), CIK),
        (1.85, P(**ac, silah=(0.75, -0.2, 0.02, 0.8, -0.5, 0.2), **d, **kal), YUMUSAK),
        # hilali karşılar
        (2.25, P(govde=(0.03, 0, -0.03), kalca=(-2, 0, 0), bel=(-2, 0, 0), gogus=(-3, 0, 0), kafa=(7, 0, 0), silah=(0.85, 0.1, 0.22, 0.75, 0, 0.7), **d, **kal), YUMUSAK),
        (2.42, P(govde=(-0.02, 0, -0.03), kalca=(1, 0, 7), bel=(1, 0, 5), gogus=(1, 0, 10), kafa=(3, 0, -20), silah=(0.4, 0.45, 0.2, 0.4, 0.2, 0.9), **d, **kal), CIK),
        (2.8, P(govde=(-0.01, 0, -0.02), kalca=(0, 0, 4), bel=(0, 0, 3), gogus=(0, 0, 6), kafa=(3, 0, -12), silah=(0.45, 0.3, -0.05, 0.5, 0.1, 0.8), **kal), YUMUSAK),
        (3.4, P(), YUMUSAK),
    ], 3.4, 1.85, []


def asayla(k):
    """Asasını yerden kaldırıp yandan geniş bir yayla savurur; hilal asanın ağzından kopar, dönüp yine ağzına oturur."""
    P = k.P
    kal = dict(bos_el=("+", (0.05, 0.02, 0.04)))
    return [
        (0, P(), YUMUSAK),
        (0.45, P(govde=(-0.01, 0, 0), kalca=(1, 0, 3), bel=(1, 0, 2), gogus=(2, 0, 4), kafa=(1, 0, -8), silah=("+", (0.0, 0.02, 0.2), (0, 0, 0)), **kal), YUMUSAK),
        (1.05, P(govde=(-0.04, 0.02, 0), kalca=(2, 0, 9), bel=(2, 0, 11), gogus=(4, 0, 26), kafa=(0, 0, -44), silah=(-0.15, 0.85, 0.15, -0.6, 0.65, 0.5), **kal), YUMUSAK),
        (1.2, P(govde=(-0.045, 0.02, 0), kalca=(2, 0, 10), bel=(2, 0, 12), gogus=(4, 0, 29), kafa=(0, 0, -48), silah=(-0.22, 0.84, 0.17, -0.7, 0.6, 0.45), **kal), YUMUSAK),
        (1.4, P(govde=(0.04, 0, -0.02), kalca=(-2, 0, -2), bel=(-4, 0, -4), gogus=(-6, 0, -8), kafa=(10, 0, 13), silah=(0.8, 0.35, 0.12, 0.95, 0.12, 0.22), **kal), DAL),
        (1.55, P(govde=(0.04, 0, -0.02), kalca=(-2, 0, -6), bel=(-4, 0, -9), gogus=(-6, 0, -20), kafa=(10, 0, 33), silah=(0.62, 0.05, 0.14, 0.55, -0.75, 0.35), **kal), CIK),
        (1.85, P(govde=(0.03, 0, -0.02), kalca=(-2, 0, -5), bel=(-3, 0, -7), gogus=(-5, 0, -14), kafa=(8, 0, 25), silah=(0.62, 0.15, 0.1, 0.6, -0.5, 0.65), **kal), YUMUSAK),
        # asasını kaldırır, hilal ağzına oturur
        (2.25, P(govde=(0.01, 0, 0), kalca=(0, 0, 0), bel=(0, 0, 0), gogus=(1, 0, 2), kafa=(3, 0, -2), silah=(0.6, 0.42, 0.18, 0.35, 0.05, 0.95), **kal), YUMUSAK),
        (2.42, P(govde=(-0.02, 0, 0), kalca=(1, 0, 4), bel=(1, 0, 3), gogus=(3, 0, 8), kafa=(1, 0, -15), silah=(0.45, 0.55, 0.18, -0.05, 0.15, 1.0), **kal), CIK),
        (2.8, P(govde=(-0.01, 0, 0), kalca=(1, 0, 2), bel=(1, 0, 2), gogus=(2, 0, 4), kafa=(2, 0, -8), silah=("+", (0.02, 0.03, 0.14), (0, 0, 0)), **kal), YUMUSAK),
        (3.2, P(kafa=(3, 0, 0)), YUMUSAK),
        (3.5, P(), YUMUSAK),
    ], 3.5, 1.85, []


def goge(k):
    """Dolunay kalkanını göğe kaldırır, öbür elini açar; ortalık kararınca ışığı rakibin üstüne indirir."""
    P = k.P
    yuk = dict(govde=(-0.03, 0, 0.0), kalca=(2, 0, 0), bel=(4, 0, -2), gogus=(10, 0, -4), kafa=(14, 0, 5), silah=(0.15, 0.75, -0.3, 0.3, 0.8, -0.1))
    tut = dict(govde=(-0.02, 0, 0.0), kalca=(1, 0, 0), bel=(3, 0, -2), gogus=(7, 0, -4), kafa=(-4, 0, 5))
    return [
        (0, P(), YUMUSAK),
        (0.5, P(govde=(0.01, 0, -0.02), kalca=(-2, 0, 0), bel=(-4, 0, 3), gogus=(-8, 0, 6), kafa=(-6, 0, -6), silah=("+", (0.1, 0, 0.05)), bos_el=(0.55, 0.1, -0.3, 0.5, -0.5, 0.3)), YUMUSAK),
        (1.35, P(**yuk, bos_el=(0.2, 0.25, 0.92, 0.2, -0.1, 1.0)), YUMUSAK),
        (1.9, P(**yuk, bos_el=(0.16, 0.28, 0.95, 0.15, -0.1, 1.0)), YUMUSAK),
        # boş eliyle ışığı rakibe indirir
        (2.1, P(**tut, silah=(0.85, 0.2, 0.0, 0.95, 0, -0.2), bos_el=(0.16, 0.28, 0.95, 0.15, -0.1, 1.0)), DAL),
        (2.3, P(**tut, silah=(0.82, 0.2, -0.12, 0.9, 0, -0.45), bos_el=(0.16, 0.28, 0.95, 0.15, -0.1, 1.0)), CIK),
        (3.2, P(**tut, silah=(0.8, 0.22, -0.15, 0.9, 0, -0.45), bos_el=(0.17, 0.28, 0.93, 0.15, -0.1, 1.0)), YUMUSAK),
        (4.2, P(), YUMUSAK),
    ], 4.2, 2.15, []


def darbe(kalkan, kay=0.12):
    """Kalkanını önüne alır, darbe onu yarım adım geri kaydırır; başını eğmeden yerine döner."""
    def f(k):
        P = k.P
        kk = lambda x: dict(bos_el=(kalkan[0] - x, *kalkan[1:]))  # noqa: E731
        geri = dict(ayakS=(-kay, 0.01, 0), ayakB=(-kay, 0.01, 0))
        return [
            (0, P(), YUMUSAK),
            (0.13, P(govde=(0.01, 0, -0.03), kalca=(-1, 0, 3), bel=(-1, 0, 7), gogus=(-3, 0, 16), kafa=(4, 0, -25), **kk(0)), CIK),
            (0.18, P(govde=(0.01, 0, -0.03), kalca=(-1, 0, 3), bel=(-1, 0, 7), gogus=(-3, 0, 16), kafa=(4, 0, -25), **kk(0)), YUMUSAK),
            (0.34, P(govde=(-kay - 0.03, 0, -0.05), kalca=(3, 0, 2), bel=(1, 0, 6), gogus=(3, 0, 13), kafa=(-3, 0, -20), **kk(0.1), **geri), CIK),
            (0.75, P(govde=(-kay, 0, -0.045), kalca=(0, 0, 2), bel=(-1, 0, 6), gogus=(-2, 0, 14), kafa=(4, 0, -21), **kk(0.04), **geri), YUMUSAK),
            (1.1, P(govde=(-kay * 0.5, 0, -0.02), gogus=(-1, 0, 3), kafa=(5, 0, -4), bos_el=("+", (0.1, 0, 0.06)), ayakS=(-kay * 0.4, 0, 0.03, 8), ayakB=(-kay * 0.7, 0, 0)), YUMUSAK),
            (1.5, P(), YUMUSAK),
        ]
    return f


def olum(sar, el, otur=0.5, asa=None, ayak=(-0.5, 0.1, 66)):
    """Kalkanına bakar, ışığı tutulurken dizlerinin üstüne iner, kalkanını kucaklayıp başını yaslar.
    sar: kalkanı kucağında tutan kol, el: kalkana sarılan ya da asaya dayanan öbür el, asa: çökerken asanın duruşu, ayak: diz çökerken ayağın gerisi, yüksekliği ve topuk açısı."""
    def f(k):
        P, h = k.P, k.hz
        diz = dict(ayakS=(ayak[0] * h, 0.02, *ayak[1:]), ayakB=(ayak[0] * h, 0.02, *ayak[1:]), **(ETEK if "etekon" in k.zincirler else {}))
        bak = dict(bos_el=(0.6, -0.1, -0.25, 0.5, -0.6, 0.2))
        s = dict(silah=asa) if asa else {}
        return [
            (0, P(), YUMUSAK),
            (0.1, P(govde=(-0.04, 0, -0.02), kalca=(3, 0, -3), bel=(3, 0, -4), gogus=(8, 3, -8), kafa=(6, 0, 4)), CIK),
            # kararan kalkanına bakar
            (0.65, P(govde=(-0.02, 0, -0.04), kalca=(-2, 0, 0), bel=(-4, 0, 4), gogus=(-7, 0, 8), kafa=(-16, 0, -10), **bak, **s), YUMUSAK),
            (1.3, P(govde=(-0.03, 0, -0.06), kalca=(-2, 0, 0), bel=(-5, 0, 4), gogus=(-9, 0, 8), kafa=(-20, 0, -10), **bak, **s), YUMUSAK),
            (1.95, P(govde=(-0.12 * h, 0, -(otur - 0.04) * h), kalca=(0, 0, 0), bel=(-5, 0, 0), gogus=(-8, 0, 0), kafa=(-10, 0, 0), **sar, **el, **diz), DAL),
            (2.07, P(govde=(-0.12 * h, 0, -(otur - 0.05) * h), kalca=(-2, 0, 0), bel=(-8, 0, 0), gogus=(-13, 0, 0), kafa=(-14, 0, 0), **sar, **el, **diz), CIK),
            # son kez göğe bakar
            (2.6, P(govde=(-0.13 * h, 0, -(otur - 0.04) * h), kalca=(0, 0, 0), bel=(-1, 0, 0), gogus=(2, 0, 0), kafa=(20, 0, 0), **sar, **el, **diz), YUMUSAK),
            (3.4, P(govde=(-0.2 * h, 0, -otur * h), kalca=(-7, 0, 0), bel=(-13, 0, 0), gogus=(-17, 0, 0), kafa=(-22, 7, 0), **sar, **el, **diz), YUMUSAK),
            (3.7, P(govde=(-0.2 * h, 0, -otur * h), kalca=(-7, 0, 0), bel=(-13, 0, 0), gogus=(-18, 0, 0), kafa=(-25, 8, 0), **sar, **el, **diz), YUMUSAK),
            (4.3, None, YUMUSAK),
        ], 4.3, 1.95
    return f


def _bek(sure, **e):
    return dict(sure=sure, canli=0.0, agir=0.1, hareket=bekleme, **e)


SIPER = (0.62, -0.1, -0.12, 0.4, -0.75, 0.25)
SAR = dict(bos_el=(0.6, -0.32, -0.25, 0.3, -0.85, 0.3))
TUT = dict(olum=[(0, 0), (0.35, 0), (3.3, 1)])
_ISIK = lambda at, don: dict(saldiri=[(0, 1), (0.6, 1.5), (at, 1.1), (don, 1.2), (don + 0.15, 1.8), (don + 0.9, 1)],  # noqa: E731
                             darbe=[(0, 1), (0.15, 1), (0.2, 2.2), (0.8, 1.2), (1.3, 1)], olum=[(0, 1), (0.1, 1.5), (0.6, 1.1), (3.3, 0.8)])
EK = {
    1: dict(bekleme=_bek(6.0), siper=0.15, darbe=darbe(SIPER), darbe_sure=1.5, olum=olum(SAR, dict(silah=(0.6, -0.2, -0.25, 0.3, -0.9, 0.2)), otur=0.44),
            ay=dict(guc=0.45, isik=_ISIK(1.38, 2.35), tut=TUT, hilal=dict(kemik="el_R", uc=0.2, dog=0.4, at=1.38, vur=1.85, don=2.35, sonra=2.8, boy=0.3, kara=True))),
    2: dict(bekleme=_bek(6.6), siper=0.15, taban=0.03, darbe=darbe(SIPER), darbe_sure=1.5,
            olum=olum(SAR, dict(silah=("dik", 0.45, 0.42, -0.1, -0.05, 1.0)), otur=0.42, asa=("+", (0, 0, 0), (0, 0, 0))),
            ay=dict(guc=0.8, isik=_ISIK(1.4, 2.35), tut=TUT, hilal=dict(kemik="el_R", uc=0.57, dog=0.4, at=1.4, vur=1.85, don=2.35, sonra=2.9, boy=0.42))),
    3: dict(bekleme=_bek(7.4), siper=0.15, taban=0.03, darbe=darbe(SIPER, 0.08), darbe_sure=1.5, olum=olum(SAR, dict(silah=(0.6, -0.2, -0.25, 0.3, -0.9, 0.2)), otur=0.42, ayak=(-0.3, 0.03, 80)),
            tutulma=dict(saldiri=[(0, 0), (0.5, 0), (1.5, 0.9), (3.0, 0.9), (3.9, 0)]),
            ay=dict(guc=1.0, tut=TUT, isik={**_ISIK(1, 2), "saldiri": [(0, 1), (0.6, 1.3), (1.4, 2.4), (3.0, 2.2), (3.9, 1)]}, sutun=dict(bas=1.95, vur=2.15, son=3.3))),
}
SALDIRI = {1: savur, 2: asayla, 3: goge}
