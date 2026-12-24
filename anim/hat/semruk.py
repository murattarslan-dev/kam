"""Semruk'un hareketleri. Tarif (Murat onayı, 23 Ara 2026): Kaf Dağı'ndan inen ateş kuşu; mağrur, ölümden korkmaz.

Beklerken kanatları gövdesine kapalıdır, başları ayrı ayrı çevreyi keser, arada tüylerini silkeler. Saldırıda sıçrayıp
havada asılı kalır, iki başı art arda alev püskürtür, sertçe iner. Darbede geri sekip kanadını siper eder, tüyleri kor
gibi parlar. Düşerken kanatlarını kapatıp yanına devrilir, başları yere değer; koru söner, göğsünde tek kıvılcım kalır.
Kül Semruk uçmayı yeni öğrenir: ilk nefesi yalnız dumandır, şaşırır, ikincisinde alev gelir.
Ulu Semruk iki çift kanadını birden açar, göğsündeki çatlaklar parlar; iki başının alevi önünde tek büyük ateşte birleşir.
"""
import math

import numpy as np

from cekirdek import CIK, DAL, YUMUSAK
from merkut import darbe

YUKARI, ASAGI = (58, 50, 42), (-24, -32, -42)


def gec(u, a, b):
    return YUMUSAK(min(max((u - a) / (b - a), 0), 1))


def bekleme(k, t, sure):
    m = k.m["bekleme"]
    u, f = t / sure, 2 * math.pi * t / sure
    n = math.sin(2 * f)
    h = 0.14 / sure  # kuş başı: hızlı döner, sonra kilitlenir
    bak = lambda a, b, d: d * (gec(u, a, a + h) - gec(u, b, b + h))  # noqa: E731
    kabar = gec(u, 0.6, 0.67) - gec(u, 0.74, 0.82)
    silk = kabar * math.sin(2 * math.pi * 7 * t)
    fark = {}
    for i, ad in enumerate(k.boyunlar):
        s = -1 if i else 1  # başlar ayrı ayrı bakınır; biri çevreyi süzerken öbürü rakibi gözler
        c = bak(0.08 + 0.2 * i, 0.2 + 0.2 * i, 26 * s) + bak(0.3 + 0.16 * i, 0.42 + 0.14 * i, -22 * s) + bak(0.86, 0.94, 14 * s)
        y = bak(0.14 + 0.2 * i, 0.28 + 0.2 * i, 14 * s)
        fark[ad] = ((4 * math.sin(f + 2 * i) - 4 * kabar, 3 * silk, 0.3 * c), (3 * math.sin(f + 1 + 2 * i), y + 9 * silk, 0.8 * c))
    w = {c: tuple(k.dinlen(c) + np.array((2, 3, 4)) * n + kabar * np.array((12, 16, 20)) + silk * np.array((3, 6, 8)))
         for c in (*k.ciftler, *(c + "R" for c in k.ciftler if c + "R" in k.durus))}
    a = m.get("agir", 1.0)
    p = k.P(govde=(0.01 * math.sin(f), 0.022 * a * math.sin(f), -0.015 + 0.01 * n), egim=(1.5 * n + 2 * kabar, 1.6 * a * math.sin(f), 0),
            gogus=(2 * n + 3 * kabar, 2.5 * silk, 0), boyun=(2 * n, 0, 0), kuyruk=(3 * n + 6 * kabar, 0, 8 * math.sin(f - 0.8) + 10 * silk),
            geri=k.geri, geriR=k.geriR, burk=k.burk, baslar=fark, **w)
    k.dalga(p, t, sure)
    return p


