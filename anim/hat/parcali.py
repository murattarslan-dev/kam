"""Parçalı hat: eklemleri elle işaretlenmiş iskelet (her baş, kanat bölümü ve kuyruk dalı ayrı kemik),
yumuşatılmış ağırlıklar, 24 fps hareketler. İki çıktı verir:

  kareler: python3 parcali.py kare  --glb MODEL --out KLASOR [--yon 45|225] [--boyut 512] [--adim 2]
  model:   python3 parcali.py model --glb MODEL --out DOSYA.glb [--ucgen 12000] [--doku 1024]

Deneme: Semruk 2. kademe. Eklem yerleri EKLEM'de, model +X'e bakarken, hat.normallestir birimiyle.
"""
import argparse
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hat  # noqa: E402

FPS = 24
HAREKET = {"bekleme": (72, True), "saldiri": (40, False), "darbe": (20, False), "olum": (48, False)}
VURUS = 20  # saldırıda ateşin çıktığı kare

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
    kanat = (ay > 0.33) & (x > 0.4) & ((z > 0.62) | (ay > 0.72))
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
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


# ---------------------------------------------------------------- hareketler
# Açılar derece: (eğ: + burun yukarı, kaldır: + kanadı/yanı yukarı, çevir: + sola/+Y'ye bakış)

def ikili(d, ad, eg=0, kaldir=0, cevir=0):
    d[ad + "_L"] = (eg, kaldir, cevir)
    d[ad + "_R"] = (eg, -kaldir, -cevir)


def kanat(d, kalk, ac, tuy, one=0):
    """kalk: omuzdan kaldırma, ac: bilekten açılma, tuy: uç tüylerin savrulması, one: öne çekme."""
    ikili(d, "kanat1", kaldir=kalk * 0.6, cevir=one * 0.6)
    ikili(d, "kanat2", kaldir=kalk * 0.4, cevir=one * 0.4)
    ikili(d, "kanat3", kaldir=ac)
    ikili(d, "kanat4", kaldir=tuy)


def boyun(d, t, eg=0, cevir=0, yat=0, kafa=(0, 0, 0)):
    for i in (1, 2, 3):
        d[f"boyun{i}_{t}"] = (eg / 3, yat / 3, cevir / 3)
    d[f"kafa_{t}"] = kafa


def kuyruk(d, faz, yan, dik=0, ac=0):
    """Dalga kökten uca gecikerek ilerler; ac: yan tüyleri yelpaze gibi açar."""
    for i in range(1, 5):
        d[f"kuyruk{i}"] = (dik * (0.5 if i == 1 else 0.2), 0, yan * (0.35 + 0.25 * i) * math.sin(faz - 0.75 * i))
    for t, s in (("L", 1), ("R", -1)):
        for i in (1, 2):
            d[f"tuy{i}_{t}"] = (dik * 0.2, 0, 0.8 * yan * math.sin(faz - 1.5 - 0.7 * i) - s * ac)


def karisim(anahtar, k):
    """Anahtar pozlar arasında yumuşak geçiş; eksik kemik 0'dır."""
    for (k0, a, ka), (k1, b, kb) in zip(anahtar, anahtar[1:]):
        if k <= k1:
            break
    u = min(max((k - k0) / (k1 - k0), 0), 1)
    u = u * u * (3 - 2 * u)
    sifir = (0, 0, 0)
    d = {ad: tuple((1 - u) * p + u * q for p, q in zip(a.get(ad, sifir), b.get(ad, sifir))) for ad in {*a, *b}}
    return d, tuple((1 - u) * p + u * q for p, q in zip(ka, kb))


def _poz(fn):
    d = {}
    fn(d)
    return d


