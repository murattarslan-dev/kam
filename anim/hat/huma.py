"""Hüma'nın hareketleri. Tarif (Murat onayı, 23 Ara 2026): devlet kuşu; hiç yere konmaz, gölgesi kime düşerse ona baht gelir.

Yerin biraz üstünde süzülür; ayakları topludur, uzun kuyruğu dalgalanır, kanatlarını yavaşça çırpar. Saldırıda (tarif onayı aynı
gün 19:44) bir çırpışla yükselip kanatlarını arkaya gerer, öne savurur; devlet tüyleri altın izlerle rakibe saplanır,
kendisi savuruşun hızıyla geri kayıp yerine süzülür. Darbede havada savrulur, tüyü dökülür, kanadını gerip dengesini bulur. Düşerken döne döne
alçalır, ilk kez toprağa değer, başını kanadının altına koyup kapanır.
Ak Hüma ürkektir, alçaktan uçar, sık çırpar, tek kanadıyla birkaç tüy atar. Ulu Hüma neredeyse hiç çırpmaz; iki kez savurur, ikincisinde
başının ardındaki güneş parlar ve tüyler alev alır.
"""
import math

import numpy as np

from cekirdek import YUMUSAK
from tulpar import g, iz, ornekle


def ara(t, *l):
    """[(an, değer), ...] arasında yumuşak geçiş; değer sayı ya da dizi."""
    if t <= l[0][0]:
        return np.array(l[0][1], float)
    for (a, x), (b, y) in zip(l, l[1:]):
        if t <= b:
            return np.array(x, float) + (np.array(y, float) - np.array(x, float)) * YUMUSAK((t - a) / (b - a))
    return np.array(l[-1][1], float)


def ucus(k, faz=0.0, guc=1.0, yuk=0.0, kay=(0, 0), egim=(0, 0, 0), yon=0.0, kapa=0.0, ac=0.0, geri=0.0, ayak=1.0, boyun=(0, 0, 0), kafa=(0, 0, 0),
         gogus=(0, 0, 0), kuyruk=(0, 0, 0), fark=0.0, kol=((0, 0), (0, 0))):
    """Havadaki poz. faz: çırpışın anı, guc: genliği, yuk: süzülme yüksekliğinin üstüne eklenen (kalça boyu),
    kapa: kanadın gövdeye kapanması, ac: yukarı açılması, ayak: 1 gövdeye toplu, 0 yerde, fark: sol ve sağ kanadın ayrılması,
    kol: (sol, sağ) kanada eklenen (kaldırma, geri çekme)."""
    u, h = k.m["ucus"], k.boy
    d = du = k.m["kapali_kanat"]
    c = np.array([math.cos(faz), math.cos(faz - 0.55), math.cos(faz - 1.15)])
    acik = np.array(u["orta"]) + guc * np.array(u["gen"]) * c + ac * np.array((1, 0.95, 0.85))
    w = {}
    for (t, s), (kal, cek) in zip((("", 1), ("R", -1)), kol):
        kp = np.array(d.get("kanat" + t, d["kanat"])) * kapa + (acik + s * fark + kal) * (1 - kapa)
        ge = np.array(d.get("geri" + t, d["geri"])) * kapa + (np.array(u.get("geri" + t, u.get("geri", (0, 0, 0)))) + (geri, geri * 0.4, 0) + np.array(cek)) * (1 - kapa)
        w["kanat" + t], w["geri" + t] = tuple(kp), tuple(ge)
    b = np.array(du.get("burk", 0), float) * kapa - 7 * guc * math.sin(faz) * (1 - kapa)
    w["burk"] = tuple(np.broadcast_to(b, 2))
    top = u.get("ayak", (-0.12, 0.26, 58))
    ay = {t: tuple(np.array((top[0] * h * (1 + 0.25 * i), 0, top[1] * h, top[2] + 6 * i, 0, 1)) * ayak) for i, t in enumerate("LR")}
    p = k.P(govde=(kay[0] * h, kay[1] * h, (u["yer"] + yuk - 0.05 * guc * math.sin(faz - 0.3)) * h), egim=(0, 0, 0), gogus=gogus, boyun=np.array(boyun) + u.get("boyun", (0, 0, 0)), kafa=np.array(kafa) + u.get("kafa", (0, 0, 0)),
            kuyruk=np.array(kuyruk) + u.get("kuyruk", (0, 0, 0)), ayak=ay, **w)
    for b, v in u.get("ek", {}).items():
        p[b] = p[b] + np.array(v, float)
    p["kalca"] = p["kalca"] + np.array(u.get("egim", (0, 0, 0))) + egim + np.array((0, 0, yon))
    return p


