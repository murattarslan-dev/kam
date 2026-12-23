"""Hüma'nın hareketleri. Tarif (Murat onayı, 23 Ara 2026): devlet kuşu; hiç yere konmaz, gölgesi kime düşerse ona baht gelir.

Yerin biraz üstünde süzülür; ayakları topludur, uzun kuyruğu dalgalanır, kanatlarını yavaşça çırpar. Saldırıda sessizce
yükselip rakibin üstüne süzülür, gölgesini düşürür, kanatlarını bir kez kapatıp açar ve altın bir ışık rakibin başına
iner; süzülerek yerine döner. Darbede havada savrulur, tüyü dökülür, kanadını gerip dengesini bulur. Düşerken döne döne
alçalır, ilk kez toprağa değer, başını kanadının altına koyup kapanır.
Ak Hüma ürkektir, alçaktan uçar ve sık çırpar. Ulu Hüma neredeyse hiç çırpmaz; vururken başının ardındaki güneş parlar.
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
         gogus=(0, 0, 0), kuyruk=(0, 0, 0), fark=0.0):
    """Havadaki poz. faz: çırpışın anı, guc: genliği, yuk: süzülme yüksekliğinin üstüne eklenen (kalça boyu),
    kapa: kanadın gövdeye kapanması, ac: yukarı açılması, ayak: 1 gövdeye toplu, 0 yerde, fark: sol ve sağ kanadın ayrılması."""
    u, h = k.m["ucus"], k.boy
    d = du = k.m["kapali_kanat"]
    c = np.array([math.cos(faz), math.cos(faz - 0.55), math.cos(faz - 1.15)])
    acik = np.array(u["orta"]) + guc * np.array(u["gen"]) * c + ac * np.array((1, 0.95, 0.85))
    w = {}
    for t, s in (("", 1), ("R", -1)):
        kp = np.array(d.get("kanat" + t, d["kanat"])) * kapa + (acik + s * fark) * (1 - kapa)
        ge = np.array(d.get("geri" + t, d["geri"])) * kapa + (np.array(u.get("geri" + t, u.get("geri", (0, 0, 0)))) + (geri, geri * 0.4, 0)) * (1 - kapa)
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


def golge(yuk=1.5, hiz=1.0, cirp=2):
    """Yükselir, rakibin üstüne süzülür, kanadını kapatıp açar; ışık iner, süzülerek döner."""
    def f(k):
        kalk, var, kapan, vur, birak, son = np.array((0.95, 1.95, 2.3, 2.62, 3.05, 4.7)) * hiz

        def p(t):
            y = ara(t, (0, 0), (0.22 * hiz, -0.12), (kalk, 0.75 * yuk), (var, yuk), (kapan, yuk * 0.97), (vur, yuk * 1.04), (birak, yuk * 1.06), (son - 0.25, 0.04), (son, 0))
            faz = 2 * math.pi * cirp * (g(t, 0.05, kalk) * 0.999)  # her çırpış kanat yukarıda başlar ve biter
            guc = 1.15 * (1 - g(t, kalk - 0.15, kalk + 0.25)) + 0.12
            don_faz = 2 * math.pi * g(t, son - 0.95, son)
            guc = guc + 0.8 * (g(t, son - 1.0, son - 0.7)) if t > birak else guc
            kapa = 0.94 * (g(t, var - 0.02, kapan) - g(t, kapan + 0.1, vur))
            ac = 26 * (g(t, kapan + 0.12, vur + 0.04) - g(t, vur + 0.1, birak + 0.2)) - 10 * (g(t, kalk, kalk + 0.4) - g(t, var - 0.1, kapan))
            e = ara(t, (0, 0), (0.3 * hiz, 8), (kalk, 2), (0.5 * (kalk + var), -16), (var, 6), (kapan, -8), (vur, 14), (birak, 8), (birak + 0.5, 12), (son - 0.4, 6), (son, 0))
            asag = ara(t, (0, 0), (kalk, -6), (var - 0.2, -26), (kapan, -34), (vur, -22), (birak, -18), (birak + 0.5, -4), (son, 0))  # gözü altındaki rakipte
            c = ucus(k, don_faz if t > birak else faz, guc, y, egim=(e, 0, 0), kapa=kapa, ac=ac, geri=-10 * g(t, vur - 0.15, vur) * (1 - g(t, birak, birak + 0.4)),
                     boyun=(0.5 * asag, 0, 0), kafa=(0.7 * asag - 0.4 * e, 0, 0), gogus=(6 * (g(t, kapan, vur) - g(t, vur, birak)), 0, 0),
                     kuyruk=(ara(t, (0, 0), (kalk, -14), (var, 8), (kapan, 12), (vur, -16), (birak, -8), (son, 0)), 0, 0))
            k.dalga(c, t, son)
            return c
        ust = k.m["ucus"].get("ust", 0.86)
        k.m["isik"]["golge"] = [round(float(var) - 0.45, 3), round(float(var) + 0.1, 3)]
        k.m["yol"]["iz"] = iz((0, 0, 0, 0), (kalk * 0.75, 0.03, 0, 0), (var, ust, 0, 0), (birak - 0.05, ust, 0, 0), (birak + 0.55, 0.62, 0.12, 0), (son - 0.45, 0.08, 0.05, 0), (son, 0, 0, 0))
        return ornekle(p, son), round(float(son), 3), round(float(vur) + 0.16, 3), []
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


_T1 = dict(kanat=(-10, -72, -43), kanatR=(-46, -46, -41), geri=(50, -17, -22), geriR=(50, -17, -25), burk=-15)
_T2 = dict(kanat=(-28, -62, -60), geri=(74, -7, 25), burk=22)
_T3 = dict(kanat=(-20, -37, -43), geri=(70, 4, 1), burk=8)
_ORTAK = dict(gerilme=0.9, gizli=0.02)

EK = {
    1: dict(**_ORTAK, bekleme=dict(sure=4.8, hareket=bekleme), kapali_kanat=_T1, darbe=darbe(1.15, 1.5), darbe_sure=1.5, olum=olum(1, 0.94), yol=dict(yaklas=1.0),
            ucus=dict(yer=0.3, cirp=6, orta=(10, 10, 8), gen=(26, 30, 34), geri=(-55, -10, 0), bak=26), yuva=dict(yuk=0.4, kuyruk=60, boyun=(98, 96, -97), kafa=(65, 0, -31)),
            isik=dict(kalin=0.7), tuy=dict(darbe=[0.08, 0.2], olum=[0.15, 0.9, 1.6])),
    2: dict(**_ORTAK, bekleme=dict(sure=6.4, hareket=bekleme), kapali_kanat=_T2, darbe=darbe(1.0, 1.55), darbe_sure=1.55, olum=olum(1), yol=dict(yaklas=1.0),
            ucus=dict(yer=0.22, kuyruk=(-9, 0, 0), cirp=4, orta=(16, 10, 0), gen=(24, 29, 34), bak=16, egim=(-38, 0, 0), boyun=(20, 0, 0), kafa=(18, 0, 0), ayak=(-0.3, 0.42, 95)), yuva=dict(yuk=0.36, kuyruk=90, boyun=(96, -96, -9), kafa=(95, 25, 95)),
            isik=dict(kalin=0.9), tuy=dict(darbe=[0.08, 0.2], olum=[0.15, 0.9, 1.7])),
    3: dict(**_ORTAK, bekleme=dict(sure=8.0, hareket=bekleme), kapali_kanat=_T3, darbe=darbe(0.65, 1.6), darbe_sure=1.6, olum=olum(1, 1.12), yol=dict(yaklas=1.0),
            ucus=dict(yer=0.32, kuyruk=(-10, 0, 0), ek=dict(tuyU1=(0, 0, 100), tuyU2=(0, 0, 65)), cirp=1, suzul=True, orta=(18, 14, 8), gen=(24, 28, 32), bak=10, egim=(-38, 0, 0), boyun=(20, 0, 0), kafa=(18, 0, 0), ayak=(-0.3, 0.42, 95)), yuva=dict(yuk=0.42, kuyruk=60, boyun=(-51, -97, 95), kafa=(49, 0, 60)),
            isik=dict(kalin=1.25), tuy=dict(darbe=[0.1], olum=[0.15, 0.9, 1.7]),
            kor=dict(saldiri=[[0, 1], [1.6, 1.05], [2.6, 1.3], [2.95, 2.1], [3.3, 1.9], [4.0, 1.0]], darbe=[[0, 1], [0.1, 1.4], [0.6, 1]], olum=[[0, 1], [0.6, 0.9], [2.8, 0.6], [4.6, 0.12]])),
}
SALDIRI = {1: golge(0.95, 0.86, 3), 2: golge(0.92, 1.0, 2), 3: golge(1.3, 1.12, 1)}