def _p_geril(d):
    d["govde"], d["gogus"] = (8, 0, 0), (10, 0, 0)
    kanat(d, 38, 48, 14, one=-18)
    boyun(d, "L", eg=14, cevir=-10, kafa=(-14, 0, -40))
    boyun(d, "R", eg=10, cevir=10, kafa=(-14, 0, 28))
    kuyruk(d, 0, 0, dik=-16, ac=-6)
    ikili(d, "bacak1", eg=-10)
    ikili(d, "bacak2", eg=14)


def _p_vur(d):
    d["govde"], d["gogus"] = (-6, 0, 0), (-7, 0, 0)
    kanat(d, 14, 46, 10, one=-12)
    boyun(d, "L", eg=-22, cevir=-14, kafa=(42, 0, -52))
    boyun(d, "R", eg=-12, cevir=12, kafa=(32, 0, 30))
    kuyruk(d, 0, 0, dik=6, ac=12)
    ikili(d, "bacak1", eg=9)
    ikili(d, "bacak2", eg=-10)


def _p_vur2(d):
    _p_vur(d)
    kanat(d, 2, 34, -10, one=-6)
    boyun(d, "L", eg=-12, cevir=-12, kafa=(32, 0, -50))
    boyun(d, "R", eg=-24, cevir=14, kafa=(44, 0, 30))


def _p_darbe(d):
    d["govde"], d["gogus"] = (9, 4, 6), (10, 4, 8)
    kanat(d, 26, 34, -12, one=-14)
    boyun(d, "L", eg=26, yat=12, cevir=14, kafa=(18, 10, 12))
    boyun(d, "R", eg=14, yat=-10, cevir=-10, kafa=(26, -8, -16))
    kuyruk(d, 0, 0, dik=16, ac=10)


def _p_sendele(d):
    d["govde"], d["gogus"] = (6, 0, 0), (8, 0, 0)
    kanat(d, 34, 44, 10)
    boyun(d, "L", eg=24, yat=-14, kafa=(20, 0, 10))
    boyun(d, "R", eg=10, yat=12, kafa=(10, 0, -10))


def _p_cok(d):
    d["kalca"], d["govde"], d["gogus"] = (-10, 0, 0), (-12, 0, 0), (-12, 0, 0)
    kanat(d, -8, 30, 20, one=10)
    boyun(d, "L", eg=-20, yat=-10, kafa=(-14, 0, 0))
    boyun(d, "R", eg=10, yat=10, kafa=(6, 0, 0))
    ikili(d, "bacak1", eg=62)
    ikili(d, "bacak2", eg=-100)
    ikili(d, "ayak", eg=40)
    kuyruk(d, 0, 0, dik=10, ac=-4)


def _p_yat(d):
    d["kalca"], d["govde"], d["gogus"] = (-26, 0, 0), (-16, 0, 0), (-12, 0, 0)
    kanat(d, -18, 62, 24, one=6)
    boyun(d, "L", eg=-52, yat=-16, cevir=16, kafa=(-6, 0, 16))
    boyun(d, "R", eg=-50, yat=16, cevir=-20, kafa=(-4, 0, -18))
    ikili(d, "bacak1", eg=84)
    ikili(d, "bacak2", eg=-120)
    ikili(d, "ayak", eg=40)
    kuyruk(d, 0, 0, dik=24, ac=8)


SALDIRI = [(1, {}, (0, 0)), (13, _poz(_p_geril), (-0.1, 0.05)), (17, _poz(_p_geril), (-0.11, 0.05)),
           (21, _poz(_p_vur), (0.14, -0.02)), (28, _poz(_p_vur2), (0.12, -0.02)), (40, {}, (0, 0))]
DARBE = [(1, {}, (0, 0)), (5, _poz(_p_darbe), (-0.17, 0.02)), (10, _poz(_p_darbe), (-0.12, 0)), (20, {}, (0, 0))]
OLUM = [(1, {}, (0, 0)), (10, _poz(_p_sendele), (-0.08, 0)), (24, _poz(_p_cok), (-0.02, -0.4)),
        (38, _poz(_p_yat), (0.02, -0.56)), (48, _poz(_p_yat), (0.02, -0.56))]


