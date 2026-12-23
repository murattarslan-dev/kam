"""Bozkurt'un hareketleri. Tarif (Murat onayı, 23 Ara 2026): sakin, korkusuz sürü önderi.

Koşturmaz; başını indirip rakibin üstüne yürür, boğazına bir kez atılır, tek sert silkeleyişle bırakır ve yüzünü
dönmeden geri çekilir. Pençe vurmaz. Darbede yana itilir ama dört ayağının üstünde kalır. Ölürken ön dizleri
çözülür, son kez ulur, göğsünün üstüne çöküp başını ön ayaklarının arasına bırakır.
Börü sabırsızdır, kapıp kaçar. Kök Börü ağırdır, tek sıçrayışta rakibin üstüne çıkıp dişiyle yere mıhlar.
"""
import math

from cekirdek import CIK, DAL, YUMUSAK

PUSU = dict(govde=(-0.03, 0, -0.1), egim=(-3, 0, 0), gogus=(-5, 0, 0), boyun=(-26, 0, 0), kafa=(14, 0, 0), kuyruk=(8, 0, 0))


def bekleme(sakin=1.0):
    """Baş yukarıda, göz rakipte. Bir kez havayı koklar, bir kez omzunun üstünden sürüsüne bakar."""
    def f(k, p, t, faz):
        u = t / k.m["bekleme"]["sure"]
        g = lambda a, s: YUMUSAK(min(max((u - a) / s, 0), 1))  # noqa: E731
        kokla = g(0.12, 0.07) - g(0.3, 0.08)
        bak = g(0.5, 0.09) - g(0.76, 0.1)
        solu = kokla * math.sin(2 * math.pi * 9 * u)
        for a in k.boyunlar[""]:
            p[a] = p[a] + [9 * kokla + 4 * bak, 0, 24 * bak * k.m.get("suru", 1)]
        p["kafa"] = p["kafa"] + [12 * kokla + 3 * solu - 4 * bak, -5 * bak * k.m.get("suru", 1), 34 * bak * k.m.get("suru", 1)]
        p["gogus"] = p["gogus"] + [2 * kokla, 0, 7 * bak * k.m.get("suru", 1)]
    return f


def yuruyus(k, p):
    """Rakibe yaklaşırken başı omuz hizasına iner."""
    for a in k.boyunlar[""]:
        p[a] = p[a] + [-9, 0, 0]
    p["kafa"] = p["kafa"] + [9, 0, 0]
    p["govde"] = p["govde"] + [0, 0, -0.06 * k.boy]


def geri(k, t, sure):
    """Yüzü rakipte, adım adım geri çekilir."""
    p = k.kosu(-t, sure)
    for a in k.boyunlar[""]:
        p[a] = p[a] + [-3, 0, 0]
    return p


