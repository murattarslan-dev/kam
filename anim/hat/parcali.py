"""Gerçek 3D hat: TRELLIS modeli -> iç kabuğu atılmış, seyreltilmiş, yeniden dokulanmış, iskeletli ve
hareketli tek GLB. Oyun modeli doğrudan çizer; kare üretilmez.

  python3 parcali.py --glb MODEL.glb --out DOSYA.glb [--ucgen 14000] [--doku 1024] [--ara sade.blend]

--ara: seyreltilmiş modeli saklar; varsa oradan başlar (hareket üstünde çalışırken 40 sn kazandırır).

Hareket üç katmandan oluşur:
  1. anahtar pozlar (POZ), her birinin kendi hız eğrisi var: hazırlık yavaş, vuruş hızlı, iniş sert
  2. ayaklar yere basar: gövde oynarken bacakları ters kinematik çözer
  3. boyun, kanat ucu ve kuyruk yaylıdır (YAY): gövdeyi geriden izler, savrulur, sonra oturur
Deneme: Semruk 2. kademe. Eklem yerleri EKLEM'de, model +X'e bakarken, hat.normallestir birimiyle.
"""
import argparse
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hat  # noqa: E402

FPS = 30
ALT = 8  # yay hesabında kare başına alt adım

# ad: (baş, uç, ebeveyn). _L ekli olanlar +Y tarafı; _R aynadan üretilir (boyun/kafa hariç).
EKLEM = {
    "kok": ((0.6, 0, 0), (0.6, 0, 0.2), None),
    "kalca": ((0.5, 0, 0.7), (0.55, 0, 0.95), "kok"),
    "govde": ((0.55, 0, 0.95), (0.62, 0, 1.2), "kalca"),
    "gogus": ((0.62, 0, 1.2), (0.68, 0, 1.4), "govde"),
    "boyun1_L": ((0.68, 0.16, 1.36), (0.7, 0.18, 1.55), "gogus"),
    "boyun2_L": ((0.7, 0.18, 1.55), (0.73, 0.18, 1.75), "boyun1_L"),
    "boyun3_L": ((0.73, 0.18, 1.75), (0.77, 0.22, 1.92), "boyun2_L"),
    "kafa_L": ((0.77, 0.22, 1.92), (0.88, 0.54, 1.85), "boyun3_L"),
    "boyun1_R": ((0.68, -0.16, 1.36), (0.7, -0.17, 1.52), "gogus"),
    "boyun2_R": ((0.7, -0.17, 1.52), (0.73, -0.17, 1.68), "boyun1_R"),
    "boyun3_R": ((0.73, -0.17, 1.68), (0.77, -0.2, 1.83), "boyun2_R"),
    "kafa_R": ((0.77, -0.2, 1.83), (0.95, -0.39, 1.76), "boyun3_R"),
    "kanat1_L": ((0.62, 0.3, 1.27), (0.66, 0.48, 1.4), "gogus"),
    "kanat2_L": ((0.66, 0.48, 1.4), (0.76, 0.74, 1.62), "kanat1_L"),
    "kanat3_L": ((0.76, 0.74, 1.62), (0.74, 1.05, 1.1), "kanat2_L"),
    "kanat4_L": ((0.74, 1.05, 1.1), (0.7, 1.08, 0.28), "kanat3_L"),
    "bacak1_L": ((0.58, 0.24, 0.7), (0.64, 0.28, 0.38), "kalca"),
    "bacak2_L": ((0.64, 0.28, 0.38), (0.56, 0.3, 0.1), "bacak1_L"),
    "ayak_L": ((0.56, 0.3, 0.1), (0.85, 0.33, 0.03), "bacak2_L"),
    "kuyruk1": ((0.35, 0, 0.82), (0.05, 0, 0.58), "kalca"),
    "kuyruk2": ((0.05, 0, 0.58), (-0.3, 0, 0.32), "kuyruk1"),
    "kuyruk3": ((-0.3, 0, 0.32), (-0.65, 0, 0.16), "kuyruk2"),
    "kuyruk4": ((-0.65, 0, 0.16), (-1.0, 0, 0.1), "kuyruk3"),
    "tuy1_L": ((-0.1, 0.2, 0.42), (-0.35, 0.42, 0.22), "kuyruk2"),
    "tuy2_L": ((-0.35, 0.42, 0.22), (-0.6, 0.7, 0.15), "tuy1_L"),
}
for _ad in [a for a in EKLEM if a.endswith("_L") and not a.startswith(("boyun", "kafa"))]:
    _b, _u, _e = EKLEM[_ad]
    EKLEM[_ad[:-1] + "R"] = ((_b[0], -_b[1], _b[2]), (_u[0], -_u[1], _u[2]), _e[:-1] + "R" if _e.endswith("_L") else _e)


