"""Merküt'ün hareketleri. Tarif (Murat onayı, 23 Ara 2026): göğün habercisi, kutu taşıyan ulu kartal; ağırbaşlı ve keskin.

Göğsü ileride dimdik durur, başını kısa ve kesik hareketlerle çevirip gözünü rakibe diker, ara sıra tüylerini kabartıp
silkelenir. Saldırıda güçlü çırpışlarla yükselir, havada bir an asılı kalır, kanatlarını kapatıp taş gibi dalar, son anda
açıp pençeleriyle vurur, süzülerek yerine döner. Darbede bir kanadını önüne siper eder. Düşerken bir kanadı kırılıp
sarkar, öbürüyle kalkmayı dener, son kez göğe bakar, yan devrilir ve kanadı üstünü örter.
Ak Merküt alçaktan, aceleyle dalar ve inerken sendeler. Gök Merküt en yükseğe çıkar, dalarken alt kanatlarıyla yön verir.
"""
import math

import numpy as np

from cekirdek import CIK, DAL, YUMUSAK

YUKARI, ASAGI, ACIK = (60, 52, 44), (-26, -36, -48), (16, 10, 2)
YARI = np.array((14, -8, -28))  # kanadın gövdeden ayrılmış, gevşek hâli; beklerken kapalıdır (durus, bkz. kapat.py)
DALIS = dict(kanat=(24, -22, -46), geri=(46, 26, 20))


def _iki(p):
    """İki çift kanadın aynı anda verildiği kısaltma: alt çift üsttekini az geriden izler."""
    if "kanat" in p and "kanatb" not in p:
        p["kanatb"] = tuple(0.8 * a - 8 for a in p["kanat"])
    return p


def bekleme(k, t, sure):
    m = k.m["bekleme"]
    f = 2 * math.pi * t / sure
    n, u = math.sin(2 * f), t / sure
    g = lambda a, s: YUMUSAK(min(max((u - a) / s, 0), 1))  # noqa: E731
    h = 0.13 / sure  # baş bir yerden öbürüne çok hızlı döner, sonra kilitlenir
    bak = 26 * (g(0.14, h) - g(0.25, h)) - 30 * (g(0.42, h) - g(0.52, h))
    yat = 14 * (g(0.32, h) - g(0.42, h)) - 10 * (g(0.86, h) - g(0.94, h))
    kabar = g(0.58, 0.07) - g(0.72, 0.08)
    silk = kabar * math.sin(2 * math.pi * 7 * t)
    w = {c: tuple(k.dinlen(c) + np.array((3, 4, 5)) * math.sin(2 * f - 0.6 * c.startswith("kanatb")) + kabar * np.array((12, 16, 20)) + silk * np.array((3, 6, 8)))
         for c in (*k.ciftler, *(c + "R" for c in k.ciftler if c + "R" in k.durus))}
    p = k.P(govde=(0.01 * math.sin(f), 0.018 * m.get("agir", 1) * math.sin(f), -0.015 + 0.01 * n), egim=(1.5 * n + 2 * kabar, 1.2 * math.sin(f), 0),
            gogus=(2 * n + 3 * kabar, 2.5 * silk, 0), boyun=(3 * n - 5 * kabar, 3 * silk, 0.3 * bak), kafa=(-2 * n + 2 * kabar, yat + 9 * silk, 0.8 * bak),
            kuyruk=(3 * n + 6 * kabar, 0, 6 * math.sin(f - 0.8) + 10 * silk), geri=k.geri, geriR=k.geriR, burk=k.burk, **w)
    k.dalga(p, t, sure)
    return p


