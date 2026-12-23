"""Yutpa'nın hareketleri. Tarif (Murat onayı, 23 Ara 2026): Abra'nın eşi, doymak bilmeyen dişi ejder; çevik ve obur.

Yerinde duramaz: gövdesi yılan gibi kıvrılır, boynu alçalıp rakibini tartar, kuyruğunun ucu sabırsızca oynar. Alçaktan kıvrılarak
bir anda sokulur, ağzını kocaman açıp tek lokmada kapar; yerine dönünce başını kaldırıp yutkunur, yuttuğu ışık boğazından göğsüne
iner. Darbede gövdesini yana büküp kayarak sıyrılır. Düşerken yutkunmaya çalışır ama yutamaz, boğazındaki ışık söner; kendi
çevresine kıvrılıp başını kuyruğunun üstüne bırakır. Genç Yutpa ilk lokmasını boşa kapar. Gün Yutan Yutpa kanatları kapalı bekler;
saldırıda açar, ortalık tutulma gibi kararır, yutkununca ışık geri gelir.

EK["lokma"]: boğazdaki ışık: hareket -> [(an, yer: 0 ağız 1 göğüs, güç)]; kemikler ağızdan göğse. EK["tutulma"]: [(an, karanlık)].
EK["olcek"]: oyunda bu kadar iri çizilir (Murat 23 Ara: diğer kahramanlardan daha büyük olmalı).
"""
import math

import numpy as np
from scipy.optimize import minimize

from cekirdek import aci3
from huma import ara
from tulpar import g, iz, kar, ornekle

AYAK = ("oL", "oR", "aL", "aR")


def boyun_ver(k, p, *acilar):
    """Boynun her omuruna ayrı açı (eğ, yatır, çevir) ekler: boyun S gibi kıvrılabilsin."""
    l = k.boyunlar[""]
    for i, b in enumerate(l):
        p[b] = p[b] + np.array(acilar[min(i, len(acilar) - 1)], float)


def kivril(k, p, f, guc=1.0, kuyruk=1.0, bas=True):
    """Gövdeden geçen yılan dalgası; baş rakibinden ayrılmaz."""
    a = 9.0 * guc
    s = lambda e: math.sin(f - e)  # noqa: E731
    p["govde"] = p["govde"] + [0, 0.05 * k.boy * guc * s(0.4), 0]
    p["kalca"] = p["kalca"] + [0, -2.0 * guc * s(0.2), 0.8 * a * s(0)]
    p["gogus"] = p["gogus"] + [0, 1.5 * guc * s(0.8), -1.5 * a * s(0.5)]
    l = k.boyunlar[""]
    top = -0.7 * a * s(0.3)
    for i, b in enumerate(l):
        y = 1.5 * a * s(1.3 + 0.9 * i)
        p[b] = p[b] + [0, 0, y]
        top += y
    if bas:
        p["kafa"] = p["kafa"] + [0, 0, -top]
    q = k.zincirler["kuyruk"]
    for i, b in enumerate(q):
        p[b] = p[b] + np.array([0.25, 0, 1.0]) * (8.0 * kuyruk * (0.5 + 0.12 * i) * math.sin(f - 0.8 - 0.8 * i))


def ucu(k, p, t, guc=1.0):
    """Kuyruğunun ucu kedi gibi, sabırsızca oynar: iki kısa vuruş, bekler."""
    q = k.zincirler["kuyruk"]
    u = t % 1.3
    v = math.sin(2 * math.pi * u / 0.42) * (1 if u < 0.84 else 0) * guc
    p[q[-1]] = p[q[-1]] + [0, 0, 26 * v]
    p[q[-2]] = p[q[-2]] + [0, 0, 14 * v]


