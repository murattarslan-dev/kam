"""Abra'nın hareketleri. Tarif (Murat onayı, 23 Ara 2026): yeraltı denizinin uyanık bekçisi; ağır, sabırlı, yerinden kıpırdamaz.

Derin derin soluk alır; bıyıkları ve kuyruğu suyun içindeymiş gibi salınır, gözünü rakibinden ayırmaz. Yerinden ayrılmadan ön
ayağını ağır ağır kaldırıp yere vurur: rakibin ayağının altında bir girdap açılır, onu sarıp aşağı çeker ve bırakır. Darbede
gerilemez, başını indirip sırtını döner. Düşerken altında karanlık bir su açılır, yarı beline kadar gömülür, başını suyun üstüne
bırakıp gözlerini kapatır. Göl Abrası gençtir: ayağı yerine kuyruğunu vurur. Ulu Abra vururken sırtındaki buzlar parlar,
girdaptan buz dikenleri çıkar.

EK["girdap"]: rakibin altında açılan girdap: kemik (yere vuran), at (açıldığı an), birak (rakibi bıraktığı an), boy (yarıçap), cek (rakip ne kadar
gömülür), buz (dikenler). EK["batak"]: düşerken açılan karanlık su: at, boy. EK["buz"]: sırtındaki buzun parlaklığı.
"""
import math

import numpy as np

from huma import ara
from tulpar import g, kar, ornekle

AYAK = ("oL", "oR", "aL", "aR")


def akinti(k, p, f, guc=1.0):
    """Suyun içindeymiş gibi: kuyruktan ve bıyıklardan geçen ağır dalga."""
    for ad, l in k.zincirler.items():
        a = (7.0 if ad == "kuyruk" else 11.0) * guc
        for i, b in enumerate(l):
            u = f - i * 0.9 + (1.3 if ad.endswith("R") else 0)
            p[b] = p[b] + np.array([0.35 * a * math.sin(u + 1.1), 0, a * math.sin(u) * (0.5 if i == 0 else 1)])


def bekleme(k, p, t, faz):
    """Soluk: alırken yavaşça kabarır, verirken daha da yavaş çöker; baş hep aynı yere bakar."""
    u = (2 * t / k.m["bekleme"]["sure"]) % 1.0
    s = 0.5 - 0.5 * math.cos(math.pi * (u / 0.42 if u < 0.42 else 1 + (u - 0.42) / 0.58))
    p["govde"] = p["govde"] + [0, 0, 0.035 * k.boy * (s - 0.5)]
    p["gogus"] = p["gogus"] + [4.0 * s, 0, 0]
    n = len(k.boyunlar[""])
    for i, b in enumerate(k.boyunlar[""]):
        p[b] = p[b] + np.array([(3.0 * s - 1.5) / n, 0, 0])
    p["kafa"] = p["kafa"] + [-5.5 * s, 0, 0]
    akinti(k, p, faz)


def kos(k, t, sure):
    """Yalnız sahaya girerken yürür: ağır, sürünür gibi."""
    p = k.kosu(t, sure)
    akinti(k, p, 2 * math.pi * t / sure, 0.6)
    return p


def vur(kal, tut, birak, yuk=0.55, eg=9.0):
    """Ayağını kal anına kadar kaldırır, bir an tutar, yere vurur; girdap sürdükçe ayağını bastırıp başını indirir."""
    def f(k):
        P, h = k.P, k.boy
        sure, dus = birak + 1.0, tut + 0.14
        ayak = dict(oR=(0.16 * h, 0, yuk * h, 38, -12))
        kalkik = P(govde=(-0.07 * h, 0.07 * h, 0.04 * h), egim=(eg, 5, 3), gogus=(eg * 0.6, 4, 5), boyun=(10, 0, -5), kafa=(-eg * 1.6 - 8, 0, -3), ayak=ayak)
        gergin = P(govde=(-0.09 * h, 0.08 * h, 0.06 * h), egim=(eg * 1.2, 6, 4), gogus=(eg * 0.7, 4, 6), boyun=(13, 0, -6), kafa=(-eg * 1.9 - 10, 0, -4),
                   ayak=dict(oR=(0.17 * h, 0, (yuk + 0.08) * h, 42, -14)))
        bas = dict(oR=(0.13 * h, -0.02, 0, 0, 0))
        vurdu = P(govde=(0.07 * h, -0.04 * h, -0.17 * h), egim=(-6, -4, -4), gogus=(-7, -3, -6), boyun=(-18, 0, 6), kafa=(18, 0, 4), cene=8, ayak=bas)
        cek = P(govde=(0.05 * h, -0.02 * h, -0.12 * h), egim=(-4, -2, -2), gogus=(-5, -2, -3), boyun=(-22, 0, 3), kafa=(20, 0, 2), cene=16, ayak=bas)

        def poz(t):
            p = kar(P(), kalkik, g(t, 0, kal))
            p = kar(p, gergin, g(t, kal, tut))
            w = min(max((t - tut) / (dus - tut), 0), 1)
            p = kar(p, vurdu, w * w)
            p = kar(p, cek, g(t, dus + 0.05, dus + 0.4))
            if t > dus:  # yere yayılan titreme, sonra suyu çekerken ağır ağır bastırır
                s = t - dus
                p["govde"] = p["govde"] + [0, 0, 0.05 * h * math.sin(s * 30) * math.exp(-s * 9)]
                w = g(t, dus + 0.3, dus + 0.6) * (1 - g(t, birak - 0.1, birak + 0.2))
                p["gogus"] = p["gogus"] + [2 * w * math.sin(s * 7), 0, 2.5 * w * math.sin(s * 5)]
            # ayak yerine sürünmeden, küçük bir adımla döner
            w = g(t, birak + 0.05, sure - 0.1)
            p = kar(p, P(), w)
            p["oR"] = p["oR"] + [0, 0, 0.12 * h * math.sin(math.pi * w), 14 * math.sin(math.pi * w), 0, 0, 0, 0]
            akinti(k, p, 2 * math.pi * t / sure, 0.8)
            return p
        k.m["girdap"].update(kemik="on4_R", at=round(dus, 2), birak=birak)
        return ornekle(poz, sure), sure, round(dus + 0.45, 2), []
    return f