def dalis(yuk=1.75, asili=0.38, hiz=1.0, sende=0.0, agir=0.0):
    """yuk: çıktığı yükseklik (kalça boyu), asili: havada bekleme, hiz: tırmanışın hızı, sende: inişte tökezleme, agir: inişin ağırlığı."""
    def f(k):
        h = k.boy
        P = lambda **a: k.P(**_iki(a))  # noqa: E731
        dort = "kanatb" in k.ciftler
        a = lambda x, z, e, y=0.0: (x * h, y * h, z * h, e, 0, 1)  # noqa: E731
        sark = dict(L=a(-0.12, 0.08, 45), R=a(-0.18, 0.06, 50))
        pence = dict(L=a(0.62, 0.42, -46), R=a(0.52, 0.32, -40))
        z = lambda q: q * h * yuk  # noqa: E731
        dal = dict(DALIS, kanatb=(8, -10, -24)) if dort else DALIS  # alt kanatlar yarı açık, yön verir
        v = [(0, P(), YUMUSAK)]
        t = 0.0

        def ek(dt, p, e):
            nonlocal t
            t = round(t + dt, 3)
            v.append((t, p, e))
        ek(0.34 * hiz, P(govde=(-0.06 * h, 0, -0.3 * h), egim=(-9, 0, 0), gogus=(-4, 0, 0), boyun=(14, 0, 0), kafa=(4, 0, 0), kuyruk=(10, 0, 0), kanat=YUKARI), YUMUSAK)
        ek(0.17 * hiz, P(govde=(0, 0, z(0.3)), egim=(12, 0, 0), boyun=(-6, 0, 0), kafa=(-4, 0, 0), kuyruk=(-10, 0, 0), kanat=ASAGI, ayak=dict(L=a(-0.03, 0.02, 40), R=a(-0.06, 0.02, 44))), DAL)
        ek(0.2 * hiz, P(govde=(-0.04 * h, 0, z(0.52)), egim=(16, 0, 0), boyun=(-10, 0, 0), kafa=(-8, 0, 0), kuyruk=(-14, 0, 0), kanat=YUKARI, ayak=sark), YUMUSAK)
        ek(0.18 * hiz, P(govde=(-0.08 * h, 0, z(0.86)), egim=(14, 0, 0), boyun=(-10, 0, 0), kafa=(-10, 0, 0), kuyruk=(-10, 0, 0), kanat=ASAGI, ayak=sark), DAL)
        ek(0.22 * hiz, P(govde=(-0.1 * h, 0, z(1.0)), egim=(12, 0, 0), boyun=(-14, 0, 0), kafa=(-22, 0, 0), kuyruk=(-14, 0, 0), kanat=(30, 26, 18), ayak=sark), CIK)
        # havada asılı: hedefini seçer
        ek(asili, P(govde=(-0.13 * h, 0, z(1.03)), egim=(9, 0, 0), boyun=(-16, 0, 0), kafa=(-26, 8, 0), kuyruk=(-10, 0, 0), kanat=ACIK, ayak=sark), YUMUSAK)
        ek(0.15, P(govde=(-0.12 * h, 0, z(1.06)), egim=(-22, 0, 0), boyun=(4, 0, 0), kafa=(4, 0, 0), kuyruk=(6, 0, 0), kanat=(44, 10, -16), geri=(26, 14, 10), ayak=sark), YUMUSAK)
        basla = t
        ek(0.13, P(govde=(0, 0, z(0.86)), egim=(-52, 0, 0), gogus=(-4, 0, 0), boyun=(20, 0, 0), kafa=(22, 0, 0), kuyruk=(2, 0, 0), **dal, ayak=sark), YUMUSAK)
        ek(0.17, P(govde=(0.02 * h, 0, max(z(0.28), 0.45 * h)), egim=(-48, 0, 0), gogus=(-4, 0, 0), boyun=(22, 0, 0), kafa=(22, 0, 0), kuyruk=(4, 0, 0), **dal, ayak=sark), lambda u: u ** 1.5)
        # kanatlar bir anda açılır, pençeler öne gelir
        ek(0.1, P(govde=(0.04 * h, 0, 0.36 * h), egim=(26, 0, 0), gogus=(8, 0, 0), boyun=(-18, 0, 0), kafa=(-14, 0, 0), kuyruk=(-26, 0, 0), kanat=(56, 44, 30), geri=(-16, 0, 0), ayak=pence), YUMUSAK)
        vur = t
        ek(0.09, P(govde=(0.1 * h, 0, 0.26 * h), egim=(20, 0, 0), gogus=(2, 0, 0), boyun=(-26, 0, 0), kafa=(-10, 0, 0), kuyruk=(-20, 0, 0), kanat=(30, 24, 14), geri=(-20, 0, 0), ayak=pence), DAL)
        ek(0.16, P(govde=(0.0, 0, 0.34 * h), egim=(26, 0, 0), gogus=(4, 0, 0), boyun=(-20, 0, 0), kafa=(-12, 0, 0), kuyruk=(-20, 0, 0), kanat=YUKARI, geri=(-10, 0, 0),
                   ayak=dict(L=a(0.3, 0.3, 0), R=a(0.22, 0.24, 6))), YUMUSAK)
        birak = t
        ek(0.2, P(govde=(-0.04 * h, 0, 0.9 * h), egim=(24, 0, 0), boyun=(-16, 0, 0), kafa=(-10, 0, 0), kuyruk=(-22, 0, 0), kanat=ASAGI, ayak=sark), DAL)
        ek(0.24, P(govde=(-0.04 * h, 0, 0.98 * h), egim=(18, 0, 0), boyun=(-14, 0, 0), kafa=(-8, 0, 0), kuyruk=(-16, 0, 0), kanat=(46, 38, 28), ayak=sark), YUMUSAK)
        # kanat gerip süzülerek yerine iner
        ek(0.36, P(govde=(0, 0, 0.62 * h), egim=(14, 0, 0), boyun=(-12, 0, 0), kafa=(-6, 0, 0), kuyruk=(-14, 0, 0), kanat=ACIK, ayak=dict(L=a(0.05, 0.02, 20), R=a(0.0, 0.02, 24))), YUMUSAK)
        ek(0.2, P(govde=(0, 0, 0.16 * h), egim=(16, 0, 0), boyun=(-10, 0, 0), kafa=(-6, 0, 0), kuyruk=(-12, 0, 0), kanat=(50, 42, 32), ayak=dict(L=(0.04, 0, 0.18 * h, -8), R=(-0.02, 0, 0.14 * h, 0))), YUMUSAK)
        indi = t + 0.08
        ek(0.13, P(govde=(0.02 * h, 0, -(0.2 + agir) * h), egim=(-6 - 14 * agir, 0, 0), boyun=(-6, 0, 0), kafa=(8, 0, 0), kuyruk=(8, 0, 0), kanat=(36, 24, 10)), DAL)
        if agir:
            ek(0.22, P(govde=(0.02 * h, 0, -(0.16 + agir) * h), egim=(-6 - 12 * agir, 0, 0), boyun=(-2, 0, 0), kafa=(8, 0, 0), kuyruk=(6, 0, 0), kanat=(24, 10, -6)), YUMUSAK)
        if sende:
            ek(0.17, P(govde=(0.2 * h, 0.05, -0.2 * h), egim=(-16, 9, -6), boyun=(12, -6, 0), kafa=(8, -8, 0), kuyruk=(16, 0, 10), kanat=(50, 44, 36), kanatR=(14, 4, -8), ayak=dict(L=(0.3 * h, 0, 0), R=(0, 0, 0.03, 25))), YUMUSAK)
            ek(0.24, P(govde=(0.12 * h, -0.02, -0.08 * h), egim=(4, -5, 4), boyun=(2, 4, 0), kafa=(-2, 4, 0), kuyruk=(-4, 0, -6), kanat=(24, 14, 4), kanatR=(40, 32, 22), ayak=dict(L=(0.3 * h, 0, 0), R=(0.16 * h, 0, 0.08 * h, 10))), YUMUSAK)
        ek(0.45, P(), YUMUSAK)
        k.m["yol"]["iz"] = [[0, 0], [basla, 0], [round(basla + 0.13, 3), 0.18], [round(vur - 0.1, 3), 0.86], [vur, 1], [birak, 0.97], [round(birak + 0.44, 3), 0.62], [round(indi, 3), 0], [t, 0]]
        return v, t, vur, []
    return f


