"""Dağ Hanı'nın hareketleri. Tarif (Murat onayı, 23 Ara 2026): dağın sahibi; ağırbaşlı, sabırlı, kendisi dövüşmez, dağa buyurur.

Yerinden ayrılmaz. Yere vurur, önünde kaya yükselir, tek hareketiyle rakibe uçar. Darbede ayakları oynamaz, başını ağır
ağır rakibe çevirir. Devrilmez: önce bir dizi, sonra öteki iner, başı göğsüne düşer, oturduğu yerde taş kesilir.
Dağ İyesi asasına yaslanır; tek taş kaldırıp fırlatır. Dağ Hanı'nın iki kayası birbirinin çevresinde dönüp rakibi iki
yandan ezer. Ulu Dağ Han silahsızdır: ayağını yere vurur, toprak kabararak ilerler, rakibin önünden dev bir kaya
çıkıp çarpar ve dağılır (Murat, 24 Ara 2026).

Kayanın kendisi modelde yoktur, oyun çizer. EK["kaya"]: yer (önündeki nokta), cik (yerden kopma anı), kalk (duracağı
yükseklik) ve asili (oraya varma süresi), at (uçma anı), boy (yarıçap), tur (iki kayanın dönüşü). Ulu Dağ Han'da cik
ayağının yere değdiği, at dev kayanın fışkırdığı an. siper: darbe hareketi vuruştan bu kadar önce
başlar, kalkan yetişsin.
"""
import math

from cekirdek import CIK, DAL, YUMUSAK
from tepegoz import adim


def bekleme(k, p, t, f):
    """Dağ gibi durur; bir kez sakalını sıvazlar, sonra başını kaldırıp rakibe yukarıdan bakar."""
    b = k.m["bekleme"]
    u = t / b["sure"]
    g = lambda a, s: YUMUSAK(min(max((u - a) / s, 0), 1))  # noqa: E731
    siv = g(0.08, 0.1) - g(0.42, 0.1)
    bak = g(0.54, 0.12) - g(0.86, 0.12)
    in_ = g(0.18, 0.2)
    yan = b.get("sakal_eli", -1) * k.s
    x, y, z, boy = b["sakal"]
    el = "tut_" + ("L" if yan > 0 else "R")
    p[el] = p[el] + (k.el(yan, (x + 0.05 * in_, y, z - boy * in_, 0.25, -0.75, 0.5 - 0.5 * in_)) - p[el]) * siv
    p["kafa"] = p["kafa"] + [8 * bak - 4 * siv - 3 * in_ * siv, 0, 0]
    p["gogus"] = p["gogus"] + [4 * bak - 1.5 * siv, 0, 0]
    p["bel"] = p["bel"] + [2 * bak, 0, 0]


def yuru(k, t, sure):
    return adim(k, t, sure)


def asayla(k):
    """Dağ İyesi: asasını yere vurur, boş elini kaldırınca kaya kalkar, elini uzatınca uçar."""
    P = k.P
    vur = None  # asanın ucu yerinde
    return [
        (0, P(), YUMUSAK),
        (0.5, P(govde=(-0.02, 0, 0.0), kalca=(2, 0, 3), bel=(3, 0, 2), gogus=(6, 0, 4), kafa=(-2, 0, -6),
                silah=("+", (0.0, 0.04, 0.42), (0, 0, 0)), bos_el=(0.35, 0.2, -0.75, 0.6, 0, -0.8)), YUMUSAK),
        (0.64, P(govde=(-0.02, 0, 0.0), kalca=(2, 0, 3), bel=(3, 0, 2), gogus=(7, 0, 4), kafa=(-3, 0, -6),
                 silah=("+", (0.0, 0.04, 0.47), (0, 0, 0)), bos_el=(0.35, 0.2, -0.77, 0.6, 0, -0.8)), YUMUSAK),
        (0.78, P(govde=(0.03, 0, -0.05), kalca=(-4, 0, 0), bel=(-4, 0, 0), gogus=(-6, 0, -2), kafa=(8, 0, 2),
                 silah=vur, bos_el=(0.42, 0.15, -0.8, 0.7, 0, -0.7)), DAL),
        (0.92, P(govde=(0.03, 0, -0.05), kalca=(-4, 0, 0), bel=(-4, 0, 0), gogus=(-5, 0, 0), kafa=(7, 0, 0),
                 silah=vur, bos_el=(0.5, 0.1, -0.7, 0.9, 0, -0.1)), YUMUSAK),
        (1.38, P(govde=(-0.02, 0, 0.0), kalca=(2, 0, -3), bel=(3, 0, -3), gogus=(6, 0, -6), kafa=(2, 0, 10),
                 bos_el=(0.62, 0.12, 0.3, 0.6, 0, 0.8)), YUMUSAK),
        (1.6, P(govde=(-0.03, 0, 0.0), kalca=(2, 0, -6), bel=(3, 0, -5), gogus=(6, 0, -10), kafa=(1, 0, 18),
                bos_el=(0.4, 0.2, 0.28, 0.4, 0.1, 0.9)), YUMUSAK),
        (1.76, P(govde=(0.05, 0, -0.03), kalca=(-3, 0, 5), bel=(-4, 0, 6), gogus=(-7, 0, 12), kafa=(8, 0, -20),
                 bos_el=(0.96, -0.05, 0.12, 0.95, 0, 0.3)), DAL),
        (2.1, P(govde=(0.05, 0, -0.03), kalca=(-3, 0, 5), bel=(-3, 0, 6), gogus=(-6, 0, 11), kafa=(7, 0, -19),
                bos_el=(0.94, -0.05, 0.06, 0.95, 0, 0.1)), YUMUSAK),
        (2.7, P(), YUMUSAK),
    ], 2.7, 1.72, []