def hareket(ad, k, n):
    """Kare k'daki (kemik açıları, kök kayması)."""
    f = 2 * math.pi * (k - 1) / n
    s = math.sin
    if ad == "bekleme":  # üç kanat çırpışı değil: ağır nefes, başlar ayrı ayrı etrafı kollar, kuyruk dalgalanır
        d = {"govde": (1.5 * s(2 * f), 0, 1.5 * s(f)), "gogus": (2 * s(2 * f), 0, 2 * s(f))}
        kanat(d, 6 + 9 * s(2 * f), 10 + 12 * s(2 * f - 0.7), 9 * s(2 * f - 1.5), one=3 * s(f))
        boyun(d, "L", eg=5 * s(f + 0.5), cevir=-14 + 16 * s(f), yat=5 * s(f + 1),
              kafa=(5 * s(2 * f), 0, -10 + 16 * s(f - 0.5)))
        boyun(d, "R", eg=6 * s(f + 2.6), cevir=10 + 14 * s(f + 2.2), yat=5 * s(f + 3),
              kafa=(6 * s(2 * f + 1.4), 0, 8 + 18 * s(f + 1.7)))
        kuyruk(d, f, 11, dik=-4 + 3 * s(f - 1), ac=4 * s(2 * f - 1))
        return d, (0, 0.012 * (s(2 * f) - 1))
    d, kok = karisim({"saldiri": SALDIRI, "darbe": DARBE, "olum": OLUM}[ad], k)
    if ad != "olum" or k < 40:  # kuyruk ve uç tüyler hareketin ardından sallanır
        g = math.sin(math.pi * (k - 1) / (n - 1)) if ad != "olum" else max(0, 1 - k / 40)
        ek = {}
        kuyruk(ek, 2 * f, 14 * g, ac=0)
        for b, v in ek.items():
            d[b] = tuple(p + q for p, q in zip(d.get(b, (0, 0, 0)), v))
    return d, kok


def yaz(arm, ad):
    n, _ = HAREKET[ad]
    arm.animation_data_create()
    act = bpy.data.actions.new(ad)
    act.use_fake_user = True
    arm.animation_data.action = act
    dongu = HAREKET[ad][1]
    onceki = {}
    for k in range(1, n + 1 + dongu):
        d, kok = hareket(ad, k, n)
        for pb in arm.pose.bones:
            pb.rotation_mode = "QUATERNION"
            eg, kal, cev = d.get(pb.name, (0, 0, 0))
            ters = pb.bone.matrix_local.to_3x3().inverted()
            qc, qk, qe = (Quaternion(ters @ Vector(e), math.radians(v))
                          for e, v in (((0, 0, 1), cev), ((1, 0, 0), kal), ((0, -1, 0), eg)))
            # gagalar yana baktığı için kafa önce öne çevrilir, sonra eğilir
            q = qe @ qk @ qc if pb.name.startswith("kafa") else qc @ qk @ qe
            if pb.name in onceki:
                q.make_compatible(onceki[pb.name])
            onceki[pb.name] = q
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=k)
        kp = arm.pose.bones["kok"]
        kp.location = kp.bone.matrix_local.to_3x3().inverted() @ Vector((kok[0], 0, kok[1]))
        kp.keyframe_insert("location", frame=k)
    return act


# ---------------------------------------------------------------- görünüm

