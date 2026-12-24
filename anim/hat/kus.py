"""İki ayaklı kuşlar: iskelet ve hareketler. Çok başlı ve çift kanatlı olabilir.

İşaretler (kahramanlar.py):
  omurga, baslar, zincir, sabit: dortayak.py'deki gibi
  bacak: "L" ve "R" -> [kalça, diz ya da topuk, bilek, parmak ucu]
  kanat (ve varsa kanatb, ikinci çift): "L" ve "R" -> [omuz, dirsek, bilek, uç]
  durus: beklerken kanatların açıları (kanat, geri, burk; ikinci çiftin geri ve burk değeri ayrıysa gerib, burkb)
  yer: ayak tabanının modeldeki yüksekliği (kuyruğu ayağından aşağı sarkan modeller yere indirilir)

Kanat açıları modelin duruşundan bağımsızdır: (üst kol, ön kol, uç) parçalarının yatayla açısı; + yukarı. Böylece kanadı
toplu ya da havada olan modeller aynı çırpışı ve aynı katlanmayı yapar. None: modelin kendi duruşu.
"""
import math

import numpy as np

from cekirdek import CIK, DAL, YUMUSAK, Iskelet, Uzuv, aci3
from dortayak import Dortayak, iki
from insan import R3

KAPALI = (-62, -80, -90)    # gövdeye yaslı
YUKARI = (58, 50, 42)
ASAGI = (-28, -36, -46)
GERIN = (38, 24, 8)


def kur(m):
    o = [R3(p) for p in m["omurga"]]
    r = m.get("kalin", 1.0)
    E, uz, sallan = {}, [], {}
    E["kalca"] = (o[0], o[1], None, 0.2 * r)
    E["gogus"] = (o[1], o[2], "kalca", 0.22 * r)
    for ad, b in m["baslar"].items():
        l = [R3(p) for p in b["boyun"]]
        e = "gogus"
        for i in range(len(l) - 1):
            E[f"boyun{ad}{i + 1}"] = (l[i], l[i + 1], e, b.get("kalin", 0.13 * r))
            e = f"boyun{ad}{i + 1}"
        E[f"kafa{ad}"] = (*map(R3, b["kafa"]), e, b.get("kafa_kalin", 0.13 * r))
    for t, l in iki(m["bacak"]).items():
        l = [R3(p) for p in l]
        k = m.get("bacak_kalin", 1.0) * r
        E[f"bacak1_{t}"] = (l[0], l[1], "kalca", 0.1 * k)
        E[f"bacak2_{t}"] = (l[1], l[2], f"bacak1_{t}", 0.05 * k)
        E[f"ayak_{t}"] = (l[2], l[3], f"bacak2_{t}", 0.07 * k)
        uz.append(Uzuv(t, f"bacak1_{t}", f"bacak2_{t}", f"ayak_{t}", "kalca", m.get("diz", (1, 0, 0))))
    for cift in ("kanat", "kanatb"):
        if cift in m:
            for t, l in iki(m[cift]).items():
                l = [R3(p) for p in l]
                kk = m.get("kanat_kalin", 0.12)
                E[f"{cift}1_{t}"] = (l[0], l[1], "gogus", kk)
                E[f"{cift}2_{t}"] = (l[1], l[2], f"{cift}1_{t}", kk)
                E[f"{cift}3_{t}"] = (l[2], l[3], f"{cift}2_{t}", kk * 1.2)
                sallan[f"{cift}3_{t}"] = (4.2, 0.65)
    for ad, (e, l, kal, f) in m.get("zincir", {}).items():
        l = [R3(p) for p in l]
        for i in range(len(l) - 1):
            E[f"{ad}{i + 1}"] = (l[i], l[i + 1], e if i == 0 else f"{ad}{i}", kal * (1 - 0.05 * i))
            sallan[f"{ad}{i + 1}"] = (f[0] * 0.9 ** i, f[1])
    for ad, (e, b, u, kal) in m.get("sabit", {}).items():
        E[ad] = (R3(b), R3(u), e, kal)
    yay = {"gogus": (9, 0.8)}
    for c in ("kanat", "kanatb"):
        yay[f"{c}1"], yay[f"{c}2"] = (8, 0.8), (6, 0.75)
    for ad, b in m["baslar"].items():
        for i in range(len(b["boyun"]) - 1):
            yay[f"boyun{ad}{i + 1}"] = (8 - i, 0.75)
        yay[f"kafa{ad}"] = (9, 0.7)
    return Iskelet(E, uz, sallan, yay)