def topuzla(k):
    """Dağ Hanı: topuzu yere iner, iki kaya kalkar. Topuzu başının üstünde dönerken kayalar
    birbirinin çevresinde döner, topuz inince rakibi iki yandan ezerler."""
    P = k.P
    d = dict(ayakS=(-0.05, 0.05, 0), ayakB=(0.1, 0.03, 0))
    return [
        (0, P(), YUMUSAK),
        (0.45, P(govde=(-0.04, 0.02, -0.03), kalca=(4, 0, 8), bel=(4, 0, 5), gogus=(8, 0, 8), kafa=(-4, 0, -16),
                 silah=(0.35, 0.4, 0.3, 0.1, 0.3, 0.95), bos_el=(0.4, 0.2, -0.6, 0.7, 0, -0.5), **d), YUMUSAK),
        (0.72, P(govde=(-0.05, 0.02, 0.0), kalca=(6, 0, 8), bel=(6, 0, 5), gogus=(11, 0, 8), kafa=(-6, 0, -16),
                 silah=(0.2, 0.35, 0.72, -0.5, 0.15, 0.85), bos_el=(0.45, 0.2, -0.45, 0.7, 0, -0.2), **d), YUMUSAK),
        (0.88, P(govde=(0.12, 0, -0.17), kalca=(-14, 0, -4), bel=(-13, 0, -4), gogus=(-20, 0, -5), kafa=(24, 0, 8),
                 silah=(0.75, 0.05, -0.55, 0.8, -0.05, -0.6), bos_el=(-0.2, 0.45, -0.5, 0.1, 0.5, -0.7), **d), DAL),
        (1.04, P(govde=(0.12, 0, -0.18), kalca=(-14, 0, -4), bel=(-13, 0, -4), gogus=(-20, 0, -5), kafa=(26, 0, 8),
                 silah=(0.72, 0.05, -0.55, 0.8, -0.05, -0.6), bos_el=(-0.2, 0.45, -0.5, 0.1, 0.5, -0.7), **d), YUMUSAK),
        (1.42, P(govde=(-0.03, 0.02, -0.03), kalca=(4, 0, 6), bel=(5, 0, 5), gogus=(9, 0, 8), kafa=(0, 0, -14),
                 silah=(0.3, 0.3, 0.7, 0.35, 0.1, 0.95), bos_el=(0.5, 0.25, 0.1, 0.7, 0.1, 0.6), **d), YUMUSAK),
        # topuzu başının üstünde döner, kayalar da onunla
        (1.68, P(govde=(-0.03, -0.02, -0.02), kalca=(4, 0, -5), bel=(4, 0, -4), gogus=(8, 0, -6), kafa=(1, 0, 10),
                 silah=(0.35, 0.05, 0.75, 0.3, -0.5, 0.8), bos_el=(0.55, 0.2, 0.18, 0.7, 0, 0.7), **d), YUMUSAK),
        (1.94, P(govde=(-0.04, 0.03, -0.02), kalca=(5, 0, 7), bel=(6, 0, 6), gogus=(10, 0, 9), kafa=(-1, 0, -16),
                 silah=(0.15, 0.35, 0.72, -0.4, 0.35, 0.85), bos_el=(0.5, 0.3, 0.12, 0.7, 0.2, 0.6), **d), YUMUSAK),
        (2.2, P(govde=(-0.03, -0.01, -0.02), kalca=(4, 0, -4), bel=(4, 0, -3), gogus=(9, 0, -5), kafa=(1, 0, 8),
                silah=(0.32, 0.05, 0.76, 0.2, -0.45, 0.85), bos_el=(0.5, 0.25, 0.2, 0.7, 0, 0.7), **d), YUMUSAK),
        (2.4, P(govde=(-0.05, 0.02, -0.01), kalca=(6, 0, 8), bel=(7, 0, 5), gogus=(12, 0, 8), kafa=(-6, 0, -16),
                silah=(0.15, 0.32, 0.74, -0.55, 0.15, 0.85), bos_el=(0.45, 0.3, 0.2, 0.6, 0.2, 0.7), **d), YUMUSAK),
        (2.54, P(govde=(0.1, 0, -0.1), kalca=(-7, 0, -5), bel=(-7, 0, -4), gogus=(-11, 0, -6), kafa=(12, 0, 10),
                 silah=(0.92, 0.1, 0.12, 0.95, -0.05, 0.25), bos_el=(-0.1, 0.5, -0.35, 0.2, 0.7, -0.3), **d), DAL),
        (2.95, P(govde=(0.09, 0, -0.09), kalca=(-6, 0, -5), bel=(-6, 0, -4), gogus=(-9, 0, -6), kafa=(10, 0, 10),
                 silah=(0.9, 0.1, 0.04, 0.95, -0.05, 0.1), bos_el=(-0.1, 0.45, -0.45, 0.2, 0.6, -0.5), **d), YUMUSAK),
        (3.6, P(), YUMUSAK),
    ], 3.6, 2.5, []