def kuyruk_vur(kal, tut, birak):
    """Göl Abrası: kuyruğunu gövdesinin yanından kaldırıp yere çarpar; küçük girdap yeter."""
    def f(k):
        P, h = k.P, k.boy
        sure, dus = birak + 0.8, tut + 0.13

        def kuyruk(p, kalk, sav, kivrim):
            l = k.zincirler["kuyruk"]
            for i, b in enumerate(l):
                p[b] = p[b] + np.array([kalk if i == 0 else 0, 0, sav if i == 0 else 0]) + (np.array([kivrim, 0, 0]) if i > 1 else 0)
            return p
        kalkik = kuyruk(P(govde=(0.02 * h, -0.05 * h, -0.03 * h), egim=(-3, 5, -4), gogus=(2, 0, -4), boyun=(6, 0, 4), kafa=(-4, 0, 4)), 16, 12, 6)
        gergin = kuyruk(P(govde=(0.02 * h, -0.07 * h, -0.03 * h), egim=(-3, 7, -6), gogus=(2, 0, -5), boyun=(8, 0, 6), kafa=(-6, 0, 5)), 22, 14, 9)
        vurdu = kuyruk(P(govde=(0.03 * h, 0.05 * h, -0.1 * h), egim=(-2, -5, 5), gogus=(-4, 0, 4), boyun=(-14, 0, -4), kafa=(14, 0, -4), cene=18), -5, 0, -2)
        cek = kuyruk(P(govde=(0.03 * h, 0.03 * h, -0.06 * h), egim=(-2, -2, 2), gogus=(-3, 0, 2), boyun=(-14, 0, -2), kafa=(14, 0, -2), cene=12), -3, 0, 0)

        def poz(t):
            p = kar(P(), kalkik, g(t, 0, kal))
            p = kar(p, gergin, g(t, kal, tut))
            w = min(max((t - tut) / (dus - tut), 0), 1)
            p = kar(p, vurdu, w * w)
            p = kar(p, cek, g(t, dus + 0.05, dus + 0.35))
            if t > dus:
                s = t - dus
                p["govde"] = p["govde"] + [0, 0, 0.04 * h * math.sin(s * 32) * math.exp(-s * 9)]
            p = kar(p, P(), g(t, birak, sure))
            akinti(k, p, 2 * math.pi * t / sure, 0.6 * (1 - g(t, 0, 0.2) + g(t, birak, sure)))
            return p
        k.m["girdap"].update(kemik="kuyruk5", at=round(dus + 0.22, 2), birak=birak)  # kuyruk gövdeyi bu kadar geriden izler
        return ornekle(poz, sure), sure, round(dus + 0.62, 2), []
    return f


def darbe(guc=1.0, boyun=-30, sure=1.4):
    """Gerilemez: başını indirir, sırtını döner, ayakları yerinden kalkmaz; darbe sırtından geçip gider."""
    def f(k):
        P, h = k.P, k.boy
        don = 26 * guc
        siper = P(govde=(-0.02 * h, 0.03 * h, -0.16 * h), egim=(-3, -7 * guc, don), gogus=(-5, -5 * guc, 0.6 * don), boyun=(boyun, 0, 0.7 * don), kafa=(-6, 0, 0.5 * don),
                  kuyruk=(0, 0, -14))

        def poz(t):
            p = kar(P(), siper, g(t, 0, 0.13))
            s = max(t - 0.1, 0)  # sırtına inen vuruş: yalnız ezilip kabarır
            z = math.sin(s * 22) * math.exp(-s * 8) * guc
            p["govde"] = p["govde"] + [0, 0.02 * h * z, -0.07 * h * z]
            p["gogus"] = p["gogus"] + [-3 * z, 2.5 * z, 0]
            p = kar(p, P(), g(t, 0.62, sure))
            akinti(k, p, 2 * math.pi * t / sure, 0.4 * g(t, 0.5, sure))
            return p
        return ornekle(poz, sure)
    return f


