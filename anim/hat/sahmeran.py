"""Şahmeran'ın hareketleri. Tarif (Murat onayı, 23 Ara 2026): yılanların şahı; bilge, gururlu, sakin.

Halkaları ağır ağır kayar, gövdesi salınır, gözü hep rakibindedir. Yerinden ayrılmadan geriye çekilip kurulur, bir an
donar, birden uzanıp zehirli ilk suyu fırlatır. Darbede halkalarının içine çekilir, sonra eskisinden dik yükselir.
Çırpınmadan ölür: gövdesi kendi halkalarının üstüne iner, başını oraya koyup uyur gibi kalır.
Yılan Kız ürkektir, tasını göğsünde korur. Şahmeran asasını uzatırken yılan başlı kuyruğu da atılır. Ulu Şahmeran
suyu iki avucunda birleştirir, çevresindeki yılanlar rakibe döner.

EK["su"]: fırlatılan zehirli su, oyun çizer. kemik (çıktığı yerler, birden çoksa ortası), at (anı), akis (kaç saniye
aktığı), kalin (kalınlığı).
"""
import math

import numpy as np

from cekirdek import CIK, DAL, YUMUSAK, birim, cerceve

GOVDE = ("karin1", "karin2", "bel", "gogus", "boyun", "kafa")


def salin(p, f, a, gec=0.75):
    """Kobra gibi yana salınma: dalga belden başa geriden gelir, baş dik ve rakibe dönük kalır."""
    top = 0.0
    for i, ad in enumerate(GOVDE[:4]):
        v = a * math.sin(f - gec * i) * (1.0, 0.9, -0.7, -0.8)[i]
        top += v
        p[ad] = p[ad] + np.array([0, v, 0.0])
    p["boyun"] = p["boyun"] + np.array([0, -0.5 * top, 0])
    p["kafa"] = p["kafa"] + np.array([0, -0.5 * top, 0])


def kay(k, p, f, a):
    """Halkaların üstünden geçen dalga: gövde yerinde süzülür, iki ucu kıpırdamaz."""
    n = len(k.halka)
    for i, ad in enumerate(k.halka):
        p[ad] = p[ad] + np.array([0, 0, a * math.sin(f - 4 * math.pi * i / n)])


def yilanlar(k, p, f, a):
    """Ulu Şahmeran'ın yılanları birbirinden habersiz bakınır."""
    for j, ad in enumerate(("ya", "yb", "yc", "yd")):
        for i, b in enumerate(k.zincirler.get(ad, ())):
            g = f * (1 + j % 2)
            p[b] = p[b] + np.array([a * 0.8 * math.sin(g + j * 1.9 - i * 0.8), 0, a * 1.6 * math.sin(g + j * 2.6 - i * 0.5)])


def bekleme(k, p, t, f):
    salin(p, f, 4.5)
    kay(k, p, f, 5)
    yilanlar(k, p, f, 8)
    u = t / k.m["bekleme"]["sure"]
    if k.m["bekleme"].get("tas"):  # ürker, tasını göğsüne çekip geri yaslanır
        g = lambda a, s: YUMUSAK(min(max((u - a) / s, 0), 1))  # noqa: E731
        kor = 0.55 + 0.45 * (g(0.45, 0.06) - g(0.8, 0.12))
        for el in ("tut_L", "tut_R"):
            p[el][:3] += np.array([-0.24, 0, 0.0]) * kor
        p["karin1"] = p["karin1"] + [9 * (kor - 0.55), 0, 0]
        p["kafa"] = p["kafa"] + [-7 * (kor - 0.55), 0, 0]


def sur(k, t, sure):
    """Süzülerek ilerler: gövde öne eğik, halkalar hızlı akar."""
    f = 2 * math.pi * t / sure
    p = k.P(govde=(0.12, 0, 0), kafa=(4, 0, 0), silah=("+", (0.02 * math.sin(f), 0, 0.06)), bos_el=("+", (0.02 * math.sin(f + 1), 0, 0.04)))
    salin(p, -f, 7)
    kay(k, p, -2 * f, 9)
    k.dalga(p, t, sure, 1.2)
    return p