def yar(k):
    """Ulu Dağ Han: ayağını kaldırıp yere vurur, toprak kabararak ilerler; açık eli kalkınca rakibin önünde kaya fışkırır."""
    P = k.P
    d = dict(ayakB=(0.2, 0.02, 0))
    kal = dict(bos_el=("+", (0.08, 0.02, 0.05)))
    return [
        (0, P(), YUMUSAK),
        (0.5, P(govde=(-0.03, 0.1, 0.0), kalca=(4, 5, 5), bel=(4, -4, 2), gogus=(7, -2, 5), kafa=(-3, 0, -10),
                silah=(0.45, 0.35, -0.2, 0.7, 0.2, 0.3), ayakB=(0.22, 0.02, 0.3, -16), **kal), YUMUSAK),
        (0.78, P(govde=(-0.04, 0.1, 0.02), kalca=(6, 6, 5), bel=(5, -4, 2), gogus=(10, -2, 6), kafa=(-5, 0, -11),
                 silah=(0.4, 0.4, 0.05, 0.6, 0.2, 0.6), ayakB=(0.24, 0.02, 0.4, -20), **kal), YUMUSAK),
        (0.95, P(govde=(0.08, -0.04, -0.17), kalca=(-10, -2, 0), bel=(-9, 0, 0), gogus=(-14, 0, 0), kafa=(20, 0, 0),
                 silah=(0.35, 0.4, -0.75, 0.7, 0.1, -0.6), **d, **kal), DAL),
        (1.12, P(govde=(0.08, -0.04, -0.18), kalca=(-10, -2, 0), bel=(-9, 0, 0), gogus=(-14, 0, 0), kafa=(23, 0, 0),
                 silah=(0.38, 0.38, -0.74, 0.8, 0.1, -0.5), **d, **kal), YUMUSAK),
        (1.44, P(govde=(0.06, -0.02, -0.14), kalca=(-7, -1, 0), bel=(-6, 0, 0), gogus=(-9, 0, 0), kafa=(18, 0, 0),
                 silah=(0.65, 0.22, -0.5, 0.9, 0, 0.1), **d, **kal), YUMUSAK),
        (1.64, P(govde=(0.02, 0, -0.07), kalca=(1, 0, -3), bel=(2, 0, -3), gogus=(4, 0, -5), kafa=(5, 0, 8),
                 silah=(0.75, 0.15, 0.45, 0.6, 0, 0.8), **d, **kal), DAL),
        (2.3, P(govde=(0.02, 0, -0.06), kalca=(1, 0, -3), bel=(2, 0, -3), gogus=(4, 0, -5), kafa=(4, 0, 8),
                silah=(0.72, 0.15, 0.5, 0.55, 0, 0.85), **d, **kal), YUMUSAK),
        (3.2, P(), YUMUSAK),
    ], 3.2, 1.72, []