def bogaz(k):
    """Bozkurt: donup kalır, boğaza atılır, bir kez sertçe silkeler."""
    P, h = k.P, k.boy
    i = 0.62 * h
    kap = dict(o=(i * 0.95, 0.03 * h, 0), a=(0.3 * h, 0, 0))
    pusu = P(**PUSU)
    return [
        (0, pusu, YUMUSAK),
        (0.34, P(govde=(-0.17 * h, 0, -0.22 * h), egim=(-3, 0, 0), gogus=(-6, 0, 0), boyun=(-30, 0, 0), kafa=(20, 0, 0), kuyruk=(16, 0, 0)), YUMUSAK),
        (0.56, P(govde=(-0.2 * h, 0, -0.25 * h), egim=(-3, 0, 0), gogus=(-7, 0, 0), boyun=(-32, 0, 0), kafa=(22, 0, 0), kuyruk=(18, 0, 0)), YUMUSAK),
        (0.68, P(govde=(0.3 * h, 0, 0.05 * h), egim=(12, 0, 0), gogus=(8, 0, 0), boyun=(-16, 12, 0), kafa=(14, 24, 0), cene=36, kuyruk=(-12, 0, 0),
                 ayak=dict(oL=(0.55 * h, 0, 0.26 * h, 30, -10), oR=(0.66 * h, 0, 0.32 * h, 38, -10), a=(0, 0, 0, 34))), DAL),
        (0.78, P(govde=(i, 0, -0.06 * h), egim=(3, 0, 0), gogus=(2, 0, 0), boyun=(-14, 16, 0), kafa=(12, 46, 0), cene=0, kuyruk=(-20, 0, 0),
                 ayak=dict(o=(i * 0.95, 0.03 * h, 0), a=(0.12 * h, 0, 0.02 * h, 38))), DAL),
        (0.92, P(govde=(i * 0.98, 0.02, -0.14 * h), egim=(-3, 4, 4), gogus=(-3, 0, 9), boyun=(-8, 8, 28), kafa=(-6, 40, 16), kuyruk=(-6, 0, -24), ayak=kap), YUMUSAK),
        (1.06, P(govde=(i * 0.94, -0.04, -0.2 * h), egim=(-6, -6, -6), gogus=(-5, 0, -12), boyun=(-14, -10, -40), kafa=(-10, -34, -24), kuyruk=(0, 0, 30), ayak=kap), DAL),
        (1.24, P(govde=(i * 0.88, 0, -0.15 * h), egim=(-2, 0, 0), boyun=(-14, 0, -8), kafa=(6, 0, -4), cene=10, ayak=kap), CIK),
        # geri geri iki adım, göz rakipte
        (1.46, P(govde=(i * 0.7, 0, -0.12 * h), egim=(-2, 2, 0), boyun=(-22, 0, 0), kafa=(14, 0, 0), cene=6,
                 ayak=dict(oL=(i * 0.7, 0, 0.12 * h, 25), oR=(i * 0.95, 0, 0), aL=(0.3 * h, 0, 0), aR=(0.14 * h, 0, 0.09 * h, 15))), YUMUSAK),
        (1.66, P(govde=(i * 0.5, 0, -0.1 * h), egim=(-2, -2, 0), boyun=(-20, 0, 0), kafa=(13, 0, 0),
                 ayak=dict(oL=(i * 0.4, 0, 0), oR=(i * 0.75, 0, 0.1 * h, 25), aL=(0.17 * h, 0, 0.09 * h, 15), aR=(0, 0, 0))), YUMUSAK),
        (1.9, P(govde=(i * 0.18, 0, -0.06 * h), boyun=(-12, 0, 0), kafa=(8, 0, 0),
                ayak=dict(oL=(i * 0.1, 0, 0.05 * h, 15), oR=(i * 0.12, 0, 0), aL=(0, 0, 0), aR=(0, 0, 0))), YUMUSAK),
        (2.2, P(), YUMUSAK),
    ], 2.2, 0.78, []


def kapkac(k):
    """Börü: sabırsız, zıplayarak kapar, çekip koparır, hemen kaçar."""
    P, h = k.P, k.boy
    i = 0.6 * h
    kap = dict(o=(i * 0.9, 0, 0), a=(0.25 * h, 0, 0))
    return [
        (0, P(boyun=(-8, 0, 0)), YUMUSAK),
        (0.12, P(govde=(-0.12 * h, 0, -0.18 * h), egim=(-5, 0, 0), gogus=(-6, 0, 0), boyun=(-14, 0, 0), kafa=(12, 0, 0), cene=10, kuyruk=(18, 0, 0)), CIK),
        (0.25, P(govde=(0.3 * h, 0, 0.16 * h), egim=(9, 0, 0), gogus=(8, 0, 0), boyun=(14, 0, 0), kafa=(8, 8, 0), cene=42, kuyruk=(-14, 0, 0),
                 ayak=dict(oL=(0.5 * h, 0, 0.36 * h, 30, -10), oR=(0.6 * h, 0, 0.42 * h, 40, -10), a=(0.05 * h, 0, 0.1 * h, 34))), DAL),
        (0.34, P(govde=(i, 0, -0.08 * h), egim=(-6, 0, 0), gogus=(-5, 0, 0), boyun=(-4, 0, 0), kafa=(-8, 18, 0), cene=0, kuyruk=(-18, 0, 0), ayak=kap), DAL),
        (0.46, P(govde=(i * 0.62, 0, -0.2 * h), egim=(5, 0, 5), gogus=(4, 0, 8), boyun=(14, 0, 16), kafa=(2, 24, 14), cene=0, kuyruk=(12, 0, -16), ayak=kap), CIK),
        (0.6, P(govde=(i * 0.4, 0, 0.02 * h), egim=(8, 0, 10), boyun=(12, 0, 14), kafa=(0, 0, 10), cene=8,
                ayak=dict(o=(i * 0.35, 0, 0.18 * h, 35), a=(0.2 * h, 0, 0))), CIK),
        (0.74, P(govde=(0.04 * h, 0, -0.08 * h), boyun=(-6, 0, 0), ayak=dict(o=(0, 0, 0), a=(0.04 * h, 0, 0))), YUMUSAK),
        (0.82, P(), YUMUSAK),
    ], 0.82, 0.34, []