def bekleme(k, p, t, faz):
    """Durmadan kıvrılır; boynunu alçaltıp başını bir o yana bir bu yana yatırarak lokmasını tartar."""
    sure = k.m["bekleme"]["sure"]
    u = t / sure
    kivril(k, p, 2 * faz, 0.75, 1.3)
    egil = g(u, 0.12, 0.27) - g(u, 0.68, 0.84)  # alçalıp tartar
    yatir = g(u, 0.27, 0.38) - 2 * g(u, 0.46, 0.57) + g(u, 0.66, 0.76)
    p["govde"] = p["govde"] + [0.05 * k.boy * egil, 0, -0.07 * k.boy * egil + 0.015 * k.boy * math.sin(3 * faz)]
    n = len(k.boyunlar[""])
    tart = k.m["bekleme"].get("tart", 24)
    boyun_ver(k, p, (-tart * egil / n, 0, 0))
    p["kafa"] = p["kafa"] + [0.75 * tart * egil, 15 * yatir, 0]
    p["gogus"] = p["gogus"] + [-3 * egil, 0, 0]
    p["cene"] = p["cene"] + [-(4 + 4 * math.sin(3 * faz)) - 9 * egil * (0.5 + 0.5 * math.sin(4 * faz)), 0, 0]
    ucu(k, p, t)


def kosu(k, t, sure, guc=1.0):
    """Alçaktan, kıvrıla kıvrıla akar: karnı yere yakın, başı ileri uzanmış."""
    p = k.kosu(t, sure)
    h = k.boy
    p["govde"] = p["govde"] + [0, 0, -0.1 * h]
    boyun_ver(k, p, (-10, 0, 0))
    p["kafa"] = p["kafa"] + [9, 0, 0]
    kivril(k, p, 2 * math.pi * t / sure, 1.1 * guc, 1.6)
    if "kanat1_L" in p:
        q = k.P(kapa=1)
        for t_ in "LR":
            for i in "123":
                p[f"kanat{i}_{t_}"] = q[f"kanat{i}_{t_}"]
    return p


def yutkun(k, p, t, bas, guc=1.0):
    """Başını kaldırır, boynu uzar, lokma aşağı iner: her omur sırayla geriye çekilir."""
    w = g(t, bas - 0.45, bas) * (1 - g(t, bas + 0.75, bas + 1.2)) * guc
    n = len(k.boyunlar[""])
    kal = k.m["bekleme"].get("kaldir", 46)
    boyun_ver(k, p, *[(kal * w / n * (1.35 if i == 0 else 0.8), 0, 0) for i in range(n)])
    p["kafa"] = p["kafa"] + [-0.25 * kal * w, 0, 0]
    p["gogus"] = p["gogus"] + [7 * w, 0, 0]
    for i, b in enumerate(reversed(k.boyunlar[""])):  # yutkunma dalgası
        z = math.exp(-((t - bas - 0.12 - 0.17 * i) / 0.09) ** 2) * guc
        p[b] = p[b] + [-9 * z, 0, 0]
    z = math.exp(-((t - bas) / 0.1) ** 2) * guc
    p["kafa"] = p["kafa"] + [10 * z, 0, 0]
    return w