def doku_isle(img):
    """Koyu dokuyu açar, kontrastı artırır; kor çatlaklarını ve turuncu tüyleri parlatır."""
    w, h = img.size
    a = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(a)
    a = a.reshape(-1, 4)
    c = a[:, :3]
    c = np.clip(c, 0, 1) * np.array([1.06, 0.93, 0.95], np.float32)
    isik = c @ np.array([0.3, 0.59, 0.11], np.float32)
    c = isik[:, None] + (c - isik[:, None]) * 1.18
    kor = np.clip((a[:, 0] - a[:, 2] - 0.42) / 0.25, 0, 1) * np.clip((a[:, 1] - 0.22) / 0.2, 0, 1)
    c = c * (1 + 0.55 * kor[:, None]) + kor[:, None] * np.array([0.12, 0.07, 0.0], np.float32)
    a[:, :3] = np.clip(c, 0, 1)
    img.pixels.foreach_set(a.ravel())
    img.update()
    img.pack()


def malzeme(model):
    """Yumuşak geçişli boyalı ışık + arkadan sıcak kenar ışığı (eski sert üç basamaklı gölgenin yerine)."""
    for slot in model.material_slots:
        nt = slot.material.node_tree
        N, L = nt.nodes, nt.links
        bsdf = next(x for x in N if x.type == "BSDF_PRINCIPLED")
        doku = bsdf.inputs["Base Color"].links[0].from_socket
        out = next(x for x in N if x.type == "OUTPUT_MATERIAL")
        geo = N.new("ShaderNodeNewGeometry")

        def nokta(yon):
            v = N.new("ShaderNodeVectorMath")
            v.operation = "DOT_PRODUCT"
            v.inputs[1].default_value = Vector(yon).normalized()
            L.new(geo.outputs["Normal"], v.inputs[0])
            return v.outputs["Value"]

        def rampa(kaynak, *renkler):
            m = N.new("ShaderNodeMapRange")
            m.inputs["From Min"].default_value = -1
            L.new(kaynak, m.inputs["Value"])
            r = N.new("ShaderNodeValToRGB")
            e = r.color_ramp.elements
            while len(e) < len(renkler):
                e.new(0.5)
            for el, (p, c) in zip(e, renkler):
                el.position, el.color = p, (*c, 1)
            L.new(m.outputs["Result"], r.inputs["Fac"])
            return r.outputs["Color"]

        def karis(tur, a, b, f=1.0):
            m = N.new("ShaderNodeMix")
            m.data_type, m.blend_type = "RGBA", tur
            m.inputs["Factor"].default_value = f
            L.new(a, m.inputs[6])
            L.new(b, m.inputs[7])
            return m.outputs[2]

        ana = rampa(nokta((-0.45, -0.5, 0.75)), (0.1, (0.34, 0.27, 0.36)), (0.45, (0.7, 0.62, 0.62)),
                    (0.72, (1.12, 1.03, 0.95)), (1.0, (1.45, 1.32, 1.15)))
        kenar = rampa(nokta((0.6, 0.75, 0.35)), (0.72, (0, 0, 0)), (0.98, (0.5, 0.24, 0.08)))
        renk = karis("ADD", karis("MULTIPLY", doku, ana), karis("MULTIPLY", kenar, doku))
        ao = N.new("ShaderNodeAmbientOcclusion")
        ao.inputs["Distance"].default_value = 0.25
        ao.samples = 4
        us = N.new("ShaderNodeMapRange")
        us.inputs["To Min"].default_value = 0.45
        L.new(ao.outputs["AO"], us.inputs["Value"])
        em = N.new("ShaderNodeEmission")
        L.new(renk, em.inputs["Color"])
        L.new(us.outputs["Result"], em.inputs["Strength"])
        L.new(em.outputs["Emission"], out.inputs["Surface"])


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
    return o, yeni


def hazirla(glb, ucgen=None, doku=1024):
    hat.sahneyi_temizle()
    model = hat.glb_yukle(glb, "90")
    hat.normallestir(model, "kanatli")
    for p in model.data.polygons:
        p.use_smooth = True
    img = next(x for s in model.material_slots for n in s.material.node_tree.nodes if n.type == "BSDF_PRINCIPLED"
               for x in [n.inputs["Base Color"].links[0].from_node.image])
    doku_isle(img)
    if ucgen:
        model, img = sadelestir(model, ucgen, doku)
    arm = iskelet()
    agirlik(model, arm)
    return model, arm, img