def bekleme(k, t, sure):
    u = k.m["ucus"]
    f = 2 * math.pi * t / sure
    s = t / sure
    faz = 2 * math.pi * u["cirp"] * t / sure
    guc = 1.0
    if u.get("suzul"):  # neredeyse hiç çırpmaz: döngüde tek ağır çırpış, gerisi süzülüş
        w = g(s, 0.5, 0.6) - g(s, 0.8, 0.92)
        faz, guc = 2 * math.pi * min(max((s - 0.5) / 0.42, 0), 1), 0.16 + 0.84 * w
    bak = u.get("bak", 14) * (g(s, 0.12, 0.2) - g(s, 0.34, 0.42)) - 0.8 * u.get("bak", 14) * (g(s, 0.6, 0.68) - g(s, 0.82, 0.9))
    yat = 0.5 * bak
    p = ucus(k, faz, guc, yuk=0.06 * math.sin(f), kay=(0.03 * math.sin(f + 1), 0.05 * math.sin(f)), egim=(2 * math.sin(f + 0.6), 3 * math.sin(f + 0.4), 0),
             boyun=(3 * math.sin(f), 0, 0.35 * bak), kafa=(-2 * math.sin(f), yat, 0.6 * bak), kuyruk=(5 * math.sin(f - 0.8), 0, 9 * math.sin(f - 1.2)))
    k.dalga(p, t, sure)
    return p


def savur(dalga, yuk=0.55, tek=None):
    """Devlet tüyleri: bir çırpışla yükselir, kanatlarını arkaya gerer, öne savurup tüylerini fırlatır; hızıyla geri kayar, yerine süzülür.
    dalga: [(savuruş anı, tüy sayısı, alev)]; tek: yalnız o yandaki kanadıyla ("L" ya da "R") savurur."""
    def f(k):
        ilk, sona = dalga[0][0], dalga[-1][0]
        kalk, don = ilk - 0.5, sona + 0.55
        son = don + 1.25
        pay = {"L": (1.0, 0.2), "R": (0.2, 1.0), None: (1.0, 1.0)}[tek]

        def p(t):
            ger = sav = 0.0
            for i, (v, _, _) in enumerate(dalga):  # gerilir, bir anda savurur, ağır ağır toplar
                b = v - 0.62 if i == 0 else dalga[i - 1][0] + 0.2
                ger = max(ger, g(t, b, v - 0.18) * (1 - g(t, v - 0.1, v + 0.02)))
                sav = max(sav, g(t, v - 0.1, v + 0.05) * (1 - g(t, v + 0.18, v + (0.4 if v < sona else 0.75))))
            titre = 1.5 * ger * math.sin(t * 38)
            y = ara(t, (0, 0), (0.2, -0.14), (kalk, yuk), (ilk - 0.1, yuk * 1.12), (ilk + 0.15, yuk * 0.95), (sona + 0.2, yuk * 0.9), (don, yuk * 0.75), (son - 0.2, -0.02), (son, 0))
            guc = 1.2 * (g(t, 0, 0.1) * (1 - g(t, kalk - 0.12, kalk + 0.1))) + g(t, don - 0.1, don + 0.25) * 0.9 + (1 - g(t, 0, 0.1)) * (1 if t < 0.1 else 0)
            guc = guc * (1 if t < son - 0.3 else 1) + (g(t, son - 0.3, son) * 0.1)
            faz = 2 * math.pi * (g(t, 0.0, kalk) if t < ilk else g(t, don - 0.1, son))
            kal = np.array([30 * ger - 26 * sav + titre] * 3) * (1, 0.8, 0.6)
            kt = np.array((44 * ger - 62 * sav, 14 * ger - 30 * sav, 0))
            e = 34 * ger - 14 * sav
            c = ucus(k, faz, guc, y, egim=(e, 0, 0), yon={"L": -1, "R": 1, None: 0}[tek] * (14 * sav - 16 * ger),
                     boyun=(-0.35 * e, 0, 0), kafa=(-0.5 * e, 0, 0), gogus=(9 * ger - 12 * sav, 0, 0),
                     kuyruk=(-10 * ger + 16 * sav, 0, 0), kol=[(kal * q, kt * q) for q in pay])
            if tek:  # başı yine rakibinde
                c["kafa"] = c["kafa"] - np.array((0, 0, {"L": -1, "R": 1}[tek] * (14 * sav - 16 * ger)))
            k.dalga(c, t, son)
            return c
        geri = [x for v, _, _ in dalga for x in ((v - 0.1, 0.03 if v == ilk else -0.06, 0, 0), (v + 0.28, -0.1 if v == ilk else -0.16, 0, 0))]
        k.m["yol"]["iz"] = iz((0, 0, 0, 0), (kalk, 0.0, 0, 0), *geri, (don + 0.2, geri[-1][1] * 0.9, 0, 0), (son, 0, 0, 0))
        k.m["tuyok"] = [dict(at=round(v, 3), n=n, kanat=[tek] if tek else ["L", "R"], alev=alev) for v, n, alev in dalga]
        return ornekle(p, son), round(son, 3), round(ilk + 0.42, 3), []
    return f