def darbe(g=1.0):
    """Bir kanadını önüne siper eder, geri sekip pençeleriyle yere tutunur; tüyleri kabarır."""
    def f(k):
        h, d = k.boy, YARI
        P = lambda **a: k.P(**_iki(a))  # noqa: E731
        w = lambda *a: tuple(d + np.array(a))  # noqa: E731
        siper = dict(kanat=(2, -20, -34), geri=k.m.get("siper_geri", (-58, -40, -26)))
        sag = lambda *a: dict(kanatR=w(*a), geriR=(6, 0, 0))  # noqa: E731
        geri = dict(L=(-0.16 * h * g, 0, 0), R=(-0.34 * h * g, 0, 0))
        return [
            (0, P(), YUMUSAK),
            (0.09, P(govde=(-0.06 * h * g, 0.01, -0.04 * h), egim=(5, 0, -10), gogus=(4, 0, -8), boyun=(8, 0, 10), kafa=(-14, 0, 6), kuyruk=(6, 0, 0), kanat=(20, -6, -20), geri=(-40, -16, -8), **sag(16, 20, 24)), CIK),
            (0.24, P(govde=(-0.24 * h * g, 0.02, 0.06 * h), egim=(10, 0, -14), gogus=(4, 0, -10), boyun=(-6, 0, 14), kafa=(-6, 0, 10), kuyruk=(12, 0, 0), **siper, **sag(26, 30, 34),
                     ayak=dict(L=(-0.1 * h * g, 0, 0.1 * h, 10), R=(-0.26 * h * g, 0, 0.12 * h, 14))), YUMUSAK),
            (0.4, P(govde=(-0.28 * h * g, 0.02, -0.2 * h), egim=(-4, 0, -14), gogus=(-4, 0, -10), boyun=(-4, 0, 14), kafa=(4, 0, 10), kuyruk=(-6, 0, 0), **siper, **sag(12, 10, 4), ayak=geri), DAL),
            (0.62, P(govde=(-0.27 * h * g, 0.02, -0.16 * h), egim=(-2, 0, -12), gogus=(-2, 0, -8), boyun=(4, 0, 12), kafa=(2, 0, 8), kuyruk=(-2, 0, 0), kanat=(8, -14, -28), geri=(-46, -22, -12), **sag(10, 10, 8), ayak=geri), YUMUSAK),
            # tüylerini kabartıp doğrulur
            (0.76, P(govde=(-0.2 * h * g, 0, -0.08 * h), egim=(3, 5, 0), gogus=(4, 4, 0), boyun=(4, 0, 0), kafa=(2, -10, 0), kuyruk=(4, 0, 8), kanat=w(18, 24, 28), geri=(14, 6, 0), ayak=geri), YUMUSAK),
            (0.86, P(govde=(-0.16 * h * g, 0, -0.07 * h), egim=(3, -5, 0), gogus=(4, -4, 0), boyun=(4, 0, 0), kafa=(2, 10, 0), kuyruk=(4, 0, -8), kanat=w(8, 8, 8), geri=(24, 8, 0), ayak=geri), YUMUSAK),
            (1.02, P(govde=(-0.06 * h * g, 0, -0.03 * h), kanat=w(-24, -34, -30), geri=(48, 12, 0), ayak=dict(L=(-0.05 * h * g, 0, 0.06 * h, 10), R=(-0.12 * h * g, 0, 0.0))), YUMUSAK),
            (1.25, P(), YUMUSAK),
        ]
    return f