def kap(yaklas, yut, sure, bos=None, kanat=False, git=(0.42, 0.86), yan=0.16, ses=1.0):
    """git: atılışın başladığı ve kaptığı an. bos: ondan önce boşa kapanan lokma (kalkış, kapış anı ve yolun payı)."""
    def f(k):
        P, h = k.P, k.boy
        a, v = git
        kapali = dict(kapa=1.0) if kanat else {}
        don = v + 0.2          # lokmasıyla döner
        ev = don + 0.55
        yol = [(0, 0, 0, 0), (a, -0.03, 0, 0)]
        if bos:
            yol += [((a + v) / 2 - 0.02, 0.5, yan, -14), (v, 1.0, 0, 0)]
        else:
            yol += [(a + 0.55 * (v - a), 0.5, yan, -16), (v, 1.0, 0, 0)]
        yol += [(don, 1.0, 0, 0), (don + 0.3, 0.45, -0.5 * yan, 0), (ev, 0, 0, 0), (sure, 0, 0, 0)]
        if bos:
            b0, b1, pay = bos
            yol = [(0, 0, 0, 0), (b0, -0.03, 0, 0), (b0 + 0.5 * (b1 - b0), 0.5 * pay, -yan, 10), (b1, pay, 0, 0), (a, pay - 0.03, 0, 0)] + yol[2:]
        k.m["yol"] = dict(yaklas=yaklas, iz=iz(*yol))
        adim = 0.36
        pusu = P(govde=(-0.16 * h, 0, -0.24 * h), egim=(-2, 0, 0), gogus=(-4, 0, 0), boyun=(16, 0, 0), kafa=(-10, 0, 0), cene=4, **kapali)
        uzan = P(govde=(0.34 * h, 0, -0.14 * h), egim=(-3, 0, 0), gogus=(-4, 0, 0), boyun=(-30, 0, 0), kafa=(34, 0, 0), cene=44, **kapali,
                 ayak=dict(oL=(0.5 * h, 0, 0), oR=(0.24 * h, 0, 0), aL=(-0.05 * h, 0, 0, 20), aR=(0.22 * h, 0, 0)))
        kapti = P(govde=(0.4 * h, 0, -0.17 * h), egim=(-5, 0, 0), gogus=(-6, 0, 0), boyun=(-24, 0, 0), kafa=(-2, 0, 0), cene=-20, **kapali,
                  ayak=dict(oL=(0.5 * h, 0, 0), oR=(0.24 * h, 0, 0), aL=(-0.05 * h, 0, 0, 20), aR=(0.22 * h, 0, 0)))
        kopar = P(govde=(0.16 * h, 0, -0.1 * h), egim=(3, 0, 0), gogus=(5, 0, 0), boyun=(20, 10, 0), kafa=(4, 12, 0), cene=-20, **kapali,
                  ayak=dict(oL=(0.5 * h, 0, 0), oR=(0.24 * h, 0, 0), aL=(-0.05 * h, 0, 0, 12), aR=(0.22 * h, 0, 0)))
        dolu = P(cene=-20, **kapali)

        def lokma(p, t, a, v):  # pusu, akış, ağzı açık uzanış, kapış
            p = kar(p, pusu, g(t, a - 0.36, a - 0.06))
            s = g(t, a - 0.04, a + 0.06)
            p = kar(p, kosu(k, t - a, adim, 0.8), s)
            p = kar(p, uzan, g(t, v - 0.2, v - 0.05))
            w = min(max((t - v + 0.05) / 0.06, 0), 1)
            return kar(p, kapti, w * w)

        def poz(t):
            p = P(**kapali)
            if bos:
                b0, b1, _ = bos
                p = lokma(p, t, b0, b1)
                # dişleri havada çarpar; şaşırıp başını sallar
                s = max(t - b1, 0)
                sal = math.exp(-((s - 0.28) / 0.13) ** 2) * math.sin(s * 34)
                p = kar(p, P(govde=(-0.02, 0, -0.08 * h), boyun=(14, 0, 0), kafa=(-6, 0, 0), cene=10, **kapali), g(t, b1 + 0.1, b1 + 0.3))
                p["kafa"] = p["kafa"] + [0, 16 * sal, 20 * sal]
            p = lokma(p, t, a, v)
            p = kar(p, kopar, g(t, v + 0.05, don))
            s = g(t, don - 0.02, don + 0.1) * (1 - g(t, ev - 0.08, ev + 0.08))
            if s > 0:  # yüzü rakipte, geri geri akar
                q = kosu(k, -(t - don), 0.42, 0.7)
                q["cene"] = dolu["cene"]
                p = kar(p, q, s)
            p = kar(p, dolu, g(t, ev - 0.06, ev + 0.14))
            yutkun(k, p, t, yut)
            p = kar(p, P(**kapali), g(t, yut + 0.7, sure - 0.15))
            w = 1 - g(t, a - 0.4, a - 0.1) + g(t, ev, ev + 0.4)
            kivril(k, p, 2 * math.pi * t / 1.4, 0.35 * w, 0.8)
            ucu(k, p, t, 0.8 * g(t, yut + 0.5, yut + 0.7) * (1 - g(t, sure - 0.4, sure)))
            if kanat:  # kanatlarını açıp göğü örter, karanlıkta kapatıp dalar
                w = g(t, 0.05, 0.75) * (1 - g(t, a - 0.02, a + 0.2)) + 0.8 * g(t, don, don + 0.3) * (1 - g(t, ev, ev + 0.5))
                cir = 10 * math.sin(2 * math.pi * t / 0.9)
                q = P(kapa=0.0, kanat=(-8 + cir, 0, 0, 0, 0))
                sah = g(t, 0.05, 0.7) * (1 - g(t, a - 0.3, a - 0.05))
                for t_ in "LR":
                    for i in "123":
                        b = f"kanat{i}_{t_}"
                        p[b] = p[b] * (1 - w) + q[b] * w
                p["gogus"] = p["gogus"] + [9 * sah, 0, 0]
                boyun_ver(k, p, (13 * sah, 0, 0))
                p["kafa"] = p["kafa"] + [-16 * sah, 0, 0]
            return p
        k.m["lokma"]["saldiri"] = [(0, 0, 0), (v, 0, 0), (v + 0.06, 0, 0.9), (yut - 0.15, 0.02, 0.9), (yut, 0.05, 1.15), (yut + 0.75, 0.92, 1.1), (yut + 1.0, 1.0, 1.3), (yut + 1.5, 1.0, 0)]
        if kanat:
            k.m["tutulma"] = dict(saldiri=[(0, 0), (0.15, 0), (a - 0.12, 1), (yut + 0.3, 1), (yut + 0.95, 0)])
        return ornekle(poz, sure), sure, round(v, 2), []
    return f