def darbe(guc=1.0, sure=1.5):
    def f(k):
        def p(t):
            x = ara(t, (0, 0), (0.12, -0.18), (0.4, -0.42), (0.8, -0.26), (sure, 0)) * guc
            z = ara(t, (0, 0), (0.12, 0.05), (0.45, -0.14), (0.85, 0.06), (sure, 0)) * guc
            yat = ara(t, (0, 0), (0.16, 26), (0.45, 16), (0.75, -9), (1.1, 3), (sure, 0)) * guc
            yon = ara(t, (0, 0), (0.2, 22), (0.5, 14), (0.85, -4), (sure, 0)) * guc
            e = ara(t, (0, 0), (0.12, 14), (0.4, 18), (0.8, -4), (sure, 0)) * guc
            ac = ara(t, (0, 0), (0.12, 26), (0.32, -14), (0.6, 16), (0.95, 4), (sure, 0))
            fark = ara(t, (0, 0), (0.16, -26), (0.4, 10), (0.7, 4), (sure, 0)) * guc
            c = ucus(k, 2 * math.pi * g(t, 0.5, sure), 1 - 0.7 * (g(t, 0, 0.1) - g(t, 0.5, 0.8)), z, (x, 0), (e, yat, 0), yon, ac=ac, fark=fark,
                     boyun=(ara(t, (0, 0), (0.1, 18), (0.32, -16), (0.7, 4), (sure, 0)), 0, -0.5 * yon), kafa=(ara(t, (0, 0), (0.1, -20), (0.32, 8), (0.7, 0), (sure, 0)), -0.6 * yat, -0.4 * yon),
                     kuyruk=(ara(t, (0, 0), (0.2, 16), (0.5, -12), (sure, 0)), 0, -0.5 * yon))
            k.dalga(c, t, sure)
            return c
        return ornekle(p, sure)
    return f


def olum(tur=1.0, agir=1.0):
    """tur: inerken kendi çevresinde kaç kez döner."""
    def f(k):
        m, h = k.m, k.boy
        yn = m["yuva"]  # yerde kapandığı duruş: kalçanın yerden yüksekliği, boynun ve başın kanat altına kıvrılışı
        dus, kon, cok, kapan, son = 0.55, 2.5 * agir, 3.0 * agir, 3.9 * agir, 4.9 * agir
        u = m["ucus"]

        def p(t):
            v = min(max((t - dus) / (kon - dus), 0), 1)
            yon = 360 * tur * (v * v * (3 - 2 * v) * 0.6 + v * 0.4)
            hava = 1 - g(t, dus, kon)
            z = ara(t, (0, 0), (0.3, 0.22), (dus, 0.2), (kon, -u["yer"]), (cok, -u["yer"] - 0.2), (kapan - 0.2, -u["yer"] - 1 + yn["yuk"]), (son, -u["yer"] - 1 + yn["yuk"]))
            r = 0.3 * math.sin(math.pi * v)  # inişin sarmalı
            kay = (-0.1 * g(t, 0, 0.3) + r * math.sin(math.radians(yon)), r * (1 - math.cos(math.radians(yon))))
            yat = ara(t, (0, 0), (0.15, 14), (dus + 0.3, -20), (kon - 0.3, -14), (kon, 0), (cok, 4), (kapan, 0))
            e = ara(t, (0, 0), (0.12, 12), (dus, 4), (kon - 0.3, 10), (kon, 6), (cok, -4), (kapan, yn.get("egim", -10)), (son, yn.get("egim", -10)))
            kapa = g(t, kon + 0.1, kapan)
            yorgun = g(t, 0.15, dus) * (1 - g(t, kon, cok))
            cirp = max(0, math.sin(math.pi * v)) * 0.35
            w = g(t, cok, kapan)
            b, ka = np.array(yn["boyun"], float), np.array(yn["kafa"], float)
            w2 = g(t, kapan - 0.45, son - 0.2)
            c = ucus(k, 2 * math.pi * 2.0 * v, 1 - g(t, 0, 0.2) + cirp, z, kay, (e, yat, 0), yon, kapa=kapa,
                     ac=ara(t, (0, 0), (0.12, 22), (dus, 20), (kon - 0.2, 30), (kon + 0.1, 14), (kapan, 0)), fark=ara(t, (0, 0), (0.2, 14), (kon, 10), (cok, 0)),
                     ayak=1 - g(t, kon - 0.35, kon),
                     boyun=ara(t, (0, 0), (0.12, 14), (dus, -12), (kon, -8), (cok, 6), (kapan - 0.45, 2)) * np.array((1, 0, 0)) + b * w2,
                     kafa=ara(t, (0, 0), (0.12, -16), (dus, -18), (kon, -14), (cok, -8), (kapan - 0.45, -10)) * np.array((1, 0, 0)) * (1 - w2) + ka * w2,
                     gogus=np.array(yn.get("gogus", (0, 0, 0))) * w, kuyruk=(-14 * yorgun + yn.get("kuyruk", 0) * w, 0, 0))
            k.dalga(c, t, son, hava)
            return c
        l = ornekle(p, son)
        return l + [(round(son + 0.3, 3), None, YUMUSAK)], round(son + 0.3, 2), round(kon - 0.1, 2)
    return f