def puskur(k):
    """İki başlı: çöker, sıçrar, havada kanat çırparken başlar art arda alev püskürtür, sertçe iner."""
    h, ad = k.boy, list(k.boyunlar)
    P = k.P
    a = lambda x, z, e: (x * h, 0, z * h, e, 0, 1)  # noqa: E731
    sark = dict(L=a(-0.06, 0.62, 38), R=a(-0.14, 0.56, 44))
    cek, ver, bekle = ((24, 0, 0), (12, 0, 0)), ((-22, 0, 0), (12, 0, 0)), ((6, 0, 0), (0, 0, 0))
    bas = lambda x, y: {ad[0]: x, ad[1]: y}  # noqa: E731
    v = [
        (0, P(), YUMUSAK),
        (0.32, P(govde=(-0.09 * h, 0, -0.26 * h), egim=(-8, 0, 0), gogus=(-5, 0, 0), boyun=(-8, 0, 0), kafa=(10, 0, 0), kuyruk=(10, 0, 0), kanat=(44, 40, 36)), YUMUSAK),
        (0.46, P(govde=(-0.1 * h, 0, -0.32 * h), egim=(-10, 0, 0), gogus=(-5, 0, 0), boyun=(-10, 0, 0), kafa=(12, 0, 0), kuyruk=(12, 0, 0), kanat=YUKARI), YUMUSAK),
        (0.64, P(govde=(0, 0, 0.56 * h), egim=(6, 0, 0), gogus=(3, 0, 0), kuyruk=(-8, 0, 0), kanat=ASAGI, ayak=dict(L=a(-0.04, 0.3, 36), R=a(-0.1, 0.24, 42))), DAL),
        # nefes çeker
        (0.86, P(govde=(-0.04 * h, 0, 0.78 * h), egim=(12, 0, 0), gogus=(8, 0, 0), kuyruk=(-16, 0, 0), kanat=YUKARI, ayak=sark, baslar=bas(cek, ((14, 0, 0), (6, 0, 0)))), CIK),
        (1.0, P(govde=(0.08 * h, 0, 0.84 * h), egim=(-4, 0, 0), gogus=(-6, 0, 0), kuyruk=(2, 0, 0), kanat=ASAGI, ayak=sark, baslar=bas(ver, cek)), DAL),
        (1.22, P(govde=(0.05 * h, 0, 0.76 * h), egim=(0, 0, 0), gogus=(-4, 0, 0), kuyruk=(-4, 0, 0), kanat=YUKARI, ayak=sark, baslar=bas(((-26, 0, 0), (14, 0, 0)), cek)), YUMUSAK),
        (1.42, P(govde=(0.08 * h, 0, 0.86 * h), egim=(-4, 0, 0), gogus=(-6, 0, 0), kuyruk=(2, 0, 0), kanat=ASAGI, ayak=sark, baslar=bas(bekle, ver)), DAL),
        (1.64, P(govde=(0.05 * h, 0, 0.74 * h), egim=(0, 0, 0), gogus=(-4, 0, 0), kuyruk=(-4, 0, 0), kanat=YUKARI, ayak=sark, baslar=bas(bekle, ((-26, 0, 0), (14, 0, 0)))), YUMUSAK),
        (1.84, P(govde=(0, 0, 0.72 * h), egim=(8, 0, 0), kuyruk=(-10, 0, 0), kanat=(-14, -22, -32), ayak=dict(L=a(0.02, 0.5, 20), R=a(-0.06, 0.46, 24)), baslar=bas(bekle, bekle)), DAL),
        (2.1, P(govde=(0, 0, 0.1 * h), egim=(10, 0, 0), kuyruk=(-14, 0, 0), kanat=(54, 46, 38), ayak=dict(L=(0.04, 0, 0.1 * h, -8), R=(-0.02, 0, 0.07 * h, 0))), DAL),
        (2.22, P(govde=(0.02 * h, 0, -0.3 * h), egim=(-10, 0, 0), gogus=(-4, 0, 0), boyun=(-10, 0, 0), kafa=(10, 0, 0), kuyruk=(12, 0, 0), kanat=(36, 22, 8)), CIK),
        (2.5, P(govde=(0, 0, -0.06 * h), egim=(3, 0, 0), kanat=(10, -14, -30), geri=(34, 8, 4)), YUMUSAK),
        (2.9, P(), YUMUSAK),
    ]
    return v, 2.9, 1.28, []