def darbe(yana=0.42, sure=1.1):
    """Gövdesini yana büker, altından kayıp sıyrılır; dişini gösterip hemen yerine akar."""
    def f(k):
        P, h = k.P, k.boy
        y = yana * h
        siyril = P(govde=(-0.14 * h, y, -0.2 * h), egim=(-2, -10, 24), gogus=(-3, -8, -34), kafa=(2, -8, 0), cene=16, kuyruk=(0, 0, -50),
                   ayak=dict(oL=(-0.06 * h, y, 0), oR=(-0.06 * h, y, 0), aL=(-0.1 * h, 0.8 * y, 0), aR=(-0.1 * h, 0.8 * y, 0)))
        boyun_ver(k, siyril, (14, 0, 34), (10, 0, -10))
        n = len(k.boyunlar[""])
        siyril["kafa"] = siyril["kafa"] + [-12, 0, -(24 - 34 + 34 - 10 * (n - 1)) * 0.8]

        def poz(t):
            u = g(t, 0.0, 0.17) * (1 - g(t, 0.42, 0.86))
            p = kar(P(), siyril, u)
            hop = math.sin(math.pi * min(t / 0.17, 1)) + math.sin(math.pi * min(max((t - 0.42) / 0.44, 0), 1))
            for i, a in enumerate(AYAK):
                p[a] = p[a] + [0, 0, 0.13 * h * hop * (1 if i % 3 == 0 else 0.6), 12 * hop, 0, 0, 0, 0]
            hir = g(t, 0.14, 0.24) * (1 - g(t, 0.55, 0.8))  # dişlerini gösterir
            p["cene"] = p["cene"] + [-14 * hir * (1 + 0.25 * math.sin(t * 46)), 0, 0]
            p["kafa"] = p["kafa"] + [0, 2.5 * hir * math.sin(t * 40), 0]
            kivril(k, p, 2 * math.pi * t / 0.8, 0.5 * g(t, 0.4, 0.7) * (1 - g(t, 0.8, sure)), 1)
            return p
        return ornekle(poz, sure)
    return f