_T1 = dict(kanat=(-46, -65, -50), kanatR=(-43, -85, -90), geri=(-14, 11, 25), geriR=(50, 25, 25), burk=(-14, -25))
_T2 = dict(kanat=(-28, -62, -60), geri=(74, -7, 25), burk=22)
_T3 = dict(kanat=(-20, -37, -43), geri=(70, 4, 1), burk=8)
_ORTAK = dict(gerilme=0.9, gizli=0.02)

EK = {
    1: dict(**_ORTAK, bekleme=dict(sure=4.8, hareket=bekleme), kapali_kanat=_T1, darbe=darbe(1.15, 1.5), darbe_sure=1.5, olum=olum(1, 0.94), yol=dict(yaklas=1.0),
            ucus=dict(yer=0.24, kuyruk=(-9, 0, 0), cirp=6, orta=(12, 10, 6), gen=(26, 30, 34), geri=(-62, 0, 0), geriR=(74, 0, 0), bak=20, egim=(-38, 0, 0), boyun=(20, 0, 0), kafa=(18, 0, 0), ayak=(-0.3, 0.42, 95)), yuva=dict(yuk=0.4, kuyruk=60, boyun=(98, 96, -97), kafa=(65, 0, -31)),
            tuy=dict(darbe=[0.08, 0.2], olum=[0.15, 0.9, 1.6])),
    2: dict(**_ORTAK, bekleme=dict(sure=6.4, hareket=bekleme), kapali_kanat=_T2, darbe=darbe(1.0, 1.55), darbe_sure=1.55, olum=olum(1), yol=dict(yaklas=1.0),
            ucus=dict(yer=0.22, kuyruk=(-9, 0, 0), cirp=4, orta=(16, 10, 0), gen=(24, 29, 34), bak=16, egim=(-38, 0, 0), boyun=(20, 0, 0), kafa=(18, 0, 0), ayak=(-0.3, 0.42, 95)), yuva=dict(yuk=0.36, kuyruk=90, boyun=(96, -96, -9), kafa=(95, 25, 95)),
            tuy=dict(darbe=[0.08, 0.2], olum=[0.15, 0.9, 1.7])),
    3: dict(**_ORTAK, bekleme=dict(sure=8.0, hareket=bekleme), kapali_kanat=_T3, darbe=darbe(0.65, 1.6), darbe_sure=1.6, olum=olum(1, 1.12), yol=dict(yaklas=1.0),
            ucus=dict(yer=0.32, kuyruk=(-10, 0, 0), ek=dict(tuyU1=(0, 0, 100), tuyU2=(0, 0, 65)), cirp=1, suzul=True, orta=(18, 14, 8), gen=(24, 28, 32), bak=10, egim=(-38, 0, 0), boyun=(20, 0, 0), kafa=(18, 0, 0), ayak=(-0.3, 0.42, 95)), yuva=dict(yuk=0.42, kuyruk=60, boyun=(-51, -97, 95), kafa=(49, 0, 60)),
            tuy=dict(darbe=[0.1], olum=[0.15, 0.9, 1.7]),
            kor=dict(saldiri=[[0, 1], [0.6, 1.1], [1.1, 1.6], [1.3, 1.2], [1.95, 2.3], [2.2, 1.9], [3.0, 1.0]], darbe=[[0, 1], [0.1, 1.4], [0.6, 1]], olum=[[0, 1], [0.6, 0.9], [2.8, 0.6], [4.6, 0.12]])),
}
SALDIRI = {1: savur([(0.95, 4, 0)], 0.4, "L"), 2: savur([(1.15, 9, 0)]), 3: savur([(1.25, 8, 0), (2.0, 14, 1)], 0.6)}