def olum(agir=1.0):
    def f(k):
        h, s = k.boy, k.s
        d = YARI
        z = -h + k.m.get("yan_en", 0.24)
        w = lambda *a: tuple(d + np.array(a))  # noqa: E731
        kirik, kg = k.m.get("kirik", ((-34, -72, -86), (14, 0, 0)))  # sarkan kanat; devrildiği yanda kalır
        ters = (-1) ** (s < 0)

        def P(sag=None, kir=None, gs=(0, 0, 0), gk=kg, **a):
            """sag: sağlam kanat, kir: kırık kanat"""
            L, R, gL, gR = (sag, kir, gs, gk) if ters > 0 else (kir, sag, gk, gs)
            return k.P(kanat=L, kanatR=R, kanatb=L and tuple(0.8 * q - 8 for q in L), kanatbR=R and tuple(0.8 * q - 8 for q in R), geri=gL, geriR=gR, **a)
        ort = ort2 = tuple(k.m.get("kapali", (-58, -76, -88)))
        og = og2 = k.m.get("ort_geri", (14, 4, 0))
        ob = k.m.get("kapali_burk", (30, 30))
        if k.m.get("kapan_yat"):  # yerde de bekleyişteki kapalı duruş
            du, r = k.durus, "R" if ters < 0 else ""
            q = "" if r else "R"
            al = lambda a, c: du.get(a + c, du[a])  # noqa: E731
            ort, og, ort2, og2, ob = al("kanat", r), al("geri", r), al("kanat", q), al("geri", q), du["burk"]
        ay = dict(L=(-0.12 * h, 0.03, 0), R=(-0.02 * h, 0, 0))

        def yan(a, zz, bb, by=-12, kf=0, **e):
            u = (0.04 * h, -0.3 * s * h, 0.14 * h, 45, 0, 1)
            al = (-0.08 * h, 0.05 * s * h, 0.1 * h, 45, 0, 1)
            return P(sag=ort, kir=ort2, gs=og, gk=og2, govde=(0, -s * 0.1 * h, zz), egim=(-4, a * s, 5 * s), gogus=(-6, 0, 3 * s), boyun=(by, 0, -bb * s), kafa=(kf, 0, -0.35 * bb * s), kuyruk=(-4, 0, -12 * s),
                     burk=ob, ayak=dict(L=u, R=al) if s > 0 else dict(R=u, L=al), **e)
        b = k.m.get("yan_boyun", 40)
        l = [
            (0, k.P(), YUMUSAK),
            (0.1, P(w(16, 20, 22), w(20, 6, -10), govde=(-0.08 * h, 0, -0.03), egim=(8, 0, 6 * s), gogus=(8, 3 * s, 5 * s), boyun=(16, 0, 0), kafa=(-14, 0, 0)), CIK),
            # kanadı kırılıp sarkar
            (0.42, P(w(4, 6, 6), kirik, govde=(-0.12 * h, -0.03 * s, -0.14 * h), egim=(-4, 9 * s, 6 * s), gogus=(-4, 6 * s, 0), boyun=(-16, 0, -14 * s), kafa=(-6, 0, -14 * s), kuyruk=(6, 0, 0), ayak=ay), DAL),
            (0.62, P(w(-2, 0, 0), kirik, govde=(-0.12 * h, -0.03 * s, -0.16 * h), egim=(-5, 9 * s, 6 * s), gogus=(-4, 6 * s, 0), boyun=(-18, 0, -18 * s), kafa=(-6, 0, -18 * s), kuyruk=(6, 0, 0), ayak=ay), YUMUSAK),
            # öbür kanadıyla kalkmayı dener
            (0.84, P(YUKARI, (-28, -66, -82), govde=(-0.12 * h, -0.02 * s, -0.24 * h), egim=(-4, 5 * s, 4 * s), boyun=(4, 0, 0), kafa=(4, 0, 0), kuyruk=(6, 0, 0), ayak=ay), YUMUSAK),
            (1.0, P(ASAGI, (-20, -60, -78), govde=(-0.08 * h, -0.05 * s, 0.03 * h), egim=(8, 13 * s, 4 * s), boyun=(10, 0, 0), kafa=(4, 0, 0), kuyruk=(-8, 0, 0), ayak=dict(L=(-0.12 * h, 0.03, 0.03 * h, 14), R=(-0.02 * h, 0, 0.02 * h, 12))), DAL),
            (1.18, P((52, 44, 34), (-30, -70, -84), govde=(-0.1 * h, -0.02 * s, -0.2 * h), egim=(-2, 9 * s, 4 * s), boyun=(2, 0, 0), kafa=(4, 0, 0), kuyruk=(6, 0, 0), ayak=ay), YUMUSAK),
            (1.36, P((-14, -22, -32), (-26, -66, -82), govde=(-0.09 * h, -0.05 * s, -0.1 * h), egim=(3, 13 * s, 4 * s), boyun=(4, 0, 0), kafa=(4, 0, 0), kuyruk=(-2, 0, 0), ayak=ay), DAL),
            (1.62, P((-10, -30, -46), kirik, govde=(-0.08 * h, -0.02 * s, -0.4 * h), egim=(-4, 8 * s, 3 * s), gogus=(-4, 0, 0), boyun=(-16, 0, 0), kafa=(-8, 0, 0), kuyruk=(4, 0, 0), ayak=ay), YUMUSAK),
            # son kez göğe bakar
            (2.05, P((-14, -36, -52), kirik, govde=(-0.1 * h, -0.02 * s, -0.42 * h), egim=(6, 6 * s, 2 * s), gogus=(8, 0, 0), boyun=(20, 0, 0), kafa=(32, 0, 0), kuyruk=(6, 0, 0), ayak=ay), YUMUSAK),
            (2.5, P((-16, -40, -56), kirik, govde=(-0.1 * h, -0.02 * s, -0.44 * h), egim=(6, 7 * s, 2 * s), gogus=(8, 0, 0), boyun=(22, 0, 0), kafa=(36, 0, 0), kuyruk=(6, 0, 0), ayak=ay), YUMUSAK),
            (2.98, yan(76, z, 0.1 * b, 4, 10), DAL),
            (3.1, yan(71, z + 0.03, 0.4 * b), CIK),
            (3.3, yan(82, z, b), DAL),
            (3.9, yan(82, z, b * 1.05, -18, -6), YUMUSAK),
            (4.3, None, YUMUSAK),
        ]
        return [(round(t * agir, 3), p, e) for t, p, e in l], round(4.3 * agir, 2), round(2.95 * agir, 2)
    return f