def firlat(kur, don, at, son, kuyruk=None, t=(0.6, 1.0, 1.13, 1.27, 1.6)):
    """kur: geriye çekiliş, don: donup beklediği an, at: vuruş, son: uzanıp kaldığı yer (kolların pozları).
    kuyruk: (zincirler, geri, ileri) çevresindeki yılanların açısı."""
    def f(k):
        def P(atil=0, **e):
            """atil: yılanlar dipten öne (-) ya da geriye (+) atılır, başları düz kalıp rakibe bakar."""
            p = k.P(**e)
            for z in kuyruk[0] if kuyruk else ():
                l = k.zincirler[z]
                for i_, b in enumerate(l):
                    p[b] = p[b] + np.array([atil * (1.5 if i_ == 0 else -0.9 if i_ == len(l) - 1 else 0.4), 0, -atil * (1.3 if z == "ya" else 0)])
            return p
        q = lambda a: dict(atil=a)  # noqa: E731
        g, i = (kuyruk[1], kuyruk[2]) if kuyruk else (0, 0)
        return [
            (0, P(), YUMUSAK),
            (t[0], P(govde=(-0.36, 0, -0.3), gogus=(-4, 0, 8), kafa=(9, 0, -8), **kur, **q(g)), YUMUSAK),
            (t[1], P(govde=(-0.4, 0, -0.34), gogus=(-4, 0, 10), kafa=(10, 0, -10), **don, **q(g * 1.1)), YUMUSAK),
            (t[2], P(govde=(0.62, 0, 0.0), gogus=(-7, 0, -8), kafa=(14, 0, 8), **at, **q(i)), DAL),
            (t[3], P(govde=(0.7, 0, -0.03), gogus=(-8, 0, -10), kafa=(16, 0, 10), **son, **q(i * 0.85)), CIK),
            (t[4], P(govde=(0.56, 0, 0.0), gogus=(-6, 0, -8), kafa=(14, 0, 8), **son, **q(i * 0.7)), YUMUSAK),
            (t[4] + 0.9, P(), YUMUSAK),
        ], round(t[4] + 0.9, 2), t[2], []
    return f


def darbe(sakin=None):
    """Halkalarının içine çekilip alçalır, sonra ağır ağır eskisinden dik yükselir."""
    def f(k):
        P = k.P
        e = sakin or dict(silah=("+", (-0.05, 0.02, 0.0)), bos_el=("+", (-0.1, -0.05, 0.05)))
        yk = {z: (10, 0, 0) for z in ("ya", "yb", "yc", "yd", "yilanbas") if z in k.zincirler}
        return [
            (0, P(), YUMUSAK),
            (0.09, P(govde=(-0.12, 0, -0.06), gogus=(5, 3, -9), kafa=(-8, 3, 5), **e), CIK),
            (0.3, P(govde=(-0.28, 0, -0.62), gogus=(-8, 0, -4), kafa=(4, 0, 4), **e, **yk), CIK),
            (0.5, P(govde=(-0.28, 0, -0.64), gogus=(-8, 0, -2), kafa=(8, 0, 2), **e, **yk), YUMUSAK),
            (1.15, P(govde=(0.03, 0, 0.13), gogus=(5, 0, 0), kafa=(-3, 0, 0)), YUMUSAK),
            (1.35, P(govde=(0.03, 0, 0.12), gogus=(4, 0, 0), kafa=(-3, 0, 0)), YUMUSAK),
            (1.8, P(), YUMUSAK),
        ]
    return f


def uzan(k, noktalar, on):
    """Gövdeyi verilen noktalardan geçirir. on: her kemiğin önünün bakacağı yön. Kemik -> (eğ, yatır, çevir)."""
    isk, ust, d = k.isk, np.eye(3), {}
    for ad, a, b, o in zip(GOVDE, noktalar, noktalar[1:], on):
        D = cerceve(np.subtract(b, a), o) @ cerceve(isk.uc(ad) - isk.bas(ad), (1, 0, 0)).T
        R = ust.T @ D
        yat = math.asin(np.clip(R[2, 1], -1, 1))
        d[ad] = np.degrees([math.atan2(R[2, 0], R[2, 2]), yat, math.atan2(-R[0, 1], R[1, 1])])
        ust = D
    return d