def darbe(g=1.0, kalkan=None):
    def f(k):
        """Ayakları oynamaz: omzu sarsılır, başı yana düşer; sonra ağır ağır doğrulup rakibine bakar."""
        P = k.P
        if kalkan:  # vurulmadan az önce kalkanını önüne alır, darbe kalkanı göğsüne iter
            return [
                (0, P(), YUMUSAK),
                (0.12, P(govde=(0.02, 0, -0.03), bel=(-1, 0, 8), gogus=(-3, 0, 20), kafa=(0, 0, -26), bos_el=kalkan), CIK),
                (0.17, P(govde=(0.02, 0, -0.03), bel=(-1, 0, 8), gogus=(-3, 0, 20), kafa=(0, 0, -26), bos_el=kalkan), YUMUSAK),
                (0.25, P(govde=(-0.03 * g, 0, -0.05), bel=(1, 0, 6), gogus=(2, 0, 15), kafa=(-6, 0, -20), bos_el=(kalkan[0] - 0.13, *kalkan[1:])), CIK),
                (0.6, P(govde=(-0.02 * g, 0, -0.04), bel=(0, 0, 7), gogus=(0, 0, 17), kafa=(-2, 0, -23), bos_el=(kalkan[0] - 0.08, *kalkan[1:])), YUMUSAK),
                (0.95, P(govde=(0, 0, 0), gogus=(3, 0, 2), kafa=(7, 0, -2), bos_el=("+", (0.1, 0, 0.08))), YUMUSAK),
                (1.3, P(), YUMUSAK),
            ]
        return [
            (0, P(), YUMUSAK),
            (0.08, P(govde=(-0.02 * g, 0, -0.01), bel=(1, 0, -4 * g), gogus=(4 * g, 3 * g, -11 * g), kafa=(-4, -3, -10 * g)), CIK),
            (0.2, P(govde=(-0.03 * g, 0, -0.03), bel=(0, 0, -5 * g), gogus=(1, 4 * g, -13 * g), kafa=(-12, -4, -14 * g)), CIK),
            (0.42, P(govde=(-0.02 * g, 0, -0.025), bel=(0, 0, -4 * g), gogus=(-1, 3 * g, -9 * g), kafa=(-14, -3, -14 * g)), YUMUSAK),
            (0.85, P(govde=(0, 0, 0), gogus=(3, 0, 0), kafa=(7, 0, 0)), YUMUSAK),
            (1.3, P(), YUMUSAK),
        ]
    return f