def mihla(k):
    """Kök Börü: ağır ağır çöker, tek sıçrayışta üstüne biner, ağırlığıyla bastırıp dişini geçirir."""
    P, h = k.P, k.boy
    i = 0.95 * h
    ust = dict(oL=(i * 1.02, 0.04 * h, 0.42 * h, 10, -10), oR=(i * 1.08, 0.04 * h, 0.4 * h, 10, -10), a=(0.62 * h, 0, 0))
    return [
        (0, P(**PUSU), YUMUSAK),
        (0.5, P(govde=(-0.2 * h, 0, -0.26 * h), egim=(1, 0, 0), gogus=(-4, 0, 0), boyun=(-26, 0, 0), kafa=(16, 0, 0), kuyruk=(14, 0, 0)), YUMUSAK),
        (0.74, P(govde=(-0.25 * h, 0, -0.32 * h), egim=(2, 0, 0), gogus=(-4, 0, 0), boyun=(-28, 0, 0), kafa=(17, 0, 0), kuyruk=(18, 0, 0)), YUMUSAK),
        (0.87, P(govde=(0.12 * h, 0, 0.22 * h), egim=(26, 0, 0), gogus=(8, 0, 0), boyun=(-6, 0, 0), kafa=(-8, 0, 0), cene=20, kuyruk=(-20, 0, 0),
                 ayak=dict(oL=(0.32 * h, 0, 0.62 * h, 45, -10), oR=(0.42 * h, 0, 0.7 * h, 45, -10), a=(0, 0, 0.0, 40))), CIK),
        (1.02, P(govde=(0.68 * h, 0, 0.56 * h), egim=(8, 0, 0), gogus=(4, 0, 0), boyun=(-10, 0, 0), kafa=(-6, 8, 0), cene=34, kuyruk=(-26, 0, 0),
                 ayak=dict(oL=(0.95 * h, 0, 0.78 * h, 20, -20), oR=(1.03 * h, 0, 0.82 * h, 20, -20), a=(0.18 * h, 0, 0.34 * h, 60))), YUMUSAK),
        (1.18, P(govde=(i, 0, 0.1 * h), egim=(4, 0, 0), gogus=(-4, 0, 0), boyun=(-26, 0, 0), kafa=(-18, 20, 0), cene=0, kuyruk=(10, 0, 0), ayak=ust), DAL),
        (1.3, P(govde=(i * 1.02, 0, -0.02 * h), egim=(0, 0, 0), gogus=(-8, 0, 0), boyun=(-36, 0, 0), kafa=(-22, 26, 0), kuyruk=(16, 0, 0),
                ayak={**ust, "oL": (i * 1.02, 0.04 * h, 0.3 * h, 10, -10), "oR": (i * 1.08, 0.04 * h, 0.28 * h, 10, -10)}), CIK),
        (1.62, P(govde=(i, 0, -0.02 * h), egim=(0, 3, 2), gogus=(-8, 0, 5), boyun=(-34, 0, 14), kafa=(-20, 30, 10), kuyruk=(10, 0, -8),
                 ayak={**ust, "oL": (i * 1.02, 0.04 * h, 0.3 * h, 10, -10), "oR": (i * 1.08, 0.04 * h, 0.28 * h, 10, -10)}), YUMUSAK),
        (1.9, P(govde=(i * 0.78, 0, 0.0), egim=(3, 0, 0), boyun=(-6, 0, 0), kafa=(4, 0, 0), cene=8,
                ayak=dict(oL=(i * 0.8, 0, 0.16 * h, 20), oR=(i * 0.9, 0, 0), a=(0.6 * h, 0, 0))), YUMUSAK),
        (2.16, P(govde=(i * 0.5, 0, -0.08 * h), egim=(0, 2, 0), boyun=(-16, 0, 0), kafa=(10, 0, 0),
                 ayak=dict(oL=(i * 0.55, 0, 0), oR=(i * 0.65, 0, 0.09 * h, 20), aL=(0.36 * h, 0, 0.09 * h, 15), aR=(0.5 * h, 0, 0))), YUMUSAK),
        (2.42, P(govde=(i * 0.2, 0, -0.06 * h), egim=(0, -2, 0), boyun=(-12, 0, 0), kafa=(8, 0, 0),
                 ayak=dict(oL=(i * 0.3, 0, 0.08 * h, 20), oR=(i * 0.12, 0, 0), aL=(0, 0, 0), aR=(0.18 * h, 0, 0.09 * h, 15))), YUMUSAK),
        (2.75, P(), YUMUSAK),
    ], 2.75, 1.18, []