def acemi(k):
    """Yavru: acele çırpınıp az havalanır, yalnız duman çıkarır, düşer gibi konar, şaşırır; ikincisinde yere basıp alevi bulur."""
    h, P = k.boy, k.P
    a = lambda x, z, e: (x * h, 0, z * h, e, 0, 1)  # noqa: E731
    ay = lambda z: dict(L=a(0.02, z, 24), R=a(-0.1, z + 0.05, 34))  # noqa: E731
    genis = dict(L=(0.08 * h, 0.03, 0), R=(-0.1 * h, 0, 0))
    v = [
        (0, P(), YUMUSAK),
        (0.28, P(govde=(-0.05 * h, 0, -0.24 * h), egim=(-6, 0, 0), boyun=(-6, 0, 0), kafa=(8, 0, 0), kanat=YUKARI), YUMUSAK),
        (0.4, P(govde=(0, 0, 0.12 * h), egim=(6, 5, 0), boyun=(8, 0, 0), kuyruk=(-8, 0, 0), kanat=ASAGI, ayak=ay(0.06)), DAL),
        (0.52, P(govde=(0, 0.02, 0.2 * h), egim=(8, -6, 0), boyun=(14, 0, 0), kafa=(8, 0, 0), kuyruk=(-10, 0, 6), kanat=YUKARI, kanatR=(40, 36, 30), ayak=ay(0.12)), YUMUSAK),
        (0.64, P(govde=(0, -0.02, 0.3 * h), egim=(9, 6, 0), gogus=(6, 0, 0), boyun=(20, 0, 0), kafa=(12, 0, 0), kuyruk=(-10, 0, -6), kanat=ASAGI, ayak=ay(0.2)), DAL),
        (0.76, P(govde=(0.02 * h, 0, 0.3 * h), egim=(4, -4, 0), boyun=(6, 0, 0), kafa=(8, 0, 0), kuyruk=(-6, 0, 0), kanat=YUKARI, ayak=ay(0.2)), YUMUSAK),
        # ilk nefes: yalnız duman
        (0.88, P(govde=(0.1 * h, 0, 0.26 * h), egim=(-6, 4, 0), gogus=(-8, 0, 0), boyun=(-26, 0, 0), kafa=(18, 0, 0), kuyruk=(6, 0, 0), kanat=ASAGI, ayak=ay(0.12)), DAL),
        (1.02, P(govde=(0.08 * h, 0, 0.1 * h), egim=(-4, -4, 0), gogus=(-6, 0, 0), boyun=(-24, 0, 0), kafa=(16, 0, 0), kanat=(52, 44, 36), ayak=ay(0.02)), YUMUSAK),
        (1.16, P(govde=(0.06 * h, 0.02, -0.28 * h), egim=(-10, 8, 0), boyun=(4, 0, 0), kafa=(4, 0, 0), kuyruk=(12, 0, 8), kanat=(30, 18, 6), kanatR=(48, 40, 30), ayak=genis), CIK),
        # kalakalır, başını yana yatırıp dumanına bakar
        (1.42, P(govde=(-0.02 * h, 0, -0.04 * h), egim=(4, 0, 0), boyun=(12, 0, 6), kafa=(-6, 24, 0), kanat=(6, -20, -34), geri=(30, 6, 0), ayak=genis), YUMUSAK),
        (1.7, P(govde=(-0.02 * h, 0, -0.04 * h), egim=(4, 0, 0), boyun=(12, 0, 6), kafa=(-8, 28, 0), kanat=(4, -22, -36), geri=(32, 6, 0), ayak=genis), YUMUSAK),
        (1.82, P(govde=(-0.02 * h, 0, -0.04 * h), egim=(4, 0, 0), boyun=(12, 0, -6), kafa=(-8, -24, 0), kanat=(6, -20, -34), geri=(30, 6, 0), ayak=genis), YUMUSAK),
        (2.02, P(govde=(-0.02 * h, 0, -0.05 * h), egim=(4, 0, 0), boyun=(12, 0, -6), kafa=(-8, -26, 0), kanat=(6, -20, -34), geri=(30, 6, 0), ayak=genis), YUMUSAK),
        # yere basıp bütün gücüyle içine çeker
        (2.36, P(govde=(-0.14 * h, 0, -0.08 * h), egim=(12, 0, 0), gogus=(12, 0, 0), boyun=(28, 0, 0), kafa=(12, 0, 0), kuyruk=(-8, 0, 0), kanat=(46, 30, 14), geri=(10, 0, 0), ayak=genis), YUMUSAK),
        (2.48, P(govde=(0.12 * h, 0, -0.18 * h), egim=(-12, 0, 0), gogus=(-8, 0, 0), boyun=(-26, 0, 0), kafa=(26, 0, 0), kuyruk=(12, 0, 0), kanat=(38, 34, 30), geri=(24, 10, 6), ayak=genis), DAL),
        (2.94, P(govde=(0.09 * h, 0, -0.16 * h), egim=(-11, 0, 0), gogus=(-7, 0, 0), boyun=(-24, 0, 0), kafa=(25, 0, 0), kuyruk=(10, 0, 0), kanat=(44, 40, 34), geri=(24, 10, 6), ayak=genis), YUMUSAK),
        # keyfi yerinde, kanatlarını çırpar
        (3.2, P(govde=(0, 0, 0), egim=(8, 0, 0), gogus=(6, 0, 0), boyun=(14, 0, 0), kafa=(6, 0, 0), kanat=(50, 44, 38), ayak=genis), YUMUSAK),
        (3.32, P(govde=(0, 0, 0.03 * h), egim=(8, 0, 0), gogus=(6, 0, 0), boyun=(16, 0, 0), kafa=(8, 0, 0), kanat=(-10, -20, -32), ayak=genis), DAL),
        (3.46, P(govde=(0, 0, -0.02 * h), egim=(8, 0, 0), gogus=(6, 0, 0), boyun=(14, 0, 0), kafa=(8, 0, 0), kanat=(44, 38, 30), ayak=genis), YUMUSAK),
        (3.9, P(), YUMUSAK),
    ]
    return v, 3.9, 2.74, []