def olum(yol, merkez, el, yan=1, sure=4.0, kuyruk=()):
    """yol: gövdenin halkaların üstünde yattığı eğri (belden başa), merkez: halkanın ortası, el: yatarken kollar."""
    def f(k):
        P = k.P
        n = [np.array(p, float) * (1, yan, 1) for p in yol]
        m = np.array([*merkez, 0.0])
        on = []
        for a, b in zip(n, n[1:]):
            d = (a + b) / 2 - m
            on.append(birim(np.array([d[0], d[1], 0])) + np.array([0, 0, -0.45]))
        yat = uzan(k, n, on)
        dik = [(k.isk.bas(ad), k.isk.uc(ad)) for ad in GOVDE]

        def ara(u):
            """Dikilme ile yatış arasında, gövdenin doğal eğrisini koruyan ara duruş."""
            q, o2 = [n[0]], []
            for (a, b), c, e, o_ in zip(dik, n, n[1:], on):
                boy = np.linalg.norm(b - a)
                q.append(q[-1] + boy * birim(birim(b - a) * (1 - u) + birim(e - c) * u))
                o2.append(birim(np.array([1.0, 0, 0]) * (1 - u) + o_ * u))
            return uzan(k, q, o2)
        # başını koymadan önce son kez kaldırıp bakar
        kalk = {**yat, "gogus": yat["gogus"] + [10, 0, 0], "boyun": yat["boyun"] + [16, 0, 0], "kafa": yat["kafa"] + [20, 0, 0]}

        def poz(hedef, oran, **e):
            p = P(**e)
            for ad in GOVDE:
                p[ad] = p[ad] * (1 - oran) + hedef[ad] * oran
            return p
        z = lambda a: {ad: (a, 0, 0) for ad in kuyruk}  # noqa: E731
        o = sure / 4.0
        return [(round(t * o, 3), p, e) for t, p, e in [
            (0, P(), YUMUSAK),
            (0.12, P(govde=(-0.12, 0, -0.05), gogus=(6, 3, -8), kafa=(-8, 3, 5)), CIK),
            (0.7, P(govde=(0.02, 0, 0.06), gogus=(4, 0, 0), kafa=(-6, 0, 0), silah=("+", (0.0, 0.05, -0.1)), bos_el=("+", (0, 0.05, -0.1))), YUMUSAK),
            (1.25, poz(ara(0.3), 1.0, silah=("+", (0.0, 0.05, -0.15)), bos_el=("+", (0, 0.05, -0.15)), **z(-6)), YUMUSAK),
            (1.8, poz(ara(0.65), 1.0, **el, **z(-14)), YUMUSAK),
            (2.4, poz(kalk, 1.0, **el, **z(-22)), YUMUSAK),
            (2.75, poz(kalk, 1.0, **el, **z(-26)), YUMUSAK),
            (3.35, poz(yat, 1.0, **el, **z(-32)), YUMUSAK),
            (4.0, None, YUMUSAK),
        ]], sure, round(2.4 * o, 2)
    return f


UYKU = dict(silah=(0.42, -0.25, 0.25, 0.3, -0.7, 0.6), bos_el=(0.5, -0.1, 0.1, 0.5, -0.6, 0.5))


def _yol(x, y, r, z, bas):
    """Halkanın üstünden dolanan eğri; bas: gövdenin halkadan çıktığı yer."""
    n = lambda e, z: (x + r * math.cos(math.radians(e)), y + r * math.sin(math.radians(e)), z)  # noqa: E731
    return [bas, (bas[0] - 0.12, bas[1] + 0.2, z + 0.02), n(118, z + 0.07), n(158, z + 0.05), n(188, z + 0.04), n(202, z + 0.03), n(245, z)]