def yatir(k, p, zincir, hedef):
    """Kemik dizisinin uçlarını hedef noktalara götüren açıları bulur (öncekiler sabitken sırayla)."""
    for b, n in zip(zincir, hedef):
        r = k.isk.uc(b) - k.isk.bas(b)
        e = k.isk.eklem[b][2]
        D, H = k.isk.coz(p)
        kok = H[b]
        yon = np.array(n, float) - kok
        yon /= np.linalg.norm(yon)
        r = r / np.linalg.norm(r)
        f = lambda x: np.sum((D[e] @ aci3((x[0], 0, x[1])) @ r - yon) ** 2) + 2e-6 * (x @ x)  # noqa: E731
        s = min((minimize(f, x0, method="Nelder-Mead") for x0 in ((0, 0), (0, 60), (0, -60), (40, 0), (-40, 0))), key=lambda s: s.fun)
        p = {**p, b: np.array([s.x[0], 0.0, s.x[1]])}
    return p


def olum(cok, halka, boyun, kafa, sure=4.4, kanat=False):
    """İki kez yutkunmaya çalışır, yutamaz; ışık boğazında söner, kendi çevresine kıvrılıp başını kuyruğunun üstüne bırakır.
    halka: (merkez x, y, yarıçap, baş açısı, son açı) kuyruğun yerde yatacağı yay; boyun: omur uçlarının yerleri."""
    def f(k):
        P, h = k.P, k.boy
        kapali = dict(kapa=1.0) if kanat else {}
        ac = k.m["topla"]
        yat = P(govde=(0, 0, -cok * h), egim=(0, 5, 14), gogus=(-3, 3, 34), cene=-14, ayak=ac, **kapali)
        x, y, r, a0, a1 = halka
        q = k.zincirler["kuyruk"]
        n = len(q)
        a = np.radians(np.linspace(a0, a1, n))
        z = np.linspace(0.11, 0.035, n)
        yat = yatir(k, yat, q, [(x + r * math.cos(b), y + r * math.sin(b), c) for b, c in zip(a, z)])
        yat = yatir(k, yat, k.boyunlar[""] + ["kafa"], list(boyun) + [kafa])
        if kanat:  # kanatlar gövdenin iki yanından yere serilir
            for t in "LR":
                z = [f"kanat{i}_{t}" for i in (1, 2, 3)]
                D, H = k.isk.coz(yat)
                uc = [H[b] + D[b] @ (k.isk.uc(b) - k.isk.bas(b)) for b in z]
                yat = yatir(k, yat, z, [(u[0], u[1], c) for u, c in zip(uc, (0.3, 0.14, 0.03))])
        iki = (0.55, 1.35)  # yutkunma denemeleri

        def poz(t):
            p = P(**kapali)
            p = kar(p, P(govde=(-0.1 * h, 0, -0.06 * h), egim=(3, 0, 0), gogus=(5, 0, 0), cene=22, **kapali), g(t, 0, 0.1) * (1 - g(t, 0.15, 0.45)))
            for b, guc in zip(iki, (0.9, 1.1)):
                w = g(t, b - 0.32, b) * (1 - g(t, b + 0.28, b + 0.62)) * guc
                m = len(k.boyunlar[""])
                boyun_ver(k, p, *[(k.m["bekleme"].get("kaldir", 46) * w / m, 0, 0)])
                p["kafa"] = p["kafa"] + [-10 * w, 0, 0]
                p["gogus"] = p["gogus"] + [6 * w, 0, 0]
                z = math.exp(-((t - b - 0.12) / 0.1) ** 2)  # öğürür
                p["govde"] = p["govde"] + [0.05 * h * z, 0, -0.1 * h * z]
                boyun_ver(k, p, (-15 * z, 0, 0))
                p["cene"] = p["cene"] + [-24 * z, 0, 0]
            p["govde"] = p["govde"] + [0, 0, -0.16 * h * g(t, 1.0, 1.9)]
            sal = g(t, 1.6, 2.0) * (1 - g(t, 2.2, 2.7))  # dizleri titrer
            p["govde"] = p["govde"] + [0, 0.03 * h * sal * math.sin(t * 21), 0]
            # kuyruk önce sarar, sonra gövde çöker, en son baş iner
            u, w, s = g(t, 1.8, 3.0), g(t, 2.0, 3.1), g(t, 2.35, 3.75)
            for b in p:
                c = u if b.startswith("kuyruk") else s if b.startswith(("boyun", "kafa", "cene")) else w
                p[b] = p[b] * (1 - c) + yat[b] * c
            for a in AYAK:  # ayakları sürümeden toplar
                p[a] = p[a] + [0, 0, 0.05 * h * math.sin(math.pi * w), 0, 0, 0, 0, 0]
            z = math.sin(math.pi * min(max((t - 3.75) / 0.6, 0), 1))  # son soluk
            p["gogus"] = p["gogus"] + [1.5 * z, 0, 0]
            kivril(k, p, 2 * math.pi * t / 1.2, 0.3 * (1 - g(t, 1.6, 2.2)), 0.8)
            return p
        k.m["lokma"]["olum"] = [(0, 0.35, 0), (0.25, 0.3, 0), (0.6, 0.3, 1.2), (0.85, 0.5, 1.3), (1.15, 0.32, 0.9), (1.45, 0.52, 1.35), (1.75, 0.42, 0.9), (1.9, 0.42, 0.35), (2.05, 0.42, 1.0),
                                (2.2, 0.42, 0.25), (2.4, 0.42, 0.75), (2.6, 0.42, 0.15), (2.85, 0.42, 0.4), (3.3, 0.42, 0)]
        return ornekle(poz, sure), sure, 3.0
    return f