def darbe(guc=1.0):
    def f(k):
        """Yana itilir, ayakları kayar ama düşmez; sırtını kabartıp dişini gösterir, sonra doğrulur."""
        P, h, g = k.P, k.boy, guc
        y = 0.17 * h * g
        kay = {a: (-0.07 * h * g, y, 0) for a in ("oL", "oR", "aL", "aR")}
        diren = {"oL": (-0.02 * h, y * 1.25, 0), "oR": (-0.02 * h, y * 0.55, 0), "aL": (-0.1 * h, y, 0), "aR": (-0.1 * h, y * 0.6, 0)}
        hirla = dict(egim=(-4, 0, -2), gogus=(-7, 0, 0), boyun=(-26, 0, 0), kafa=(20, 0, 0), cene=16, kuyruk=(20, 0, 0))
        return [
            (0, P(), YUMUSAK),
            (0.08, P(govde=(-0.04 * h, 0.6 * y, -0.04 * h), egim=(2, -9 * g, 5), gogus=(3, -5, 10), boyun=(6, -10, 22), kafa=(-6, -14, 14), cene=18, kuyruk=(0, 0, -20)), CIK),
            (0.2, P(govde=(-0.08 * h * g, 1.1 * y, -0.12 * h), egim=(0, -6 * g, 4), gogus=(-2, -4, 6), boyun=(-8, -6, 12), kafa=(4, -8, 6), cene=20, kuyruk=(6, 0, 16),
                    ayak={**kay, "oL": (-0.05 * h, 1.4 * y, 0.05 * h, 15)}), CIK),
            (0.36, P(govde=(-0.09 * h, y, -0.18 * h), ayak=diren, **hirla), YUMUSAK),
            (0.62, P(govde=(-0.07 * h, 0.9 * y, -0.17 * h), ayak=diren, **{**hirla, "cene": 20, "kafa": (23, 3, -3)}), YUMUSAK),
            (0.82, P(govde=(-0.02 * h, 0.4 * y, -0.07 * h), boyun=(-10, 0, 0), kafa=(8, 0, 0), cene=6,
                     ayak={"oL": (0, 0.5 * y, 0.05 * h, 15), "oR": (0, 0.55 * y, 0), "aL": (-0.05 * h, y, 0), "aR": (0, 0.2 * y, 0.05 * h, 15)}), YUMUSAK),
            (1.0, P(), YUMUSAK),
        ]
    return f