def kareler(a):
    from bpy_extras.object_utils import world_to_camera_view as kgor
    model, arm, _ = hazirla(a.glb)
    malzeme(model)
    arm.rotation_euler[2] = math.radians(a.yon)
    hat.kamera_ve_render(a.boyut, "capraz")
    sc = bpy.context.scene
    sc.camera.data.ortho_scale = a.olcek
    sc.cycles.samples = 24
    bpy.context.view_layer.update()

    def piksel(v):
        z = kgor(sc, sc.camera, v)
        return [round(z.x * a.boyut, 1), round((1 - z.y) * a.boyut, 1)]

    meta = {"boyut": a.boyut, "fps": FPS // a.adim, "olcek": a.olcek, "zemin_noktasi": piksel(Vector((0, 0, 0))), "hareketler": {}}
    for ad, (n, dongu) in HAREKET.items():
        if a.yalniz and ad not in a.yalniz.split(","):
            continue
        yaz(arm, ad)
        os.makedirs(f"{a.out}/{ad}", exist_ok=True)
        ks = list(range(1, n + 1, a.adim))
        for i, k in enumerate(ks, 1):
            if a.secim and i not in a.secim:
                continue
            sc.frame_set(k)
            sc.render.filepath = os.path.abspath(f"{a.out}/{ad}/{i:03d}.png")
            bpy.ops.render.render(write_still=True)
        h = meta["hareketler"][ad] = {"kare": len(ks), "dongu": dongu}
        if ad == "saldiri":
            sc.frame_set(VURUS)
            bpy.context.view_layer.update()
            h["vurus_karesi"] = (VURUS - 1) // a.adim + 1
            h["agiz_noktasi"] = piksel(arm.matrix_world @ arm.pose.bones["kafa_L"].tail)
    json.dump(meta, open(f"{a.out}/meta.json", "w"), indent=1)


def model_yaz(a):
    model, arm, img = hazirla(a.glb, a.ucgen, a.doku)
    for s in model.material_slots:
        nt = s.material.node_tree
        b = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED")
        for ad in ("Metallic", "Roughness"):
            for l in list(b.inputs[ad].links):
                nt.links.remove(l)
        b.inputs["Metallic"].default_value = 0
        b.inputs["Roughness"].default_value = 1
    for ad in HAREKET:
        act = yaz(arm, ad)
        iz = arm.animation_data.nla_tracks.new()
        iz.name = ad
        iz.strips.new(ad, 1, act)
        arm.animation_data.action = None
    sc = bpy.context.scene
    sc.render.fps = FPS
    bpy.ops.export_scene.gltf(filepath=a.out, export_animation_mode="NLA_TRACKS", export_image_format="WEBP",
                              export_image_quality=82, export_optimize_animation_size=True, export_tangents=False)
    print("model:", len(model.data.polygons), "üçgen", os.path.getsize(a.out) // 1024, "KB")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("is_", choices=["kare", "model"])
    p.add_argument("--glb", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--yon", type=float, default=45)
    p.add_argument("--boyut", type=int, default=700)
    p.add_argument("--olcek", type=float, default=5.2, help="kameranın gördüğü en (birim); bugünkü kareler 3.8, kanat açılınca sığmıyor")
    p.add_argument("--adim", type=int, default=2, help="1: 24 fps, 2: 12 fps")
    p.add_argument("--yalniz")
    p.add_argument("--secim", type=lambda s: [int(x) for x in s.split(",")], help="yalnız bu sıradaki kareler (deneme)")
    p.add_argument("--ucgen", type=int, default=12000)
    p.add_argument("--doku", type=int, default=1024)
    a = p.parse_args()
    (kareler if a.is_ == "kare" else model_yaz)(a)