def bolgeler(P):
    """Her köşenin hangi kemiklerden etkilenebileceği: kanat tüyü bacağa, kuyruk gövdeye bulaşmasın."""
    x, y, z = P.T
    ay = np.abs(y)
    gaga = z > 1.42 + 1.5 * (ay - 0.33)  # yana bakan gagalar kanadın hizasına uzanır
    kanat = (ay > 0.33) & (x > 0.4) & ((z > 0.62) | (ay > 0.72)) & ~(gaga & (ay < 0.62))
    bas = (z > 1.42) & ~kanat
    kuyruk = (x < 0.36) & (z < 0.95) & ~kanat
    bacak = (z < 0.55) & (ay > 0.04) & ~kanat & ~kuyruk
    govde = ~(kanat | bas | kuyruk | bacak)
    sol = y > 0

    def adlar(*on, taraf=None):
        return [a for a in EKLEM if a.startswith(on) and (taraf is None or not a.endswith(("_L", "_R")) or a.endswith(taraf))]

    return [
        (kanat & sol, adlar("kanat", taraf="_L")), (kanat & ~sol, adlar("kanat", taraf="_R")),
        (bas & sol, adlar("boyun", "kafa", taraf="_L")), (bas & ~sol, adlar("boyun", "kafa", taraf="_R")),
        (bacak & sol, adlar("bacak", "ayak", taraf="_L")), (bacak & ~sol, adlar("bacak", "ayak", taraf="_R")),
        (kuyruk & sol, adlar("kuyruk", "tuy", taraf="_L")), (kuyruk & ~sol, adlar("kuyruk", "tuy", taraf="_R")),
        (govde, ["kalca", "govde", "gogus"]),
    ]