def olum(el, son, bas=(-26, 0, 0), otur=0.61):
    """el: çökerken tutunuşu, son: taş kesildiği duruş (silah ve bos_el), otur: kalçanın ineceği pay (uzun etek yere değince durur)."""
    def f(k):
        P, h = k.P, k.hz
        tek = dict(ayakS=(-0.62 * h, 0.02, 0.1, 62), ayakB=(0.16, 0.03, 0))
        et = dict(etekon=(28, 0, 0), etekarka=(-28, 0, 0))
        diz = dict(**et, ayakS=(-0.62 * h, 0.02, 0.1, 66), ayakB=(-0.6 * h, 0.03, 0.1, 66))
        return [
            (0, P(), YUMUSAK),
            (0.1, P(govde=(-0.04, 0, -0.03), bel=(3, 0, -4), gogus=(8, 3, -10), kafa=(8, 0, 4)), CIK),
            *([(0.3, P(govde=(-0.02, 0.01, -0.04), gogus=(2, 2, -4), kafa=(2, 0, 2), silah=("+", (0.3, -0.05, 0.12), (-0.2, 0, 0))), YUMUSAK)] if "dayak" in k.m else []),
            (0.5, P(govde=(0.0, 0.02, -0.07), kalca=(-3, 2, 0), bel=(-5, 2, 0), gogus=(-9, 2, 0), kafa=(-6, 0, 0), **el), YUMUSAK),
            (1.05, P(govde=(-0.04, 0.02, -min(0.44, otur) * h), kalca=(-2, 4, 0), bel=(-4, -2, 0), gogus=(-9, -2, 0), kafa=(-4, 0, 0), **el, **tek), DAL),
            (1.15, P(govde=(-0.04, 0.02, -min(0.43, otur - 0.01) * h), kalca=(-3, 4, 0), bel=(-6, -2, 0), gogus=(-12, -2, 0), kafa=(-8, 0, 0), **el, **tek), CIK),
            # son kez doğrulup rakibine bakar
            (1.6, P(govde=(-0.04, 0.02, -min(0.43, otur - 0.01) * h), kalca=(0, 3, 0), bel=(-1, -2, 0), gogus=(1, -1, 0), kafa=(9, 0, 0), **el, **tek), YUMUSAK),
            (2.05, P(govde=(-0.12 * h, 0, -min(0.5, otur - 0.02) * h), kalca=(-1, 0, 0), bel=(-4, 0, 0), gogus=(-7, 0, 0), kafa=(0, 0, 0), **el, **diz), DAL),
            (2.5, P(govde=(-0.24 * h, 0, -(otur - 0.01) * h), kalca=(-3, 0, 0), bel=(-6, 0, 0), gogus=(-10, 0, 0), kafa=(-6, 0, 0), **son, **diz), YUMUSAK),
            (2.95, P(govde=(-0.24 * h, 0, -otur * h), kalca=(-4, 0, 0), bel=(-7, 0, 0), gogus=(-12, 0, 0), kafa=bas, **son, **diz), DAL),
            (3.05, P(govde=(-0.24 * h, 0, -otur * h), kalca=(-4, 0, 0), bel=(-7, 0, 0), gogus=(-12, 0, 0), kafa=(bas[0] + 4, 0, 0), **son, **diz), CIK),
            (3.7, None, YUMUSAK),
        ], 3.7, 2.05
    return f


def _ek(**e):
    return dict(kosu=yuru, kosu_sure=1.3, darbe_sure=1.3, adim=0.17, **e)


KALKAN = (0.62, -0.35, -0.02, 0.2, -0.9, 0.15)  # kalkanlı kol göğsün önünde
EK = {
    1: dict(bekleme=dict(sure=7.0, canli=0.15, agir=0.6, hareket=bekleme, sakal=(0.52, -0.5, -0.12, 0.3)), darbe=darbe(1.2),
            olum=olum(dict(silah=("dik", 0.75, 0.2, -0.5, 0.05, 0.85), bos_el=(0.6, -0.5, -0.2, 0.3, -0.8, 0.4)),
                      dict(silah=("dik", 0.75, 0.2, -0.62, 0.08, 0.78), bos_el=(0.5, -0.5, -0.2, 0.3, -0.8, 0.4)), otur=0.47),
            kaya=dict(yer=(1.2, 0.3), cik=0.8, asili=0.6, kalk=1.05, at=1.72, boy=0.2), **_ek()),
    2: dict(bekleme=dict(sure=7.0, canli=0.12, agir=0.5, hareket=bekleme, sakal=(0.5, -0.55, -0.12, 0.3)), darbe=darbe(0.8),
            olum=olum(dict(silah=(0.6, 0.1, -0.5, 0.35, -0.1, -0.9), bos_el=(0.45, 0.0, -0.75, 0.6, 0, -0.7)),
                      dict(silah=(0.55, 0.1, -0.55, 0.7, -0.2, -0.65), bos_el=(0.35, 0.05, -0.75, 0.6, 0, -0.7)), otur=0.36),
            kaya=dict(yer=(1.5, 0.0), cik=0.9, asili=0.55, kalk=1.35, at=2.5, boy=0.3, tur=1.75), **_ek()),
    3: dict(siper=0.15, gerilme=0.08, bekleme=dict(sure=7.6, canli=0.08, agir=0.4, hareket=bekleme, sakal=(0.5, -0.5, -0.12, 0.35), sakal_eli=1), darbe=darbe(0.5, KALKAN),
            olum=olum(dict(silah=(0.45, 0.0, -0.75, 0.6, 0, -0.7)), dict(silah=(0.35, 0.05, -0.75, 0.6, 0, -0.7)), otur=0.4),
            kaya=dict(yer=(0.75, 0.1), cik=0.95, at=1.62, boy=0.62), **_ek()),
}
SALDIRI = {1: asayla, 2: topuzla, 3: yar}