def olum(ulu=1.0, agir=1.0):
    def f(k):
        P, h = k.P, k.boy
        c = k.m.get("cokus", 0.68) * h
        on = (0.3 * h, 0, 0, 0, 0)
        diz = dict(o=(-0.16 * h, 0, 0.03 * h, 55, 10), a=(0, 0, 0))
        yat = dict(o=on, a=(0.26 * h, 0.1 * h, 0, 0, 0, 0, 18))
        bas = k.m.get("bas_yat", (-62, 34))
        son = dict(govde=(0.02 * h, 0, -c), egim=(k.m.get("cokus_egim", 5), 0, 0), gogus=(-6, 0, 0), ayak=yat, kuyruk=(-6, 0, 10))
        l = [
            (0, P(), YUMUSAK),
            (0.1, P(govde=(-0.08 * h, 0.03, -0.04 * h), egim=(5, 0, 4), gogus=(5, 0, 6), boyun=(12, 0, 10), kafa=(-14, 0, 6), cene=22), CIK),
            (0.5 * agir, P(govde=(0.02 * h, 0, -0.32 * h), egim=(-17, 2, 0), gogus=(-6, 0, 0), boyun=(-12, 0, 0), kafa=(4, 0, 0), cene=8, kuyruk=(-8, 0, 0), ayak=diz), DAL),
            (0.68 * agir, P(govde=(0.02 * h, 0, -0.3 * h), egim=(-16, 3, 0), gogus=(-5, 0, 0), boyun=(-20, 0, 6), kafa=(0, 0, 4), cene=6, kuyruk=(-10, 0, 0), ayak=diz), YUMUSAK),
            # kalkmaya çalışır
            (1.0 * agir, P(govde=(-0.06 * h, 0, -0.17 * h), egim=(-1, -2, 0), gogus=(3, 0, 0), boyun=(10, 0, 0), kafa=(6, 0, 0), cene=4,
                           ayak=dict(o=(0.05 * h, 0.04 * h, 0), a=(0.04 * h, 0, 0))), YUMUSAK),
            # son uluma
            (1.3 * agir, P(govde=(-0.14 * h, 0, -0.26 * h), egim=(9, 0, 0), gogus=(8, 0, 0), boyun=(34 * ulu, 0, 0), kafa=(34 * ulu, 0, 0), cene=26, kuyruk=(-14, 0, 0),
                           ayak=dict(o=(0.05 * h, 0.04 * h, 0), a=(0.1 * h, 0, 0))), YUMUSAK),
            (1.3 * agir + 0.55 * ulu, P(govde=(-0.14 * h, 0, -0.3 * h), egim=(9, 0, 0), gogus=(9, 0, 0), boyun=(38 * ulu, 0, 0), kafa=(38 * ulu, 0, 0), cene=30, kuyruk=(-14, 0, 0),
                                        ayak=dict(o=(0.05 * h, 0.04 * h, 0), a=(0.1 * h, 0, 0))), YUMUSAK),
        ]
        t = 1.3 * agir + 0.55 * ulu
        return l + [
            (t + 0.42, P(**{**son, "govde": (0.02 * h, 0, -c)}, boyun=(6, 0, 0), kafa=(6, 0, 0), cene=10), DAL),
            (t + 0.54, P(**{**son, "govde": (0.02 * h, 0, -c * 0.95)}, boyun=(-12, 0, 0), kafa=(4, 0, 0), cene=8), CIK),
            (t + 0.92, P(**son, boyun=(bas[0], 0, 0), kafa=(bas[1], 0, 0), cene=4), DAL),
            (t + 1.0, P(**son, boyun=(bas[0] * 0.93, 2, 2), kafa=(bas[1] * 0.95, 0, 0), cene=3), CIK),
            (t + 1.15, P(**son, boyun=(bas[0], 3, 3), kafa=(bas[1], 4, 0), cene=2), DAL),
            (t + 1.6, None, YUMUSAK),
        ], round(t + 1.6, 2), round(t + 0.42, 2)
    return f


def _ortak(**e):
    return dict(yuruyus="yuru", kosu_sure=0.9, kosu_poz=yuruyus, ek={"geri": (geri, 0.9)}, yol=dict(git=0.7, yaklas=0.25, donus="geri", don=0.8), **e)


EK = {
    1: dict(bekleme=dict(sure=4.0, canli=0.35, hareket=bekleme()), darbe=darbe(1.25), olum=olum(0.6, 0.85), taban=0.04, duz_bak=True,
            durus=dict(boyun=(16, 0, 0), kafa=(-4, 0, 0)), cokus_egim=11, yol=dict(git=0.36, yaklas=0.25, donus="kac", don=0.4)),
    2: dict(bekleme=dict(sure=5.0, canli=0.12, hareket=bekleme()), darbe=darbe(1.0), olum=olum(1.0, 1.0), taban=0.04, duz_bak=True, **_ortak()),
    3: dict(bekleme=dict(sure=6.0, canli=0.06, agir=0.7, hareket=bekleme()), darbe=darbe(0.55), olum=olum(1.0, 1.2), taban=0.04, duz_bak=True, **_ortak(adim=0.2)),
}
SALDIRI = {1: kapkac, 2: bogaz, 3: mihla}