def _ortak(sure, olcek, bek, **e):
    return dict(bekleme=dict(sure=sure, canli=0.0, agir=0.25, cene=0, hareket=bekleme, **bek), dalga=dict(kuyruk=0, biyikL=3, biyikR=3), taban=0.04, olcek=olcek, kosu=kosu, kosu_sure=0.44,
                siper=0.06, darbe=darbe(), darbe_sure=1.1, lokma={}, **e)


EK = {
    1: dict(**_ortak(4.4, 1.3, dict(tart=10, kaldir=60)), topla=dict(oL=(-0.2, 0.2, 0, 0, 0, 0, 50), oR=(-0.2, 0.26, 0, 0, 0, 0, 40), aL=(0.02, 0.02, 0, 0, 0, 0, 25), aR=(0.16, 0.12, 0, 0, 0, 0, 10)), olum=olum(0.85, (0.0, 0.42, 0.5, 215, 430), [(0.38, 0.22, 0.24), (0.42, 0.44, 0.2), (0.3, 0.62, 0.16)], (0.0, 0.76, 0.1))),
    2: dict(**_ortak(4.8, 1.4, dict(tart=26, kaldir=44)), topla=dict(oL=(-0.2, 0.18, 0, 0, 0, 0, 50), oR=(-0.2, 0.26, 0, 0, 0, 0, 40), aL=(0.02, 0.02, 0, 0, 0, 0, 25), aR=(0.16, 0.12, 0, 0, 0, 0, 10)), olum=olum(0.85, (0.05, 0.42, 0.5, 215, 430), [(0.5, 0.25, 0.22), (0.5, 0.5, 0.16)], (0.25, 0.7, 0.1))),
    3: dict(**_ortak(5.6, 1.5, dict(tart=22, kaldir=40)), topla=dict(oL=(-0.2, 0.16, 0, 0, 0, 0, 50), oR=(-0.2, 0.26, 0, 0, 0, 0, 40), aL=(0.02, 0.02, 0, 0, 0, 0, 25), aR=(0.16, 0.12, 0, 0, 0, 0, 10)), olum=olum(0.72, (0.05, 0.4, 0.48, 215, 430), [(0.45, 0.24, 0.2), (0.44, 0.46, 0.14)], (0.22, 0.62, 0.08), kanat=True)),
}
SALDIRI = {1: kap(0.4, 2.75, 4.1, bos=(0.34, 0.68, 0.66), git=(1.25, 1.55), yan=0.12), 2: kap(0.4, 1.95, 3.3), 3: kap(0.4, 2.65, 4.1, kanat=True, git=(1.05, 1.42), yan=0.1)}