def birles(k):
    """İki başlı, dört kanatlı: yere basarak iki çift kanadını ağır ağır açar, göğsü kor gibi dolar; yükselir, iki baş birlikte püskürtür."""
    h, ad = k.boy, list(k.boyunlar)
    P = k.P
    a = lambda x, z, e: (x * h, 0, z * h, e, 0, 1)  # noqa: E731
    sark = dict(L=a(-0.06, 0.5, 38), R=a(-0.14, 0.44, 44))
    iki = lambda x, y=0: {ad[0]: ((x, 0, 0), (-0.5 * x, 0, -y)), ad[1]: ((x, 0, 0), (-0.5 * x, 0, y))}  # noqa: E731  y: başların birbirine dönüşü
    ust, alt = (62, 56, 50), (26, 14, 2)
    v = [
        (0, P(), YUMUSAK),
        (0.4, P(govde=(-0.06 * h, 0, -0.22 * h), egim=(-10, 0, 0), gogus=(-6, 0, 0), boyun=(-10, 0, 0), kafa=(8, 0, 0), kuyruk=(10, 0, 0)), YUMUSAK),
        # iki çift kanat birden açılır
        (0.95, P(govde=(-0.04 * h, 0, 0.02 * h), egim=(8, 0, 0), gogus=(8, 0, 0), kuyruk=(-8, 0, 0), kanat=ust, kanatb=alt, baslar=iki(14)), YUMUSAK),
        (1.4, P(govde=(-0.06 * h, 0, 0.04 * h), egim=(11, 0, 0), gogus=(12, 0, 0), kuyruk=(-12, 0, 0), kanat=(68, 62, 56), kanatb=(32, 20, 8), baslar=iki(20)), YUMUSAK),
        (1.58, P(govde=(-0.04 * h, 0, -0.24 * h), egim=(-4, 0, 0), kuyruk=(6, 0, 0), kanat=(64, 58, 52), kanatb=(36, 28, 20), baslar=iki(16)), YUMUSAK),
        (1.74, P(govde=(0, 0, 0.4 * h), egim=(6, 0, 0), kuyruk=(-8, 0, 0), kanat=(2, -8, -20), kanatb=(-26, -34, -44), ayak=dict(L=a(-0.04, 0.22, 36), R=a(-0.1, 0.16, 42)), baslar=iki(18)), DAL),
        # nefes çeker, ardından iki alev birden
        (2.0, P(govde=(-0.06 * h, 0, 0.62 * h), egim=(13, 0, 0), gogus=(12, 0, 0), kuyruk=(-16, 0, 0), kanat=ust, kanatb=alt, ayak=sark, baslar=iki(28)), CIK),
        (2.16, P(govde=(0.1 * h, 0, 0.64 * h), egim=(-5, 0, 0), gogus=(-8, 0, 0), kuyruk=(4, 0, 0), kanat=(16, 4, -8), kanatb=(-24, -34, -44), ayak=sark, baslar=iki(-22, 7)), DAL),
        (2.44, P(govde=(0.05 * h, 0, 0.58 * h), egim=(-2, 0, 0), gogus=(-6, 0, 0), kuyruk=(0, 0, 0), kanat=ust, kanatb=alt, ayak=sark, baslar=iki(-24, 7)), YUMUSAK),
        (2.68, P(govde=(0.07 * h, 0, 0.66 * h), egim=(-4, 0, 0), gogus=(-7, 0, 0), kuyruk=(3, 0, 0), kanat=(12, 0, -12), kanatb=(-26, -36, -46), ayak=sark, baslar=iki(-24, 7)), DAL),
        (2.96, P(govde=(0.04 * h, 0, 0.56 * h), egim=(-1, 0, 0), gogus=(-4, 0, 0), kuyruk=(-2, 0, 0), kanat=ust, kanatb=alt, ayak=sark, baslar=iki(-18, 4)), YUMUSAK),
        (3.24, P(govde=(0, 0, 0.42 * h), egim=(8, 0, 0), kuyruk=(-10, 0, 0), kanat=(4, -8, -20), kanatb=(-22, -32, -42), ayak=dict(L=a(0.02, 0.26, 20), R=a(-0.06, 0.22, 24))), DAL),
        (3.46, P(govde=(0, 0, 0.08 * h), egim=(9, 0, 0), kuyruk=(-12, 0, 0), kanat=ust, kanatb=alt, ayak=dict(L=(0.04, 0, 0.08 * h, -8), R=(-0.02, 0, 0.05 * h, 0))), DAL),
        (3.6, P(govde=(0.02 * h, 0, -0.26 * h), egim=(-9, 0, 0), gogus=(-4, 0, 0), boyun=(-8, 0, 0), kafa=(8, 0, 0), kuyruk=(12, 0, 0), kanat=(46, 34, 22), kanatb=(18, 4, -10)), CIK),
        (4.3, P(), YUMUSAK),
    ]
    return v, 4.3, 2.56, []