def _ek(**e):
    return dict(kosu=sur, kosu_sure=1.2, darbe_sure=1.8, **e)


EK = {
    1: dict(bekleme=dict(sure=6.4, canli=0, agir=0.3, hareket=bekleme, tas=True),
            darbe=darbe(dict(silah=("+", (-0.35, 0, 0.02)), bos_el=("+", (-0.35, 0, 0.02)))),
            olum=olum(_yol(0.05, -0.08, 0.45, 0.42, (0.22, 0.0, 0.15)), (0.05, -0.08), UYKU), birak=(("tas",), 1.7),
            su=dict(kemik=["tas"], at=1.12, akis=0.22, kalin=0.09), **_ek()),
    2: dict(bekleme=dict(sure=7.0, canli=0, agir=0.2, hareket=bekleme), darbe=darbe(),
            olum=olum(_yol(0.0, 0.0, 0.45, 0.48, (0.3, 0.08, 0.2)), (0.0, 0.0), UYKU, kuyruk=("yilanbas",)),
            birak=(("asa", "sap"), 1.0, 0.0, 0.5, 0.06, 0.6),
            su=dict(kemik=["asa"], at=1.12, akis=0.28, kalin=0.11), **_ek()),
    3: dict(bekleme=dict(sure=7.6, canli=0, agir=0.2, hareket=bekleme), darbe=darbe(),
            olum=olum(_yol(0.0, 0.0, 0.42, 0.5, (0.1, 0.0, 0.2)), (0.0, 0.0), UYKU, kuyruk=("ya", "yb", "yc", "yd")),
            su=dict(kemik=["el_L", "el_R"], at=1.2, akis=0.36, kalin=0.15), **_ek()),
}
SALDIRI = {
    1: firlat(dict(silah=("+", (-0.42, 0, -0.1)), bos_el=("+", (-0.42, 0, -0.1))), dict(silah=("+", (-0.44, 0, -0.14)), bos_el=("+", (-0.44, 0, -0.14))),
              dict(silah=(0.95, -0.1, 0.12, 0.8, 0, 0.55), bos_el=(0.85, -0.3, 0.05, 0.9, 0, 0.3)),
              dict(silah=(0.92, -0.1, 0.25, 0.3, 0, 0.95), bos_el=(0.8, -0.2, 0.1, 0.9, 0, 0.4))),
    2: firlat(dict(silah=(0.3, 0.45, 0.25, -0.1, 0.05, 1), bos_el=(0.45, 0.1, 0.0, 0.8, 0, 0.5)), dict(silah=(0.2, 0.45, 0.32, -0.25, 0.05, 1), bos_el=(0.5, 0.1, 0.05, 0.8, 0, 0.5)),
              dict(silah=(0.92, 0.15, 0.1, 0.9, -0.05, 0.42), bos_el=(-0.2, 0.7, -0.1, 0.0, 0.9, 0.2)),
              dict(silah=(0.95, 0.1, 0.05, 0.95, -0.05, 0.25), bos_el=(-0.3, 0.7, -0.1, -0.1, 0.9, 0.2)), (("yilanbas",), 14, -26)),
    3: firlat(dict(silah=(0.15, 0.6, 0.35, 0.3, 0.3, 0.9), bos_el=(0.15, 0.6, 0.35, 0.3, 0.3, 0.9)), dict(silah=(0.42, -0.28, -0.05, 0.7, -0.2, 0.6), bos_el=(0.42, -0.28, -0.05, 0.7, -0.2, 0.6)),
              dict(silah=(0.95, -0.2, 0.08, 0.8, 0, 0.55), bos_el=(0.95, -0.2, 0.08, 0.8, 0, 0.55)),
              dict(silah=(0.95, -0.12, 0.1, 0.8, 0.2, 0.5), bos_el=(0.95, -0.12, 0.1, 0.8, 0.2, 0.5)), (("ya", "yb", "yc", "yd"), 12, -32), (0.5, 1.05, 1.2, 1.36, 1.85)),
}