def olum(derin, boyun, kafa, yan=0.0, sure=4.6):
    """Karanlık su ayağının altında açılır; çırpınmadan gömülür, bir an başını kaldırıp bakar, sonra suyun üstüne bırakır."""
    def f(k):
        P, h = k.P, k.boy

        def poz(t):
            z = -derin * ara(t, (0.35, 0.0), (1.0, 0.2), (2.2, 0.92), (2.9, 1.0), (3.6, 1.02))
            sal = g(t, 0.6, 1.2)  # suyun kaldırıp indirmesi
            z += 0.02 * h * sal * math.sin(2 * math.pi * t / 1.9)
            eg = ara(t, (0, 0.0), (0.12, 5.0), (0.5, -2.0), (1.3, -5.0), (2.2, 4.0), (3.0, 2.0))
            yat = ara(t, (0.3, 0.0), (0.9, 4.0), (1.6, -4.0), (2.4, 3.0), (3.2, 0.0))
            b = ara(t, (0, 0.0), (0.12, 10.0), (0.6, 0.35 * boyun), (1.15, 0.3 * boyun), (1.75, 6.0), (2.15, 6.0), (3.0, boyun), (3.15, boyun * 0.97), (3.5, boyun))
            c = ara(t, (0, 0.0), (0.12, -10.0), (0.6, -4.0), (1.15, 0.0), (1.75, 2.0), (2.15, 2.0), (3.0, kafa), (3.5, kafa))
            y = ara(t, (2.1, 0.0), (3.0, yan))
            ac = ara(t, (0, 0.0), (0.12, 18.0), (0.6, 6.0), (1.75, 14.0), (2.3, 10.0), (3.1, 3.0))
            p = P(govde=(0.02 * h, 0, z), egim=(eg, yat, 0), gogus=(0.4 * eg, 0.5 * yat, 0), boyun=(b, 0, 0), kafa=(c, 0, 0.1 * y), cene=ac,
                  ayak={a: (0, 0, z) for a in AYAK})
            dip = k.boyunlar[""][0]  # yana dönüş yalnız boynun dibinde: baş yan yatmadan suya iner
            p[dip] = p[dip] + [0, 0, y]
            akinti(k, p, 2 * math.pi * t / 4.6, 0.5 + 0.7 * sal * (1 - 0.6 * g(t, 3.0, sure)))
            return p
        return ornekle(poz, sure), sure, sure
    return f


KIRP = lambda *l: [x for a in l for x in ((a - 0.1, 0), (a, 1), (a + 0.04, 1), (a + 0.18, 0))]  # noqa: E731


def _ortak(sure, girdap, batak, **e):
    return dict(bekleme=dict(sure=sure, canli=0.0, agir=0.25, cene=1, hareket=bekleme), dalga=dict(kuyruk=0, biyikL=0, biyikR=0), taban=0.05, girdap=girdap, batak=batak,
                kosu=kos, kapak=dict(bekleme=KIRP(0.55 * sure), darbe=[(0.0, 0), (0.12, 0.9), (0.5, 0.9), (0.7, 0)], olum=[(0, 0), (2.9, 0), (3.7, 1), (4.6, 1)]), **e)


EK = {
    1: dict(**_ortak(6.0, dict(boy=0.75, cek=0.3), dict(at=0.15, boy=1.6)), darbe=darbe(1.1, -34, 1.3), darbe_sure=1.3, olum=olum(0.76, -112, 84, 58)),
    2: dict(**_ortak(7.0, dict(boy=1.05, cek=0.45), dict(at=0.15, boy=1.45)), darbe=darbe(0.8, -14, 1.5), darbe_sure=1.5, olum=olum(0.62, 6, -4, 6)),
    3: dict(**_ortak(8.0, dict(boy=1.25, cek=0.55, buz=True), dict(at=0.15, boy=1.45)), darbe=darbe(0.55, -26, 1.6), darbe_sure=1.6, olum=olum(0.68, -92, 56, 48),
            buz=dict(saldiri=[(0, 0), (0.9, 0.5), (1.24, 1.0), (1.5, 0.8), (2.6, 0.5), (3.2, 0)])),
}
SALDIRI = {1: kuyruk_vur(0.5, 0.68, 1.75), 2: vur(0.85, 1.05, 2.5), 3: vur(0.9, 1.1, 2.7, 0.5, 7.0)}