class Kus(Dortayak):
    def __init__(self, m):
        self.m, self.isk = m, kur(m)
        self.bos = self.isk.bos()
        self.kok = self.isk.bas("kalca")
        self.yer = m.get("yer", 0.0)
        self.boy = self.kok[2] - self.yer
        self.zincirler = {ad: [a for a in self.isk.sira if a.startswith(ad) and a[len(ad):].isdigit()] for ad in m.get("zincir", {})}
        self.boyunlar = {ad: [f"boyun{ad}{i + 1}" for i in range(len(b["boyun"]) - 1)] for ad, b in m["baslar"].items()}
        self.s = m.get("devril", 1)
        self.durus = m.get("durus", {})
        self.geri, self.burk = self.durus.get("geri", (0, 0, 0)), self.durus.get("burk", 0)  # duruşta kanadın toplanması
        self.geriR = self.durus.get("geriR", self.geri)
        self.altta = {k: self.durus[k + "b"] for k in ("geri", "burk") if k + "b" in self.durus}  # alt çiftin kendi toplanması
        self.isk.taban = 0.03
        self.ciftler = [c for c in ("kanat", "kanatb") if c in m]
        # her kanat parçasının duruştaki yükseliş açısı ve kanadın yatay yönü
        self.kan = {}
        for c in self.ciftler:
            for t in "LR":
                yon = self.isk.bas(f"{c}3_{t}") - self.isk.bas(f"{c}1_{t}")
                y = yon[:2] / np.linalg.norm(yon[:2])
                e = []
                for i in (1, 2, 3):
                    d = self.isk.uc(f"{c}{i}_{t}") - self.isk.bas(f"{c}{i}_{t}")
                    e.append(math.degrees(math.atan2(d[2], d[:2] @ y)))
                self.kan[c, t] = (y, e)

    def _kanat(self, d, c, t, v, geri, burk):
        """v: üç parçanın yükseliş açısı; geri: (omuz, dirsek, bilek) geriye toplanma; burk: hücum açısı (tek sayı ya da sol, sağ)."""
        y, e = self.kan[c, t]
        es = self.m.get("kanat_es", (1, 1, 1))
        fark = [0.0] * 3 if v is None else [(a - b) * k for a, b, k in zip(v, e, es)]
        onceki, yan = 0.0, 1 if t == "L" else -1
        for i in range(3):
            q = fark[i] - onceki
            onceki = fark[i]
            d[f"{c}{i + 1}_{t}"] = np.array([y[0] * q + (burk if i == 0 else 0), y[1] * q, geri[i] * yan], float)

    def P(self, govde=(0, 0, 0), egim=(0, 0, 0), gogus=(0, 0, 0), boyun=(0, 0, 0), kafa=(0, 0, 0), kuyruk=(0, 0, 0),
          kanat=None, kanatR=None, kanatb=None, kanatbR=None, geri=None, geriR=None, burk=None, baslar=None, ayak=None, cene=0, **ek):
        d = dict(self.bos)
        du = self.durus
        d["kalca"] = np.array(egim, float) + du.get("egim", (0, 0, 0))
        d["govde"] = np.array(govde, float) + du.get("govde", (0, 0, 0)) - (0, 0, self.yer)
        d["gogus"] = np.array(gogus, float) + du.get("gogus", (0, 0, 0))
        for ad, l in self.boyunlar.items():
            fb, fk = (baslar or {}).get(ad, ((0, 0, 0), (0, 0, 0)))[:2]
            b = np.array(boyun, float) + fb + self.m["baslar"][ad].get("durus", (0, 0, 0))
            for a in l:
                d[a] = b / len(l)
            d[f"kafa{ad}"] = np.array(kafa, float) + fk + self.m["baslar"][ad].get("bak", (0, 0, 0))
        ayak = ayak or {}
        for t in "LR":
            v = ayak.get(t, ayak.get("i", ()))
            v = np.array(tuple(v) + (0,) * (8 - len(v)), float)
            if t not in ayak and t == "R":
                v[[1, 6, 7]] *= -1
            v[2] -= self.yer * (1 - v[5])
            v0 = du.get(t, ())
            v[:len(v0)] += np.array(v0, float) * (1 - v[5])
            d[t] = v
        dinlen = du.get("kanat")
        # kanat duruşta kalıyorsa geriye toplanması ve dönüklüğü de duruştan gelir
        acik = kanat is not None
        if not (geri or acik):
            geri, geriR = self.geri, geriR or self.geriR
        geri = geri or (0, 0, 0)
        burk = burk if burk is not None else (0 if acik else self.burk)
        for c, L, R in (("kanat", kanat, kanatR), ("kanatb", kanatb or kanat, kanatbR or kanatb or kanatR)):
            if c in self.ciftler:
                g, gR, b = geri, geriR or geri, burk
                if c == "kanatb" and self.altta and geri == self.geri:
                    g = gR = self.altta.get("geri", geri)
                    b = self.altta.get("burk", burk)
                self._kanat(d, c, "L", L or du.get(c, dinlen), g, b if np.isscalar(b) else b[0])
                self._kanat(d, c, "R", R or L or du.get(c + "R") or du.get(c, dinlen), gR, b if np.isscalar(b) else b[1])
        for ad, v in {"kuyruk": kuyruk, **ek}.items():
            l = self.zincirler.get(ad, [ad] if ad in d else [])
            v = np.array(v, float) + du.get(ad, (0, 0, 0))
            for a in l:
                d[a] = d[a] + v / max(len(l), 1)
        return d

    def dinlen(self, c="kanat"):
        """Beklerken kanadın üç açısı (çırpınma ve silkinme bunun üstüne biner)."""
        v = self.durus.get(c, self.durus.get("kanat"))
        return np.array(v if v is not None else (np.array(self.kan[c, "L"][1]) + self.kan[c, "R"][1]) / 2, float)

    # ---------------------------------------------------------------- döngüler

    @staticmethod
    def bakis(t, *duraklar):
        """Kuş bakışı: baş bir yere kilitlenir, sonra çok hızlı başka yere döner."""
        v = duraklar[-1][1]
        for sn, a in duraklar:
            v += (a - v) * YUMUSAK(min(max((t - sn) / 0.16, 0), 1))
        return v

    def bekleme(self, t, sure=4.0):
        ozel = self.m.get("bekleme", {}).get("hareket")
        if ozel:
            return ozel(self, t, sure)
        f = 2 * math.pi * t / sure
        n = math.sin(2 * f)
        silk = max(0, math.sin(math.pi * min(max((t - 2.45) / 0.75, 0), 1))) * math.sin(2 * math.pi * 6 * t)
        kabar = max(0, math.sin(math.pi * min(max((t - 2.3) / 1.1, 0), 1)))
        bak = self.bakis(t, (0.5, 20), (1.6, -26), (2.9, 8), (3.5, 0)) * self.m.get("bakin", 1.0)
        yat = self.bakis(t, (0.9, 10), (1.9, -8), (3.1, 0))
        fark = {}
        if len(self.boyunlar) > 1:
            for i, ad in enumerate(self.boyunlar):
                b = self.bakis(t, (0.4 + 0.45 * i, 18), (1.5 + 0.35 * i, -20), (2.8 + 0.3 * i, 0))
                fark[ad] = ((5 * math.sin(f + 2 * i), 0, 0.4 * b), (4 * math.sin(f + 1 + 2 * i), 0, b))
            bak = yat = 0
        k = self.m.get("kabar", 1.0)
        w = {}
        for c in self.ciftler:
            faz = 0.0 if c == "kanat" else 0.6
            nn = math.sin(2 * f - faz)
            w[c] = tuple(self.dinlen(c) + np.array((4, 5, 6)) * nn + k * (kabar * np.array((12, 14, 16)) + silk * np.array((3, 7, 9))))
        a = self.m.get("agir", 1.0)
        p = self.P(govde=(0.012 * math.sin(f), 0.028 * a * math.sin(f), -0.02 + 0.012 * n), egim=(1.2 * n, 1.8 * a * math.sin(f), 1.6 * math.sin(f)),
                   gogus=(2 * n, -1.6 * a * math.sin(f), 0), boyun=(3 * n, 0, 0.35 * bak), kafa=(4 * math.sin(f + 1), yat, 0.75 * bak),
                   kuyruk=(3 * n, 0, 10 * math.sin(f - 0.8)), geri=(3 * n, 0, 0), baslar=fark, **w)
        self.dalga(p, t, sure)
        return p

    def kosu(self, t, sure=0.72):
        """Alçaktan kanat çırparak uçar: iniş açık ve güçlü, kalkışta bilek kırık; ayaklar geride, baş hedefe kilitli."""
        f = 2 * math.pi * t / sure
        f += 0.45 * math.sin(f)

        def cirp(faz):
            c, s = math.cos(f - faz), math.sin(f - faz)
            return (12 + 40 * c, 6 + 44 * c - 16 * s, -4 + 46 * c - 34 * s)
        c, s = math.cos(f), math.sin(f)
        eg = self.m.get("ucus_egim", -24)
        b = -eg * 0.45
        ay = (-0.3 * self.boy, 0, 0.12 * self.boy, 55, 0, 1)
        p = self.P(govde=(0.02 * s, 0, 0.5 * self.boy - 0.08 * c), egim=(eg + 4 * s, 0, 0), gogus=(-3 + 3 * s, 0, 0), boyun=(b - 3 * s, 0, 0),
                   kafa=(b - 3 * s, 0, 0), kuyruk=(-10 + 6 * s, 0, 0), kanat=cirp(0), kanatb=cirp(1.1), geri=(6 + 8 * s, 0, 6 * s), burk=-8 * c,
                   ayak=dict(L=ay, R=(ay[0] - 0.05, 0, ay[2] - 0.02, 62, 0, 1)))
        self.dalga(p, t, sure, 0.8)
        return p

    # ---------------------------------------------------------------- tek seferlikler

    def darbe(self):
        P, h = self.P, self.boy
        d = self.dinlen()
        w = lambda *a: tuple(d + np.array(a))  # noqa: E731
        return [
            (0, P(), YUMUSAK),
            (0.07, P(govde=(-0.1 * h, 0.02, -0.03), egim=(8, 0, 9), gogus=(10, 4, 8), boyun=(20, 0, 10), kafa=(-20, 0, -8), kuyruk=(6, 0, -8),
                     kanat=w(18, 22, 26), kanatR=w(8, 10, 14), geri=(-8, 0, 0)), CIK),
            (0.2, P(govde=(-0.22 * h, 0.03, -0.06), egim=(12, 0, 11), gogus=(9, 5, 10), boyun=(-26, 0, 12), kafa=(18, 0, 4), kuyruk=(12, 0, -12),
                    kanat=w(30, 34, 38), kanatR=w(18, 20, 22), ayak=dict(L=(0, 0, 0), R=(-0.2 * h, 0, 0.12 * h, 25))), CIK),
            (0.34, P(govde=(-0.22 * h, 0, -0.15 * h), egim=(2, 0, 6), gogus=(3, 2, 4), boyun=(-8, 0, 4), kafa=(4, 0, -8), kuyruk=(-10, 0, 6),
                     kanat=w(10, 4, -6), ayak=dict(L=(0, 0, 0), R=(-0.32 * h, 0, 0))), DAL),
            (0.58, P(govde=(-0.09 * h, 0, -0.12 * h), egim=(-6, 0, 0), gogus=(-4, 0, 0), boyun=(8, 0, 0), kafa=(6, 0, 0), kuyruk=(-8, 0, 4),
                     kanat=w(16, 18, 20), ayak=dict(L=(0, 0, 0), R=(-0.32 * h, 0, 0))), YUMUSAK),
            (0.78, P(govde=(-0.02, 0, -0.06 * h), egim=(-2, 0, 0), kanat=w(4, 4, 4), ayak=dict(L=(0, 0, 0), R=(-0.15 * h, 0, 0.1 * h, 18))), YUMUSAK),
            (1.0, P(), YUMUSAK),
        ]

    def olum_yan(self):
        """Sendeler, son kez doğrulup kanat açar, dizleri çözülürken kanatlarını toplar, yanına devrilir; baş en son yere değer."""
        P, h, s = self.P, self.boy, self.s
        z = -self.boy + self.m.get("yan_en", 0.24)
        b = self.m.get("yan_boyun", 40) * s     # boynun yere eğilmesi
        by = self.m.get("boyun_yat", -14)
        d = self.dinlen()
        kap = tuple(self.m.get("kapali", KAPALI))
        w = lambda *a: tuple(d + np.array(a))  # noqa: E731
        ge = self.m.get("kapali_geri", (10, 0, 0))

        def yan(a, zz, bb, g=0.0):
            u = (0.04 * h, -0.3 * s * h, 0.2 * h - 0.06 * g, 45, 0, 1)
            al = (-0.08 * h, 0.05 * s * h, 0.1 * h, 45, 0, 1)
            return P(govde=(0, -s * 0.1 * h, zz), egim=(-4, a * s, 5 * s), gogus=(-4, 0, 3 * s), boyun=(by, 0, -bb), kafa=(by * 0.5, 0, -0.35 * bb),
                     kuyruk=(-4, 0, -14 * s), kanat=kap, geri=ge, burk=self.m.get("kapali_burk", (40, 40)), ayak=dict(L=u, R=al) if s > 0 else dict(R=u, L=al))
        ad = dict(L=(-0.2 * h, 0.05, 0), R=(0, 0, 0))
        return [
            (0, P(), YUMUSAK),
            (0.1, P(govde=(-0.1 * h, 0, -0.03), egim=(8, 0, 7), gogus=(10, 3, 6), boyun=(18, 0, 6), kafa=(-16, 0, -6), kuyruk=(10, 0, 0), kanat=w(18, 22, 24)), CIK),
            (0.42, P(govde=(-0.16 * h, 0.07, -0.13 * h), egim=(3, -9, 8), gogus=(3, -7, 6), boyun=(-18, 0, -12), kafa=(-8, -8, 4), kuyruk=(8, 0, -8),
                     kanat=w(-10, -14, -18), kanatR=w(20, 22, 22), ayak=ad), YUMUSAK),
            (0.84, P(govde=(-0.08 * h, 0.02, -0.03), egim=(9, 0, 0), gogus=(10, 0, 0), boyun=(16, 0, 0), kafa=(24, 0, 0), kuyruk=(12, 0, 6), kanat=GERIN, ayak=ad), CIK),
            (1.0, P(govde=(-0.08 * h, 0.02, -0.03), egim=(10, 0, 0), gogus=(11, 0, 0), boyun=(18, 0, 0), kafa=(27, 0, 0), kuyruk=(12, 0, 6), kanat=(42, 30, 16), ayak=ad), YUMUSAK),
            (1.34, P(govde=(-0.02, 0.04 * s, -0.32 * h), egim=(-3, 15 * s, 2), gogus=(-3, 6 * s, 0), boyun=(-8, 0, 12 * s), kafa=(8, 0, 0), kuyruk=(-6, 0, -6),
                     kanat=tuple(0.55 * np.array(kap) + 0.45 * np.array(GERIN)), geri=ge, ayak=ad), YUMUSAK),
            (1.62, yan(80, z, -0.4 * b), DAL),
            (1.73, yan(74, z + 0.03, 0.5 * b, 0.3), CIK),
            (1.88, yan(82, z, b, 0.8), DAL),
            (1.98, yan(80, z + 0.01, 0.8 * b, 0.8), CIK),
            (2.14, yan(82, z, b, 1), DAL),
            (2.6, None, YUMUSAK),
        ], 2.6, 1.55