def agirlik(model, arm, yayilim=0.055):
    """Bölge içinde kemik uzaklığı, sonra ağ üzerinde yumuşatma: eklemler kırılmadan bükülür."""
    from scipy.sparse import coo_matrix, diags
    n = len(model.data.vertices)
    P = np.empty(n * 3)
    model.data.vertices.foreach_get("co", P)
    P = P.reshape(n, 3)
    adlar = [a for a in EKLEM if a != "kok"]
    W = np.zeros((n, len(adlar)))
    for maske, izin in bolgeler(P):
        p = P[maske]
        if not len(p):
            continue
        for a in izin:
            A, B = np.array(EKLEM[a][0]), np.array(EKLEM[a][1])
            t = np.clip((p - A) @ (B - A) / ((B - A) @ (B - A)), 0, 1)
            W[maske, adlar.index(a)] = 1 / (np.linalg.norm(p - A - t[:, None] * (B - A), axis=1) + 0.01) ** 6
    W /= W.sum(1, keepdims=True)
    m = len(model.data.edges)
    E = np.empty(m * 2, np.int32)
    model.data.edges.foreach_get("vertices", E)
    E = E.reshape(m, 2)
    boy = np.linalg.norm(P[E[:, 0]] - P[E[:, 1]], axis=1).mean()
    tur = int(np.clip((yayilim / boy) ** 2 * 4, 4, 200))
    G = coo_matrix((np.ones(2 * m), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(n, n)).tocsr()
    G = diags(1 / np.maximum(np.asarray(G.sum(1)).ravel(), 1)) @ G
    for _ in range(tur):
        W = 0.5 * W + 0.5 * (G @ W)
    # oyun motorları köşe başına 4 kemik ister
    kes = np.sort(W, axis=1)[:, -4][:, None]
    W[W < kes] = 0
    W /= W.sum(1, keepdims=True)
    for j, a in enumerate(adlar):
        g = model.vertex_groups.new(name=a)
        for i in np.nonzero(W[:, j] > 1e-3)[0]:
            g.add([int(i)], float(W[i, j]), "REPLACE")
    model.parent = arm
    model.modifiers.new("iskelet", "ARMATURE").object = arm
    print(f"ağırlık: {n} köşe, {tur} yumuşatma turu")


def iskelet():
    bpy.ops.object.armature_add(location=(0, 0, 0))
    arm = bpy.context.object
    arm.name = "iskelet"
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    eb.remove(eb[0])
    for a, (b, u, e) in EKLEM.items():
        k = eb.new(a)
        k.head, k.tail = Vector(b), Vector(u)
    for a, (_, _, e) in EKLEM.items():
        if e:
            eb[a].parent = eb[e]
    for t in "LR":  # ayağın basacağı yer; bacak buna uzanır
        k = eb.new(f"hedef_{t}")
        k.head, k.tail = Vector(EKLEM[f"ayak_{t}"][0]), Vector(EKLEM[f"ayak_{t}"][1])
        k.roll = eb[f"ayak_{t}"].roll
        k.use_deform = False
    bpy.ops.object.mode_set(mode="OBJECT")
    for t in "LR":
        ik = arm.pose.bones[f"bacak2_{t}"].constraints.new("IK")
        ik.target, ik.subtarget, ik.chain_count = arm, f"hedef_{t}", 2
        d = arm.pose.bones[f"ayak_{t}"].constraints.new("COPY_ROTATION")
        d.target, d.subtarget = arm, f"hedef_{t}"
    return arm


# ---------------------------------------------------------------- hareketler
# Kemik açıları derece: (eğ: + burun yukarı / kuyruk aşağı, kaldır: + kanat yukarı, çevir: + sola)
# "govde": gövdenin (ileri, sola, yukarı) kayması; "hedef_*": ayağın kayması ve ayak ucu eğimi.

# (frekans Hz, sönüm): düşük frekans geride kalır, düşük sönüm sallanır
YAY = {"govde": (0, 0), "hedef": (0, 0), "kalca": (0, 0), "gogus": (9, 0.8), "boyun1": (6, 0.7), "boyun2": (5, 0.6),
       "boyun3": (4.4, 0.55), "kafa": (6, 0.65), "kanat1": (8, 0.8), "kanat2": (6, 0.65), "kanat3": (4.2, 0.5),
       "kanat4": (3.0, 0.38), "kuyruk1": (3.4, 0.5), "kuyruk2": (2.6, 0.42), "kuyruk3": (2.1, 0.38), "kuyruk4": (1.8, 0.34),
       "tuy1": (2.4, 0.38), "tuy2": (1.9, 0.32)}
# gövde yukarı hızlanınca uçlar aşağıda kalır: (hangi açı, birim/sn² başına derece)
ATALET = {"kanat3": (1, -0.35), "kanat4": (1, -0.7), "kuyruk2": (0, 0.08), "kuyruk3": (0, 0.14), "kuyruk4": (0, 0.2)}


def P(govde=(0, 0, -0.05), kalca=(0, 0, 0), gogus=(0, 0, 0), kanat=(-12, 8, 0, 26), kanatR=None,
      boyunL=(0, -10, 0), kafaL=(0, 0, -14), boyunR=(0, 8, 0), kafaR=(0, 0, 8), kuyruk=(0, 0, 0),
      ayakL=(0.05, 0, 0, 0), ayakR=(-0.06, 0, 0, 0)):
    """Varsayılanlar duruş pozudur: ağırlık biraz çökük, kanatlar geriye yarı toplu, bir ayak önde.
    kanat: (kaldırma, bilekten açılma, uç tüy, geriye çekme); boyun: (eğ, çevir, yatır); kuyruk: (eğ, çevir, yelpaze)."""
    d = {"govde": govde, "kalca": kalca, "gogus": gogus}
    for t, s, k, b, f, a in (("L", 1, kanat, boyunL, kafaL, ayakL), ("R", -1, kanatR or kanat, boyunR, kafaR, ayakR)):
        d[f"kanat1_{t}"] = (0, s * k[0] * 0.6, s * k[3] * 0.6)
        d[f"kanat2_{t}"] = (0, s * k[0] * 0.4, s * k[3] * 0.4)
        d[f"kanat3_{t}"] = (0, s * k[1], 0)
        d[f"kanat4_{t}"] = (0, s * k[2], 0)
        for i in (1, 2, 3):
            d[f"boyun{i}_{t}"] = (b[0] / 3, b[2] / 3, b[1] / 3)
        d[f"kafa_{t}"] = f
        d[f"hedef_{t}"] = a
        for i in (1, 2):
            d[f"tuy{i}_{t}"] = (0, 0, -s * kuyruk[2])
    for i, p in enumerate((0.4, 0.25, 0.2, 0.15), 1):
        d[f"kuyruk{i}"] = (kuyruk[0] * p, 0, kuyruk[1] * p)
    return d


DUR = P()

# Geçiş eğrileri, bir önceki pozdan buna
YUMUSAK = lambda u: u * u * (3 - 2 * u)            # noqa: E731
CIK = lambda u: 1 - (1 - u) ** 3                    # hızlı başlar, yavaşlayarak durur  # noqa: E731
DAL = lambda u: u ** 2.4                            # yavaş başlar, hızlanarak çarpar   # noqa: E731

# Sıçrayıp püskürme: çök, kanatla yüksel, havada nefes çek, iki kafa art arda püskür, sert in, otur.
VURUS = 0.96  # sn, ilk ateş
VURUS2 = 1.10
SALDIRI = [
    (0, DUR, YUMUSAK),
    (0.34, P(govde=(-0.09, 0, -0.2), kalca=(-7, 0, 0), gogus=(-6, 0, 0), kanat=(34, 26, 8, 20), kuyruk=(-12, 0, -4),
             boyunL=(-10, -14, 0), kafaL=(16, 0, -30), boyunR=(-8, 10, 0), kafaR=(14, 0, 20)), CIK),
    (0.46, P(govde=(-0.11, 0, -0.23), kalca=(-9, 0, 0), gogus=(-6, 0, 0), kanat=(46, 36, 8, 18), kuyruk=(-16, 0, -6),
             boyunL=(-14, -16, 0), kafaL=(20, 0, -36), boyunR=(-12, 12, 0), kafaR=(18, 0, 24)), YUMUSAK),
    (0.64, P(govde=(0.02, 0, 0.36), kalca=(4, 0, 0), gogus=(4, 0, 0), kanat=(-34, 26, -8, 0), kuyruk=(10, 0, -8),
             boyunL=(4, -14, 0), kafaL=(0, 0, -36), boyunR=(4, 12, 0), kafaR=(0, 0, 24),
             ayakL=(-0.02, 0, 0.3, -38), ayakR=(-0.1, 0, 0.26, -42)), DAL),
    (0.84, P(govde=(0.0, 0, 0.5), kalca=(12, 0, 0), gogus=(10, 0, 0), kanat=(44, 52, 14, 10), kuyruk=(20, 0, 10),
             boyunL=(20, -14, 0), kafaL=(6, 0, -44), boyunR=(16, 12, 0), kafaR=(6, 0, 28),
             ayakL=(0.04, 0, 0.46, -20), ayakR=(-0.02, 0, 0.42, -24)), CIK),
    (0.95, P(govde=(0.17, 0, 0.44), kalca=(-9, 0, -5), gogus=(-8, 0, -6), kanat=(4, 46, -4, -4), kuyruk=(-4, 0, 12),
             boyunL=(-30, -22, 0), kafaL=(40, 0, -48), boyunR=(12, 10, 0), kafaR=(4, 0, 28),
             ayakL=(-0.02, 0, 0.42, -30), ayakR=(-0.08, 0, 0.38, -34)), DAL),
    (1.09, P(govde=(0.12, 0, 0.42), kalca=(-7, 0, 6), gogus=(-8, 0, 7), kanat=(-16, 38, -8, -2), kuyruk=(-2, 0, 12),
             boyunL=(10, -14, 0), kafaL=(12, 0, -40), boyunR=(-28, 20, 0), kafaR=(38, 0, 32),
             ayakL=(0, 0, 0.4, -26), ayakR=(-0.06, 0, 0.36, -30)), CIK),
    (1.24, P(govde=(0.02, 0, 0.4), kalca=(6, 0, 0), gogus=(6, 0, 0), kanat=(30, 50, 10, 4), kuyruk=(12, 0, 6),
             boyunL=(8, -12, 0), kafaL=(8, 0, -34), boyunR=(12, 12, 0), kafaR=(8, 0, 24),
             ayakL=(0.08, 0, 0.3, 10), ayakR=(0, 0, 0.27, 8)), YUMUSAK),
    (1.46, P(govde=(0, 0, 0.0), kalca=(4, 0, 0), gogus=(4, 0, 0), kanat=(42, 54, 12, 6), kuyruk=(-6, 0, 4),
             boyunL=(2, -12, 0), kafaL=(4, 0, -26), boyunR=(4, 10, 0), kafaR=(4, 0, 18)), DAL),
    (1.56, P(govde=(0.03, 0, -0.2), kalca=(-9, 0, 0), gogus=(-7, 0, 0), kanat=(-6, 34, 4, 6), kuyruk=(-14, 0, 8),
             boyunL=(-16, -12, 0), kafaL=(14, 0, -26), boyunR=(-14, 10, 0), kafaR=(12, 0, 18)), CIK),
    (1.84, P(govde=(0, 0, -0.02), kalca=(2, 0, 0), gogus=(3, 0, 0), kanat=(-4, 14, 0, 20),
             boyunL=(5, -10, 0), kafaL=(0, 0, -20), boyunR=(4, 8, 0), kafaR=(0, 0, 12)), YUMUSAK),
    (2.2, DUR, YUMUSAK),
]

# Çarpma iki karede olur; gövde geri savrulur, sağ ayak adım atıp tutar, sonra başlar öne, tehditkâr döner.
DARBE = [
    (0, DUR, YUMUSAK),
    (0.07, P(govde=(-0.13, 0.03, -0.03), kalca=(9, 0, 9), gogus=(12, 5, 10), kanat=(30, 34, -10, 0), kanatR=(14, 20, -8, 16),
             boyunL=(-24, -4, 8), kafaL=(-18, 0, -10), boyunR=(-20, 10, 8), kafaR=(-16, 0, 6), kuyruk=(-6, -8, 4)), CIK),
    (0.2, P(govde=(-0.24, 0.04, -0.06), kalca=(14, 0, 12), gogus=(13, 6, 12), kanat=(44, 46, 6, 0), kanatR=(26, 34, 4, 14),
            boyunL=(28, 4, 10), kafaL=(20, 0, 4), boyunR=(24, 4, 12), kafaR=(18, 0, -4), kuyruk=(-14, -14, 8),
            ayakR=(-0.2, 0, 0.09, -20)), CIK),
    (0.32, P(govde=(-0.24, 0, -0.17), kalca=(2, 0, 8), gogus=(4, 2, 6), kanat=(20, 40, 4, 4), kanatR=(14, 32, 4, 10),
             boyunL=(10, 0, 4), kafaL=(4, 0, -10), boyunR=(8, 6, 4), kafaR=(4, 0, 6), kuyruk=(-14, 6, 6),
             ayakR=(-0.34, 0, 0, 0)), DAL),
    (0.56, P(govde=(-0.08, 0, -0.13), kalca=(-8, 0, 0), gogus=(-6, 0, 0), kanat=(24, 36, 8, 8), kuyruk=(-10, 0, 4),
             boyunL=(-16, -16, 0), kafaL=(24, 0, -36), boyunR=(-14, 12, 0), kafaR=(22, 0, 24),
             ayakR=(-0.34, 0, 0, 0)), YUMUSAK),
    (0.74, P(govde=(-0.02, 0, -0.07), kalca=(-3, 0, 0), kanat=(4, 16, 2, 20), kafaL=(6, 0, -26), kafaR=(6, 0, 16),
             ayakR=(-0.18, 0, 0.08, -14)), YUMUSAK),
    (1.0, DUR, YUMUSAK),
]

# Sendeler, son kez doğrulup bağırır, dizleri boşalırken kanatlarını toplar, sağ yanına devrilir (Murat 23 Ara):
# önce gövde, sonra sağ kafa, en son sol kafa yere değer; ikisi de hafifçe sekip kalır.
def yan(donme, z, kafa_l, kafa_r, **ek):
    """Sağ yanına devrilmiş gövde. donme: devrilme açısı, z: gövde yüksekliği, kafa_*: boynun yere eğilmesi."""
    v = dict(govde=(0, 0.12, z), kalca=(-4, donme, 6), gogus=(-4, 0, 4), kanat=(-70, 26, -8, 78), kanatR=(-55, 6, -10, 92),
             boyunL=(-22, -10, kafa_l), kafaL=(-6, 0, -74), boyunR=(-8, 10, kafa_r), kafaR=(-6, 0, 44), kuyruk=(-6, -14, -24),
             ayakL=(0.14, -0.2, 0.2, -30), ayakR=(-0.04, 0.16, 0.06, -40))
    return P(**{**v, **ek})


OLUM = [
    (0, DUR, YUMUSAK),
    (0.1, P(govde=(-0.12, 0, -0.04), kalca=(8, 0, 8), gogus=(12, 4, 8), kanat=(28, 34, -6, 0), kuyruk=(-10, 0, 0),
            boyunL=(-20, -4, 6), kafaL=(-14, 0, -8), boyunR=(-16, 8, 6), kafaR=(-12, 0, 6)), CIK),
    (0.42, P(govde=(-0.18, 0.09, -0.12), kalca=(4, -10, 10), gogus=(4, -8, 8), kanat=(-4, 18, 0, 20), kanatR=(30, 38, 10, 6),
             boyunL=(-8, 6, -18), kafaL=(-10, -8, 6), boyunR=(12, 2, -16), kafaR=(4, -8, 0), kuyruk=(-10, -10, 4),
             ayakL=(-0.2, 0.05, 0, 0)), YUMUSAK),
    (0.84, P(govde=(-0.1, 0.02, -0.04), kalca=(9, 0, 0), gogus=(12, 0, 0), kanat=(34, 42, 10, 12), kuyruk=(-16, 0, 8),
             boyunL=(16, -12, 0), kafaL=(30, 0, -44), boyunR=(12, 12, 0), kafaR=(28, 0, 28),
             ayakL=(-0.2, 0.05, 0, 0)), CIK),
    (1.0, P(govde=(-0.09, 0.02, -0.04), kalca=(10, 0, 0), gogus=(13, 0, 0), kanat=(37, 44, 10, 14), kuyruk=(-16, 0, 8),
            boyunL=(18, -12, 0), kafaL=(34, 0, -44), boyunR=(14, 12, 0), kafaR=(30, 0, 28),
            ayakL=(-0.2, 0.05, 0, 0)), YUMUSAK),
    (1.34, P(govde=(-0.03, 0.06, -0.27), kalca=(-2, 16, 2), gogus=(-2, 6, 0), kanat=(-34, 20, 0, 52), kuyruk=(-10, 0, -8),
             boyunL=(6, -10, -14), kafaL=(10, 0, -50), boyunR=(6, 10, -12), kafaR=(8, 0, 32),
             ayakL=(-0.2, 0.05, 0, 0)), YUMUSAK),
    (1.62, yan(80, -0.28, -14, -20), DAL),                       # gövde çarpar, boyunlar geride
    (1.73, yan(73, -0.25, 24, 36), CIK),                         # gövde seker, sağ kafa vurur
    (1.86, yan(81, -0.29, 76, 26, ayakL=(0.14, -0.2, 0.1, -36)), DAL),   # sol kafa vurur
    (1.96, yan(79, -0.28, 60, 32, ayakL=(0.14, -0.2, 0.12, -36)), CIK),
    (2.12, yan(81, -0.29, 80, 36, ayakL=(0.14, -0.2, 0.08, -40)), DAL),
    (2.7, None, YUMUSAK),
]


def bakis(t, sure, *duraklar):
    """Kuş bakışı: baş bir yere kilitlenir, sonra çok hızlı başka yere döner. duraklar: (sn, açı)."""
    v = duraklar[-1][1]
    for sn, aci in duraklar:
        u = min(max((t - sn) / 0.16, 0), 1)
        v += (aci - v) * YUMUSAK(u)
    return v


def bekleme(t):
    """4 sn döngü: ağırlık bir ayaktan ötekine geçer, nefes, ayrı ayrı bakınan başlar, bir kez silkinen kanatlar."""
    f = 2 * math.pi * t / 4
    nefes = math.sin(2 * f)
    silk = max(0, math.sin(math.pi * min(max((t - 2.45) / 0.75, 0), 1))) * math.sin(2 * math.pi * 6 * t)
    kabar = max(0, math.sin(math.pi * min(max((t - 2.3) / 1.1, 0), 1)))
    L = bakis(t, 4, (0.75, 14), (1.9, -40), (3.35, -14))
    R = bakis(t, 4, (0.35, 26), (1.45, -12), (2.95, 34), (3.6, 8))
    return P(govde=(0.012 * math.sin(f), 0.035 * math.sin(f), -0.05 + 0.014 * nefes),
             kalca=(1.2 * nefes, 2.2 * math.sin(f), 2 * math.sin(f)), gogus=(2.4 * nefes, -2 * math.sin(f), 0),
             kanat=(-12 + 4 * nefes + 22 * kabar + 3 * silk, 8 + 5 * nefes + 12 * kabar + 13 * silk, 0, 26 - 16 * kabar),
             boyunL=(3 * nefes + 5 * math.sin(f), -10 + 0.45 * (L + 14), 3 * math.sin(f)), kafaL=(4 * math.sin(f + 1), 0, L),
             boyunR=(3 * nefes - 6 * math.sin(f + 0.6), 8 + 0.4 * (R - 8), -3 * math.sin(f)), kafaR=(5 * math.sin(f + 2.4), 0, R),
             kuyruk=(3 * nefes, 16 * math.sin(f - 0.8), 3 * math.sin(2 * f - 1)))


def ucus(t):
    """0,8 sn kanat çırpışı: inişte açık ve güçlü, kalkışta bilekten kırık; gövde çırpışla yükselir, başlar sabit kalır."""
    f = 2 * math.pi * t / 0.8
    f += 0.45 * math.sin(f)  # iniş kısa, kalkış uzun
    s, c = math.sin(f), math.cos(f)
    return P(govde=(0.02 * s, 0, 0.5 - 0.075 * c), kalca=(-26 + 4 * s, 0, 0), gogus=(-4 + 3 * s, 0, 0),
             kanat=(10 + 44 * c, 34 + 26 * s, 6 - 10 * c, 4 - 10 * s), kuyruk=(6 + 5 * s, 4 * math.sin(f / 1), -6),
             boyunL=(12 - 3 * s, -18, 0), kafaL=(18 - 4 * s, 0, -46), boyunR=(10 - 3 * s, 14, 0), kafaR=(16 - 4 * s, 0, 28),
             ayakL=(-0.2, 0, 0.62 - 0.05 * c, -62), ayakR=(-0.26, 0, 0.58 - 0.05 * c, -66))


# ad: (süre sn, döngü mü, anahtarlar ya da t -> poz)
HAREKET = {"bekleme": (4.0, True, bekleme), "ucus": (0.8, True, ucus), "saldiri": (2.2, False, SALDIRI),
           "darbe": (1.0, False, DARBE), "olum": (2.7, False, OLUM)}


def ara_poz(anahtar, t):
    """Anahtarlar arasında geçiş. Son pozu None olan hareket bir önceki pozda kalır."""
    for (t0, a, _), (t1, b, egri) in zip(anahtar, anahtar[1:]):
        if t <= t1:
            break
    if b is None:
        return a
    u = egri(min(max((t - t0) / (t1 - t0), 0), 1))
    return {k: tuple(p + (q - p) * u for p, q in zip(a[k], b[k])) for k in a}


def hesapla(ad):
    """Her kare için {kemik: değerler}: hedef pozlar yaylardan geçirilir."""
    sure, dongu, kaynak = HAREKET[ad]
    n = round(sure * FPS)
    poz = kaynak if callable(kaynak) else (lambda t: ara_poz(kaynak, t))
    tur = 3 if dongu else 1  # döngü oturana dek çevrilir, son tur alınır
    dt = 1 / FPS / ALT
    hedef = [poz(i * dt) for i in range(n * ALT + 1)]
    adet = n * ALT
    z = np.array([h["govde"][2] for h in hedef])
    if dongu:
        z = z[:-1]
        ivme = (np.roll(z, -1) - 2 * z + np.roll(z, 1)) / dt ** 2
        ivme = np.convolve(np.r_[ivme, ivme, ivme], np.ones(16) / 16, "same")[adet:2 * adet]
        ivme = np.r_[ivme, ivme[0]]
    else:
        ivme = np.convolve(np.r_[0, z[2:] - 2 * z[1:-1] + z[:-2], 0] / dt ** 2, np.ones(16) / 16, "same")
    ivme = np.clip(ivme, -40, 40)
    cikti = [{} for _ in range(n + 1)]
    for k in hedef[0]:
        kok = k.split("_")[0]
        frek, sonum = YAY[kok]
        H = np.array([h[k] for h in hedef], float)
        if kok in ATALET:
            eksen, kat = ATALET[kok]
            H[:, eksen] += ivme * kat * (-1 if k.endswith("_R") else 1)
        if not frek:
            for i in range(n + 1):
                cikti[i][k] = tuple(H[i * ALT])
            continue
        w = 2 * math.pi * frek
        x, v = H[0].copy(), np.zeros(H.shape[1])
        for tr in range(tur):
            for i in range(adet + 1):
                if tr == tur - 1 and i % ALT == 0:
                    cikti[i // ALT][k] = tuple(x)
                if i < adet:
                    v += (w * w * (H[i] - x) - 2 * sonum * w * v) * dt
                    x += v * dt
    if not dongu:  # son yarım saniyede yaylar tam hedefe oturur, beklemeye geçiş zıplamaz
        s = min(12, n // 3)
        for i in range(n - s, n + 1):
            u = YUMUSAK((i - n + s) / s)
            for k in cikti[i]:
                cikti[i][k] = tuple(p + (q - p) * u for p, q in zip(cikti[i][k], hedef[i * ALT][k]))
    return cikti


def yaz(arm, ad):
    arm.animation_data_create()
    act = bpy.data.actions.new(ad)
    act.use_fake_user = True
    arm.animation_data.action = act
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    onceki = {}
    for i, d in enumerate(hesapla(ad)):
        for a, v in d.items():
            if a == "govde":
                pb = arm.pose.bones["kalca"]
                pb.location = pb.bone.matrix_local.to_3x3().inverted() @ Vector(v)
                pb.keyframe_insert("location", frame=i)
                continue
            pb = arm.pose.bones[a]
            ters = pb.bone.matrix_local.to_3x3().inverted()
            if a.startswith("hedef"):
                pb.location = ters @ Vector(v[:3])
                pb.keyframe_insert("location", frame=i)
                eg, kal, cev = v[3], 0, 0
            else:
                eg, kal, cev = v
            qc, qk, qe = (Quaternion(ters @ Vector(e), math.radians(x))
                          for e, x in (((0, 0, 1), cev), ((1, 0, 0), kal), ((0, -1, 0), eg)))
            # gagalar yana baktığı için kafa önce öne çevrilir, sonra eğilir
            q = qe @ qk @ qc if a.startswith("kafa") else qc @ qk @ qe
            if a in onceki:
                q.make_compatible(onceki[a])
            onceki[a] = q
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=i)
    return act


# ---------------------------------------------------------------- görünüm

def doku_isle(img, kor_var=True):
    """Kontrastı artırır; [kor_var] ise koyu dokuyu ısıtır, kor çatlaklarını ve turuncu tüyleri parlatır."""
    w, h = img.size
    a = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(a)
    a = a.reshape(-1, 4)
    c = a[:, :3]
    c = np.clip(c, 0, 1) * np.array([1.06, 0.93, 0.95] if kor_var else [1, 1, 1], np.float32)
    isik = c @ np.array([0.3, 0.59, 0.11], np.float32)
    c = isik[:, None] + (c - isik[:, None]) * 1.18
    kor = np.clip((a[:, 0] - a[:, 2] - 0.42) / 0.25, 0, 1) * np.clip((a[:, 1] - 0.22) / 0.2, 0, 1)
    if kor_var:
        c = c * (1 + 0.55 * kor[:, None]) + kor[:, None] * np.array([0.12, 0.07, 0.0], np.float32)
    a[:, :3] = np.clip(c, 0, 1)
    img.pixels.foreach_set(a.ravel())
    img.update()
    img.pack()


def ic_yuzleri_sil(o, isin=40):
    """Dışarı hiç ışın kaçıramayan yüz içeridedir."""
    import bmesh
    from mathutils.bvhtree import BVHTree
    bm = bmesh.new()
    bm.from_mesh(o.data)
    agac = BVHTree.FromBMesh(bm)
    alt = math.pi * (3 - math.sqrt(5))
    yonler = []
    for i in range(isin):
        z = 1 - 2 * ((i * 17) % isin + 0.5) / isin
        r = math.sqrt(1 - z * z)
        yonler.append(Vector((r * math.cos(alt * i), r * math.sin(alt * i), z)))
    sil = []
    for f in bm.faces:
        p, n = f.calc_center_median(), f.normal
        for y in yonler:
            if y.dot(n) > 0.05 and agac.ray_cast(p + n * 1e-3, y)[0] is None:
                break
        else:
            sil.append(f)
    print("iç yüz:", len(sil), "/", len(bm.faces))
    bmesh.ops.delete(bm, geom=sil, context="FACES")
    bm.to_mesh(o.data)
    bm.free()


def sadelestir(yuksek, ucgen, boyut):
    """TRELLIS ağının içinde görünmeyen ikinci bir kabuk var; doğrudan seyreltince gövde bozulur.
    Önce iç yüzler atılır, dış kabuk seyreltilir, renk ve kuytu gölgesi yeni dokuya pişirilir."""
    bpy.ops.object.select_all(action="DESELECT")
    yuksek.select_set(True)
    bpy.context.view_layer.objects.active = yuksek
    bpy.ops.object.duplicate()
    o = bpy.context.object
    o.name = "sade"
    ic_yuzleri_sil(o)
    m = o.modifiers.new("sade", "DECIMATE")
    m.ratio = ucgen / len(o.data.polygons)
    bpy.ops.object.modifier_apply(modifier="sade")
    bpy.ops.object.shade_smooth()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.002)
    bpy.ops.object.mode_set(mode="OBJECT")
    yeni = bpy.data.images.new("renk", boyut, boyut)
    mat = bpy.data.materials.new("sade")
    mat.use_nodes = True
    nt = mat.node_tree
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = yeni
    nt.nodes.active = t
    o.data.materials.clear()
    o.data.materials.append(mat)
    for s in yuksek.material_slots:  # renk × kuytu gölgesi, ışıksız
        n, l = s.material.node_tree.nodes, s.material.node_tree.links
        ao = n.new("ShaderNodeAmbientOcclusion")
        ao.inputs["Distance"].default_value = 0.25
        us = n.new("ShaderNodeMapRange")
        us.inputs["To Min"].default_value = 0.45
        l.new(ao.outputs["AO"], us.inputs["Value"])
        em = n.new("ShaderNodeEmission")
        l.new(next(x for x in n if x.type == "BSDF_PRINCIPLED").inputs["Base Color"].links[0].from_socket, em.inputs["Color"])
        l.new(us.outputs["Result"], em.inputs["Strength"])
        l.new(em.outputs["Emission"], next(x for x in n if x.type == "OUTPUT_MATERIAL").inputs["Surface"])
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 8
    yuksek.select_set(True)
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.bake(type="EMIT", use_selected_to_active=True, cage_extrusion=0.03, max_ray_distance=0.08, margin=6)
    nt.links.new(t.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    yeni.pack()
    bpy.data.objects.remove(yuksek)
    return o


def hazirla(glb, ucgen, doku, tur="kanatli", bas="90", kor=True, ada=None):
    """tur/bas: hat.py'deki gövde türü ve başın yönü. kor: kor çatlaklı koyu dokuyu ısıtıp parlatır."""
    hat.sahneyi_temizle()
    model = hat.glb_yukle(glb, bas, ada)
    hat.normallestir(model, tur)
    bsdf = next(n for n in model.material_slots[0].material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    doku_isle(bsdf.inputs["Base Color"].links[0].from_node.image, kor)
    return sadelestir(model, ucgen, doku)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--glb", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--ucgen", type=int, default=14000)
    p.add_argument("--doku", type=int, default=1024)
    p.add_argument("--ara", help="seyreltilmiş modelin saklanacağı .blend")
    a = p.parse_args()
    if a.ara and os.path.exists(a.ara):
        bpy.ops.wm.open_mainfile(filepath=os.path.abspath(a.ara))
        model = bpy.data.objects["sade"]
    else:
        model = hazirla(a.glb, a.ucgen, a.doku)
        if a.ara:
            bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(a.ara))
    b = next(x for x in model.material_slots[0].material.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    b.inputs["Metallic"].default_value = 0
    b.inputs["Roughness"].default_value = 1
    arm = iskelet()
    agirlik(model, arm)
    bpy.context.scene.render.fps = FPS
    for ad in HAREKET:
        act = yaz(arm, ad)
        iz = arm.animation_data.nla_tracks.new()
        iz.name = ad
        iz.strips.new(ad, 0, act)
        iz.mute = True
        arm.animation_data.action = None
    for iz in arm.animation_data.nla_tracks:
        iz.mute = False
    bpy.ops.export_scene.gltf(filepath=a.out, export_animation_mode="NLA_TRACKS", export_image_format="WEBP",
                              export_image_quality=82, export_optimize_animation_size=True, export_tangents=False)
    print("model:", len(model.data.polygons), "üçgen", os.path.getsize(a.out) // 1024, "KB")


if __name__ == "__main__":
    main()