EK = {
    1: dict(bekleme=dict(sure=6.0, hareket=bekleme), darbe=darbe(1.15), darbe_sure=1.25, gerilme=0.9, gizli=0.02, olum=olum(0.95), yol=dict(yaklas=0.5), siper_geri=(-74, -62, -50), kapan_yat=True, kirik=((-40, -84, -56), (62, 36, -10)), durus=dict(kanat=(-46, -100, -68), geri=(56, -20, 22), kanatR=(-40, -100, -76), geriR=(88, 49, -25), burk=(-5, 25))),
    2: dict(bekleme=dict(sure=6.8, hareket=bekleme), darbe=darbe(), darbe_sure=1.25, gerilme=0.9, gizli=0.02, olum=olum(), yol=dict(yaklas=0.5), durus=dict(kanat=(-32, -60, -68), geri=(76, 8, 4), burk=18)),
    3: dict(bekleme=dict(sure=7.6, hareket=bekleme, agir=0.6), darbe=darbe(0.7), darbe_sure=1.25, gerilme=0.9, gizli=0.02, olum=olum(1.1), yol=dict(yaklas=0.5), kapan_yat=True, durus=dict(kanat=(-20, -37, -43), kanatb=(-42, -57, -59), geri=(72, 5, 8), burk=10)),
}
SALDIRI = {1: dalis(1.25, 0.14, 0.85, sende=1.0), 2: dalis(1.75, 0.4), 3: dalis(2.2, 0.5, 1.12, agir=0.14)}