def _kor(son):
    """son: düşüşte devrildiği an. Darbede tüyleri kor gibi parlar, düşünce söner."""
    return dict(darbe=[[0, 1], [0.1, 1.7], [0.45, 1.5], [1.0, 1.05], [1.25, 1]], olum=[[0, 1], [son, 0.9], [son + 0.9, 0]])


EK = {
    1: dict(bekleme=dict(sure=6.0, hareket=bekleme, agir=1.4), darbe=darbe(1.15), darbe_sure=1.25, gerilme=0.9, gizli=0.02, kor=_kor(1.62), kivilcim=[2.1, 2.6],
            alev=[dict(kafa="kafa", at=0.88, sure=0.24, duman=1), dict(kafa="kafa", at=2.48, sure=0.46)],
            durus=dict(kanat=(-10, -35, -41), geri=(54, 10, 22), burk=35, L=(-0.24, -0.04, -0.27, 20), govde=(0, 0, -0.04))),
    2: dict(bekleme=dict(sure=7.0, hareket=bekleme), darbe=darbe(), darbe_sure=1.25, gerilme=0.9, gizli=0.02, kor=_kor(1.62), kivilcim=[2.1, 2.6],
            alev=[dict(kafa="kafaL", at=1.0, sure=0.3), dict(kafa="kafaR", at=1.42, sure=0.3)],
            durus=dict(kanat=(-27, -82, -67), geri=(66, 0, 2), burk=34)),
    3: dict(bekleme=dict(sure=7.6, hareket=bekleme, agir=0.7), darbe=darbe(0.75), darbe_sure=1.25, gerilme=0.9, gizli=0.02, kivilcim=[2.1, 2.6],
            kor={**_kor(1.62), "saldiri": [[0, 1], [0.45, 1.05], [1.4, 2.3], [2.1, 2.5], [2.9, 1.9], [3.8, 1]]},
            alev=[dict(kafa="kafaL", at=2.14, sure=0.8, bulus=0.34), dict(kafa="kafaR", at=2.14, sure=0.8, bulus=0.34)],
            durus=dict(kanat=(-33, -62, -64), kanatb=(-50, -65, -65), geri=(76, 12, 7), burk=-3, gerib=(70, 10, 10), burkb=10)),
}
SALDIRI = {1: acemi, 2: puskur, 3: birles}
