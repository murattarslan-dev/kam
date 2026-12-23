"""Kam animasyon hattı: GLB model -> dört ayaklı iskelet -> hareketler -> boyalı (cel) render -> kare dizisi.

Ücretsiz: Blender'ın Python modülü (pip install bpy) ile ekransız çalışır, GPU gerekmez.

Kullanım:
  python3 hat.py --out CIKTI_KLASORU [--glb model.glb] [--bas +x|-x|+y|-y] [--boyut 256] [--fps 12]

--glb verilmezse yer tutucu bir kurt modeli kurulur (hattı denemek için).
--bas: modelin başının baktığı yön (TRELLIS çıktısında genelde görsele göre değişir).
Çıktı: her hareket için KARE dizisi (png), yan yana dizilmiş sayfa (sheet.png) ve meta.json.
"""
import argparse
import json
import math
import os
import sys

import bpy
from mathutils import Vector

HAREKETLER = {
    # ad: (kare sayısı, döngü mü)
    "bekleme": (24, True),
    "kosu": (8, True),
    "saldiri": (18, False),
    "darbe": (10, False),
    "olum": (24, False),
}


def argumanlar():
    p = argparse.ArgumentParser()
    p.add_argument("--glb")
    p.add_argument("--out", required=True)
    p.add_argument("--bas", default="oto", help="oto|+x|-x|+y|-y")
    p.add_argument("--boyut", type=int, default=256)
    p.add_argument("--fps", type=int, default=12)
    p.add_argument("--tur", default="dortayak", help="dortayak (Bozkurt) | kanatli (Semruk) | insan (Al Karısı)")
    p.add_argument("--parlak", type=float, default=1.0, help="koyu renkli kahramanlar için parlaklık çarpanı")
    p.add_argument("--aci", default="yan", help="yan | capraz (savaş alanı: yukarıdan, çapraz)")
    p.add_argument("--yon", type=float, default=45, help="capraz açıda kahramanın ekrandaki yönü (derece): 45 sağ üst (bizim taraf), 225 sol alt (rakip)")
    p.add_argument("--yalniz", help="virgülle hareket adları (deneme için)")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def sahneyi_temizle():
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ---------------------------------------------------------------- model

def yer_tutucu_kurt():
    """Basit ama manifold bir kurt: parçalar + voxel remesh."""
    parcalar = []

    def kure(ad, konum, olcek):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, location=konum)
        o = bpy.context.object
        o.scale = olcek
        o.name = ad
        parcalar.append(o)

    def silindir(ad, konum, yaricap, boy, egim=(0, 0, 0)):
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=yaricap, depth=boy, location=konum, rotation=egim)
        o = bpy.context.object
        o.name = ad
        parcalar.append(o)

    kure("govde", (0, 0, 0.75), (0.75, 0.28, 0.3))
    kure("gogus", (0.45, 0, 0.8), (0.35, 0.3, 0.36))
    kure("boyun", (0.75, 0, 1.0), (0.18, 0.16, 0.22))
    kure("kafa", (0.95, 0, 1.15), (0.2, 0.17, 0.17))
    kure("burun", (1.17, 0, 1.08), (0.14, 0.08, 0.07))
    for y in (-0.09, 0.09):
        bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.07, depth=0.18, location=(0.9, y, 1.33))
        parcalar.append(bpy.context.object)
    for x in (0.45, -0.5):
        for y in (-0.15, 0.15):
            silindir("bacak", (x, y, 0.32), 0.07, 0.65)
            kure("pati", (x + 0.04, y, 0.04), (0.1, 0.07, 0.05))
    silindir("kuyruk", (-0.95, 0, 0.75), 0.09, 0.6, egim=(0, math.radians(-60), 0))

    for o in parcalar:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parcalar[0]
    bpy.ops.object.join()
    o = bpy.context.object
    o.name = "model"
    rm = o.modifiers.new("remesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = 0.025
    bpy.ops.object.modifier_apply(modifier="remesh")
    bpy.ops.object.shade_smooth()
    mat = bpy.data.materials.new("kurt")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.42, 0.36, 0.3, 1)
    o.data.materials.append(mat)
    return o


def glb_yukle(yol, bas, ada=None):
    bpy.ops.import_scene.gltf(filepath=yol)
    agler = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in bpy.context.scene.objects:
        o.select_set(False)
    # glTF içindeki boş/iskelet nesnelerinden kurtul, yalnız ağları birleştir
    for o in agler:
        o.select_set(True)
    bpy.context.view_layer.objects.active = agler[0]
    if len(agler) > 1:
        bpy.ops.object.join()
    o = bpy.context.object
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    for x in list(bpy.context.scene.objects):
        if x != o and x.type != "MESH":
            bpy.data.objects.remove(x)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    kopuk_parcalari_sil(o, ada)
    o.rotation_mode = "XYZ"  # glTF içe aktarımı quaternion kullanır
    if bas == "oto":
        donus = otomatik_yon(o)
    else:
        sabit = {"+x": 0, "-x": math.pi, "+y": -math.pi / 2, "-y": math.pi / 2}
        donus = sabit[bas] if bas in sabit else math.radians(float(bas))
    # başı +X'e çevir
    o.rotation_euler[2] += donus
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.name = "model"
    return o


def kopuk_parcalari_sil(o, ada_payi=None):
    """UV dikişlerindeki çift köşeleri birleştir, sonra yalnız en büyük parçayı (gövde) bırak.
    TRELLIS bazen arka plan/aura kalıntısını ayrı parça olarak üretir. ada_payi: gövdenin köşe sayısına oranla
    bundan büyük parçalar da kalır (elden kopuk duran kalkan gibi)."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.verts.ensure_lookup_table()
    gorulen = set()
    adalar = []
    for v in bm.verts:
        if v.index in gorulen:
            continue
        ada, yigin = [], [v]
        gorulen.add(v.index)
        while yigin:
            x = yigin.pop()
            ada.append(x)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in gorulen:
                    gorulen.add(y.index)
                    yigin.append(y)
        adalar.append(ada)
    adalar.sort(key=len, reverse=True)
    sil = [v for a in adalar[1:] if ada_payi is None or len(a) < ada_payi * len(adalar[0]) for v in a]
    bmesh.ops.delete(bm, geom=sil, context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    print(f"kopuk parça: {len(adalar)} ada, {len(sil)} köşe silindi")


def otomatik_yon(o):
    """Baş = en yüksek bölge. Başın gövde merkezine göre yatay yönünü +X'e çevirecek açıyı döndür."""
    vs = [v.co for v in o.data.vertices]
    n = len(vs)
    mx = sum(v.x for v in vs) / n
    my = sum(v.y for v in vs) / n
    zmin = min(v.z for v in vs)
    zmax = max(v.z for v in vs)
    ust = [v for v in vs if v.z > zmin + 0.85 * (zmax - zmin)]
    hx = sum(v.x for v in ust) / len(ust) - mx
    hy = sum(v.y for v in ust) / len(ust) - my
    aci = math.atan2(hy, hx)
    print("otomatik yön (derece):", math.degrees(-aci))
    return -aci


def normallestir(o, tur="dortayak"):
    """Boyu (X) 2 birim yap, zemine otur, X/Y'de ortala."""
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
    mn = Vector((min(v.x for v in bb), min(v.y for v in bb), min(v.z for v in bb)))
    mx = Vector((max(v.x for v in bb), max(v.y for v in bb), max(v.z for v in bb)))
    olcek = 2.0 / max(mx.x - mn.x, 1e-6) if tur == "dortayak" else (2.2 if tur == "kanatli" else 2.0) / max(mx.z - mn.z, 1e-6)
    o.location -= Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
    bpy.ops.object.transform_apply(location=True)
    o.scale = (olcek,) * 3
    bpy.ops.object.transform_apply(scale=True)
    bb = [Vector(c) for c in o.bound_box]
    return (
        Vector((min(v.x for v in bb), min(v.y for v in bb), min(v.z for v in bb))),
        Vector((max(v.x for v in bb), max(v.y for v in bb), max(v.z for v in bb))),
    )


# ---------------------------------------------------------------- iskelet

def agirlik_ver(model, arm, us=4.0, en_fazla=3):
    """TRELLIS ağları kopuk parçalardan oluşur, Blender'ın ısı ağırlığı çözemez.
    Bunun yerine her köşe kemik parçalarına uzaklığıyla (1/d^us) ağırlıklanır, en yakın birkaç kemik kalır."""
    import numpy as np
    kemikler = [b for b in arm.data.bones if b.name != "kok"]
    A = np.array([arm.matrix_world @ b.head_local for b in kemikler])
    B = np.array([arm.matrix_world @ b.tail_local for b in kemikler])
    n = len(model.data.vertices)
    P = np.empty(n * 3)
    model.data.vertices.foreach_get("co", P)
    P = P.reshape(n, 3)
    AB = B - A
    t = np.clip(((P[:, None, :] - A[None]) * AB[None]).sum(-1) / (AB * AB).sum(-1)[None], 0, 1)
    en_yakin = A[None] + t[..., None] * AB[None]
    d = np.linalg.norm(P[:, None, :] - en_yakin, axis=-1) + 1e-3
    w = 1.0 / d ** us
    sira = np.argsort(-w, axis=1)[:, :en_fazla]
    gruplar = [model.vertex_groups.new(name=b.name) for b in kemikler]
    sec = np.take_along_axis(w, sira, 1)
    sec = sec / sec.sum(1, keepdims=True)
    for j, g in enumerate(gruplar):
        maske = sira == j
        satir = np.nonzero(maske.any(1))[0]
        for i in satir:
            g.add([int(i)], float(sec[i][maske[i]][0]), "REPLACE")
    model.parent = arm
    mod = model.modifiers.new("iskelet", "ARMATURE")
    mod.object = arm
    print("ağırlık: kemik uzaklığı")


def ayaklari_bul(model, mn, mx):
    """Zemine yakın köşeleri 4 kümeye ayır: (ön/arka) x (yakın/uzak). Dönüş: {"on_L": (x, y), ...}."""
    import numpy as np
    n = len(model.data.vertices)
    P = np.empty(n * 3)
    model.data.vertices.foreach_get("co", P)
    P = P.reshape(n, 3)
    H = mx.z - mn.z
    alt = P[P[:, 2] < mn.z + 0.1 * H][:, :2]
    xo = np.median(alt[:, 0])
    merkez = []
    for on in (alt[:, 0] >= xo, alt[:, 0] < xo):
        grup = alt[on]
        yo = np.median(grup[:, 1])
        for taraf in (grup[:, 1] >= yo, grup[:, 1] < yo):
            merkez.append(grup[taraf].mean(0))
    merkez = np.array(merkez)
    for _ in range(10):  # k-ortalama ile düzelt
        e = np.argmin(((alt[:, None] - merkez[None]) ** 2).sum(-1), 1)
        merkez = np.array([alt[e == k].mean(0) if (e == k).any() else merkez[k] for k in range(4)])
    sonuc = {}
    on2 = sorted(range(4), key=lambda k: -merkez[k][0])
    for ad, ikili in (("on", on2[:2]), ("arka", on2[2:])):
        ikili = sorted(ikili, key=lambda k: -merkez[k][1])
        sonuc[f"{ad}_L"] = tuple(merkez[ikili[0]])
        sonuc[f"{ad}_R"] = tuple(merkez[ikili[1]])
    print("ayaklar:", {k: (round(v[0], 2), round(v[1], 2)) for k, v in sonuc.items()})
    return sonuc


def iskelet_kur(model, mn, mx):
    L = mx.x - mn.x
    H = mx.z - mn.z
    ayak = ayaklari_bul(model, mn, mx)

    def X(f):
        return mn.x + f * L

    def Z(f):
        return mn.z + f * H

    bpy.ops.object.armature_add(location=(0, 0, 0))
    arm = bpy.context.object
    arm.name = "iskelet"
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    eb.remove(eb[0])

    def kemik(ad, bas, uc, ebeveyn=None, bagli=False):
        b = eb.new(ad)
        b.head = Vector(bas)
        b.tail = Vector(uc)
        if ebeveyn:
            b.parent = eb[ebeveyn]
            b.use_connect = bagli
        return b

    xon = (ayak["on_L"][0] + ayak["on_R"][0]) / 2
    xarka = (ayak["arka_L"][0] + ayak["arka_R"][0]) / 2
    kemik("kok", ((xon + xarka) / 2, 0, Z(0.0)), ((xon + xarka) / 2, 0, Z(0.15)))
    kemik("kalca", (xarka, 0, Z(0.5)), ((xon + xarka) / 2, 0, Z(0.52)), "kok")
    kemik("gogus", ((xon + xarka) / 2, 0, Z(0.52)), (xon, 0, Z(0.58)), "kalca", True)
    kemik("boyun", (xon, 0, Z(0.58)), (X(0.86), 0, Z(0.78)), "gogus", True)
    kemik("kafa", (X(0.86), 0, Z(0.78)), (X(1.0), 0, Z(0.74)), "boyun", True)
    kemik("kuyruk1", (xarka, 0, Z(0.5)), (X(0.12), 0, Z(0.42)), "kalca")
    kemik("kuyruk2", (X(0.12), 0, Z(0.42)), (X(0.0), 0, Z(0.25)), "kuyruk1", True)
    for on, ebeveyn in (("on", "gogus"), ("arka", "kalca")):
        for taraf in ("L", "R"):
            x, y = ayak[f"{on}_{taraf}"]
            kemik(f"{on}_ust_{taraf}", (x, y, Z(0.5)), (x, y, Z(0.25)), ebeveyn)
            kemik(f"{on}_alt_{taraf}", (x, y, Z(0.25)), (x, y, Z(0.0)), f"{on}_ust_{taraf}", True)
    bpy.ops.object.mode_set(mode="OBJECT")
    arm["H"] = H
    agirlik_ver(model, arm)
    return arm


# ---------------------------------------------------------------- hareketler

VURUS_KARESI = {"saldiri": 10}  # oyun, rakibin darbe hareketini bu karede başlatır
YAN = Vector((0, -1, 0))  # yan görünümde saat yönünün tersi (kamera -Y'den bakar)


def poz(arm, kare, egim, konum=(0, 0), yuvarlan=0.0):
    """egim: {kemik: derece}; pozitif = ekranda saat yönünün tersi (kurt sağa bakar:
    gövde/baş için burun yukarı, bacak için ayak öne). konum: kökün dünya (ileri, yukarı) kayması.
    yuvarlan: kökün uzun eksen etrafında devrilmesi (derece, ölüm için)."""
    from mathutils import Quaternion
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        aci = egim.get(pb.name, 0.0)
        ters = pb.bone.matrix_local.to_3x3().inverted()
        if isinstance(aci, tuple):  # (yan düzlemde eğim, ileri eksen etrafında kaldırma, dikey eksen etrafında savurma)
            q = Quaternion(ters @ Vector((1, 0, 0)), math.radians(aci[1])) @ Quaternion(ters @ YAN, math.radians(aci[0]))
            if len(aci) > 2:
                q = Quaternion(ters @ Vector((0, 0, 1)), math.radians(aci[2])) @ q
        else:
            q = Quaternion(ters @ YAN, math.radians(aci))
        if pb.name == "kok" and yuvarlan:
            eksen2 = pb.bone.matrix_local.to_3x3().inverted() @ Vector((1, 0, 0))
            q = Quaternion(eksen2, math.radians(yuvarlan)) @ q
        pb.rotation_quaternion = q
        pb.keyframe_insert("rotation_quaternion", frame=kare)
    kok = arm.pose.bones["kok"]
    kok.location = kok.bone.matrix_local.to_3x3().inverted() @ Vector((konum[0], 0, konum[1]))
    kok.keyframe_insert("location", frame=kare)


def bacaklar(d, on_ust=0, on_alt=0, arka_ust=0, arka_alt=0, fark=0):
    """fark: yakın/uzak bacak arasında faz farkı (derece)."""
    for t, f in (("L", 1), ("R", -1)):
        d[f"on_ust_{t}"] = on_ust + f * fark
        d[f"on_alt_{t}"] = on_alt
        d[f"arka_ust_{t}"] = arka_ust - f * fark
        d[f"arka_alt_{t}"] = arka_alt
    return d


def hareket_yaz(arm, ad, n, H=1.0):
    arm.animation_data_create()
    act = bpy.data.actions.new(ad)
    arm.animation_data.action = act

    if ad == "bekleme":  # nefes, baş ve kuyruk salınımı; döngü
        for k in range(1, n + 2, 2):
            t = 2 * math.pi * (k - 1) / n
            s = math.sin(t)
            d = {"gogus": 2.5 * s, "boyun": -2 * s, "kafa": 4 * math.sin(t + 0.8),
                 "kuyruk1": 6 * math.sin(t - 0.5), "kuyruk2": 10 * math.sin(t - 1.3)}
            bacaklar(d, on_ust=-1.5 * s, arka_ust=1.5 * s)
            poz(arm, k, d, (0, 0.012 * H * (s - 1)))
    elif ad == "kosu":  # dörtnal döngüsü; ilerlemeyi oyun yapar (sprite yer değiştirir)
        for k in range(1, n + 2):
            t = 2 * math.pi * (k - 1) / n
            s, c = math.sin(t), math.cos(t)
            d = {"gogus": 6 * s, "boyun": -8 * s, "kafa": -4 * math.sin(t + 0.6),
                 "kalca": -5 * s, "kuyruk1": -10 + 8 * c, "kuyruk2": -8 * c}
            for tr, faz in (("L", 0), ("R", 0.5)):
                d[f"on_ust_{tr}"] = 38 * math.sin(t + faz)
                d[f"on_alt_{tr}"] = -25 * max(0, math.sin(t + faz + 1.2))
                d[f"arka_ust_{tr}"] = -38 * math.sin(t + faz + 2.4)
                d[f"arka_alt_{tr}"] = 25 * max(0, math.sin(t + faz + 3.6))
            poz(arm, k, d, (0, 0.05 * H * abs(math.sin(t))))
    elif ad == "saldiri":  # geril, atıl, ısır, geri dön
        anahtar = [
            (1, {}, (0, 0)),
            (5, bacaklar({"gogus": -6, "boyun": 12, "kafa": 6, "kuyruk1": 18, "kuyruk2": 10},
                         on_ust=8, on_alt=-6, arka_ust=18, arka_alt=-14), (-0.14, -0.07)),
            (8, bacaklar({"gogus": 12, "boyun": -14, "kafa": -10, "kuyruk1": -10, "kuyruk2": -15},
                         on_ust=48, on_alt=-28, arka_ust=-38, arka_alt=20, fark=6), (0.42, 0.14)),
            (10, bacaklar({"gogus": -4, "boyun": -18, "kafa": -22, "kuyruk1": 5},
                          on_ust=24, on_alt=-12, arka_ust=-26, arka_alt=10), (0.48, 0.02)),
            (14, bacaklar({"boyun": -6, "kafa": -6, "kuyruk1": 8}, on_ust=6, arka_ust=-8), (0.18, 0)),
            (18, {}, (0, 0)),
        ]
        for k, d, konum in anahtar:
            poz(arm, k, d, konum)
    elif ad == "darbe":  # sarsılıp geri itilme
        for k, g in ((1, 0), (3, 1), (6, 0.55), (10, 0)):
            d = bacaklar({"gogus": 7 * g, "boyun": 14 * g, "kafa": 18 * g, "kuyruk1": 22 * g, "kuyruk2": 12 * g},
                         on_ust=-14 * g, on_alt=8 * g, arka_ust=6 * g)
            poz(arm, k, d, (-0.16 * g, 0.03 * g))
    elif ad == "olum":  # sendele, dizler çöker, yana devrilir
        anahtar = [
            (1, {}, (0, 0), 0),
            (5, bacaklar({"boyun": 10, "kafa": 14, "kuyruk1": 10}, on_ust=-6, arka_ust=4), (-0.08, 0.01), 0),
            (11, bacaklar({"gogus": -10, "boyun": -16, "kafa": -14, "kuyruk1": -12, "kuyruk2": -10},
                          on_ust=-35, on_alt=60, arka_ust=35, arka_alt=-55), (-0.05, -0.22 * H), 0),
            (17, bacaklar({"gogus": -6, "boyun": -26, "kafa": -20, "kuyruk1": -18, "kuyruk2": -10},
                          on_ust=-30, on_alt=50, arka_ust=30, arka_alt=-45), (-0.05, 0.1), 70),
            (20, bacaklar({"gogus": -6, "boyun": -30, "kafa": -24, "kuyruk1": -20, "kuyruk2": -10},
                          on_ust=-30, on_alt=50, arka_ust=30, arka_alt=-45), (-0.05, 0.17), 86),
            (24, bacaklar({"gogus": -6, "boyun": -30, "kafa": -24, "kuyruk1": -20, "kuyruk2": -10},
                          on_ust=-30, on_alt=50, arka_ust=30, arka_alt=-45), (-0.05, 0.17), 86),
        ]
        for k, d, konum, yuv in anahtar:
            poz(arm, k, d, konum, yuv)
    return act


# ---------------------------------------------------------------- kanatlı (iki ayaklı) tür

HAREKETLER_KANATLI = {
    "bekleme": (24, True),
    "saldiri": (20, False),   # ateş püskürtme; ateş ayrı efekt olarak hedefe uçar
    "darbe": (10, False),
    "olum": (24, False),
}
VURUS_KARESI_KANATLI = {"saldiri": 10}  # ateşin ağızdan çıktığı kare


def iskelet_kur_kanatli(model, mn, mx):
    """Model +X'e bakar, kanatlar ±Y yönünde açılır."""
    import numpy as np
    n = len(model.data.vertices)
    P = np.empty(n * 3)
    model.data.vertices.foreach_get("co", P)
    P = P.reshape(n, 3)
    H = mx.z - mn.z
    Wy = mx.y - mn.y
    orta = P[np.abs(P[:, 1]) < 0.12 * Wy]
    xg = float(np.median(orta[:, 0]))                       # gövde ekseni
    bas = orta[orta[:, 2] > mn.z + 0.8 * H]
    bas_x = float(bas[:, 0].max()) if len(bas) else xg + 0.3  # gaga ucu
    alt = P[P[:, 2] < mn.z + 0.06 * H]
    ayakL = alt[alt[:, 1] > 0].mean(0)
    ayakR = alt[alt[:, 1] <= 0].mean(0)
    uc_L = P[np.argmax(P[:, 1])]
    uc_R = P[np.argmin(P[:, 1])]
    kuyruk = P[np.argmin(P[:, 0])]

    def Z(f):
        return mn.z + f * H

    bpy.ops.object.armature_add(location=(0, 0, 0))
    arm = bpy.context.object
    arm.name = "iskelet"
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    eb.remove(eb[0])

    def kemik(ad, a, b, ebeveyn=None, bagli=False):
        k = eb.new(ad)
        k.head = Vector(a)
        k.tail = Vector(b)
        if ebeveyn:
            k.parent = eb[ebeveyn]
            k.use_connect = bagli
        return k

    kemik("kok", (xg, 0, Z(0)), (xg, 0, Z(0.1)))
    kemik("kalca", (xg, 0, Z(0.42)), (xg, 0, Z(0.55)), "kok")
    kemik("govde", (xg, 0, Z(0.55)), (xg + 0.03, 0, Z(0.68)), "kalca", True)
    kemik("gogus", (xg + 0.03, 0, Z(0.68)), (xg + 0.06, 0, Z(0.78)), "govde", True)
    kemik("boyun", (xg + 0.06, 0, Z(0.78)), (xg + 0.1, 0, Z(0.86)), "gogus", True)
    kemik("kafa", (xg + 0.1, 0, Z(0.86)), (bas_x, 0, Z(0.9)), "boyun", True)
    for t, sg, uc, ayak in (("L", 1, uc_L, ayakL), ("R", -1, uc_R, ayakR)):
        omuz = (xg - 0.05, sg * 0.18 * Wy / 2, Z(0.74))
        dirsek = ((omuz[0] + uc[0]) / 2, (omuz[1] + uc[1]) / 2, (omuz[2] + uc[2]) / 2 + 0.05)
        kemik(f"kanat_ust_{t}", omuz, dirsek, "gogus")
        kemik(f"kanat_alt_{t}", dirsek, tuple(uc), f"kanat_ust_{t}", True)
        kol = (xg + 0.05, sg * 0.16 * Wy / 2, Z(0.7))
        kemik(f"kol_ust_{t}", kol, (xg + 0.1, sg * 0.2 * Wy / 2, Z(0.52)), "gogus")
        kemik(f"kol_alt_{t}", (xg + 0.1, sg * 0.2 * Wy / 2, Z(0.52)), (xg + 0.2, sg * 0.2 * Wy / 2, Z(0.4)), f"kol_ust_{t}", True)
        kalca = (xg, ayak[1] * 0.8, Z(0.42))
        diz = ((xg + ayak[0]) / 2 + 0.06, ayak[1] * 0.9, Z(0.22))
        kemik(f"bacak_ust_{t}", kalca, diz, "kalca")
        kemik(f"bacak_alt_{t}", diz, (ayak[0], ayak[1], Z(0.02)), f"bacak_ust_{t}", True)
    kemik("kuyruk1", (xg - 0.05, 0, Z(0.42)), ((xg + kuyruk[0]) / 2, kuyruk[1] / 2, (Z(0.42) + kuyruk[2]) / 2), "kalca")
    kemik("kuyruk2", ((xg + kuyruk[0]) / 2, kuyruk[1] / 2, (Z(0.42) + kuyruk[2]) / 2), tuple(kuyruk), "kuyruk1", True)
    bpy.ops.object.mode_set(mode="OBJECT")
    arm["H"] = H
    agirlik_ver(model, arm)
    return arm


def kanatlar(d, kalk=0, egim=0):
    """kalk: kanatları yukarı kaldır (derece), egim: yan düzlemde öne/arkaya."""
    d["kanat_ust_L"] = (egim, kalk)
    d["kanat_ust_R"] = (egim, -kalk)
    d["kanat_alt_L"] = (0, kalk * 0.5)
    d["kanat_alt_R"] = (0, -kalk * 0.5)
    return d


def hareket_yaz_kanatli(arm, ad, n, H=1.0):
    arm.animation_data_create()
    act = bpy.data.actions.new(ad)
    arm.animation_data.action = act
    if ad == "bekleme":  # ağır kanat çırpışı ve nefes
        for k in range(1, n + 2, 2):
            t = 2 * math.pi * (k - 1) / n
            s = math.sin(t)
            d = kanatlar({"gogus": 2 * s, "kafa": 3 * math.sin(t + 0.7), "kuyruk1": 5 * math.sin(t - 0.6)}, kalk=14 * s)
            poz(arm, k, d, (0, 0.02 * H * (s + 1) / 2))
    elif ad == "saldiri":  # geril, kanatları aç, başı öne uzatıp ateş püskür
        anahtar = [
            (1, {}, (0, 0)),
            (6, kanatlar({"govde": 10, "gogus": 10, "boyun": 12, "kafa": 15, "kol_ust_L": -20, "kol_ust_R": -20,
                          "kuyruk1": -8}, kalk=35, egim=-10), (-0.08, 0.04)),
            (10, kanatlar({"govde": -10, "gogus": -12, "boyun": -14, "kafa": -10, "kol_ust_L": 25, "kol_ust_R": 25,
                           "kuyruk1": 10}, kalk=-15, egim=10), (0.1, 0)),
            (14, kanatlar({"govde": -8, "gogus": -10, "boyun": -12, "kafa": -8, "kol_ust_L": 20, "kol_ust_R": 20,
                           "kuyruk1": 8}, kalk=-10, egim=8), (0.08, 0)),
            (20, {}, (0, 0)),
        ]
        for k, d, konum in anahtar:
            poz(arm, k, d, konum)
    elif ad == "darbe":
        for k, g in ((1, 0), (3, 1), (6, 0.55), (10, 0)):
            d = kanatlar({"govde": 8 * g, "gogus": 10 * g, "boyun": 12 * g, "kafa": 16 * g,
                          "kol_ust_L": -15 * g, "kol_ust_R": -15 * g}, kalk=25 * g)
            poz(arm, k, d, (-0.15 * g, 0))
    elif ad == "olum":  # kanatlar düşer, dizler çöker, sırt üstü devrilir
        anahtar = [
            (1, {}, (0, 0)),
            (6, kanatlar({"gogus": 10, "boyun": 14, "kafa": 18}, kalk=25), (-0.05, 0)),
            (12, kanatlar({"govde": -15, "gogus": -15, "boyun": -20, "kafa": -15,
                           "bacak_ust_L": 50, "bacak_ust_R": 50, "bacak_alt_L": -80, "bacak_alt_R": -80}, kalk=-30),
             (-0.05, -0.25 * H)),
            (18, kanatlar({"kok": -18, "govde": -20, "gogus": -15, "boyun": -25, "kafa": -20, "bacak_ust_L": 70,
                           "bacak_ust_R": 70, "bacak_alt_L": -110, "bacak_alt_R": -110}, kalk=-45), (0.05, -0.36 * H)),
            (24, kanatlar({"kok": -24, "govde": -22, "gogus": -18, "boyun": -30, "kafa": -25, "bacak_ust_L": 75,
                           "bacak_ust_R": 75, "bacak_alt_L": -115, "bacak_alt_R": -115}, kalk=-55), (0.08, -0.4 * H)),
        ]
        for k, d, konum in anahtar:
            poz(arm, k, d, konum)
    return act


# ---------------------------------------------------------------- insan biçimli tür

HAREKETLER_INSAN = {
    "bekleme": (24, True),
    "saldiri": (20, False),   # elindeki ateşi fırlatır; ateş ayrı efekt olarak hedefe uçar
    "darbe": (10, False),
    "olum": (24, False),
}
VURUS_KARESI_INSAN = {"saldiri": 10}


def iskelet_kur_insan(model, mn, mx):
    """Model +X'e bakar; kollar ±Y yönünde, ellerin yeri modelden bulunur."""
    import numpy as np
    n = len(model.data.vertices)
    P = np.empty(n * 3)
    model.data.vertices.foreach_get("co", P)
    P = P.reshape(n, 3)
    H = mx.z - mn.z
    Wy = mx.y - mn.y
    orta = P[np.abs(P[:, 1]) < 0.1 * Wy]
    xg = float(np.median(orta[:, 0]))
    alt = P[P[:, 2] < mn.z + 0.06 * H]
    ayakL = alt[alt[:, 1] > 0].mean(0)
    ayakR = alt[alt[:, 1] <= 0].mean(0)
    kol_bant = P[(P[:, 2] > mn.z + 0.42 * H) & (P[:, 2] < mn.z + 0.75 * H)]
    elL = kol_bant[np.argmax(kol_bant[:, 1])]
    elR = kol_bant[np.argmin(kol_bant[:, 1])]

    def Z(f):
        return mn.z + f * H

    bpy.ops.object.armature_add(location=(0, 0, 0))
    arm = bpy.context.object
    arm.name = "iskelet"
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    eb.remove(eb[0])

    def kemik(ad, a, b, ebeveyn=None, bagli=False):
        k = eb.new(ad)
        k.head = Vector(a)
        k.tail = Vector(b)
        if ebeveyn:
            k.parent = eb[ebeveyn]
            k.use_connect = bagli
        return k

    kemik("kok", (xg, 0, Z(0)), (xg, 0, Z(0.1)))
    kemik("kalca", (xg, 0, Z(0.48)), (xg, 0, Z(0.58)), "kok")
    kemik("govde", (xg, 0, Z(0.58)), (xg, 0, Z(0.7)), "kalca", True)
    kemik("gogus", (xg, 0, Z(0.7)), (xg, 0, Z(0.8)), "govde", True)
    kemik("boyun", (xg, 0, Z(0.8)), (xg, 0, Z(0.86)), "gogus", True)
    kemik("kafa", (xg, 0, Z(0.86)), (xg, 0, Z(1.0)), "boyun", True)
    for t, sg, el, ayak in (("L", 1, elL, ayakL), ("R", -1, elR, ayakR)):
        omuz = (xg, sg * 0.1 * Wy, Z(0.78))
        dirsek = ((omuz[0] + el[0]) / 2, (omuz[1] + el[1]) / 2, (omuz[2] + el[2]) / 2 - 0.05)
        kemik(f"kol_ust_{t}", omuz, dirsek, "gogus")
        kemik(f"kol_alt_{t}", dirsek, tuple(el), f"kol_ust_{t}", True)
        kalca = (xg, ayak[1] * 0.7, Z(0.48))
        diz = ((xg + ayak[0]) / 2 + 0.04, ayak[1] * 0.85, Z(0.25))
        kemik(f"bacak_ust_{t}", kalca, diz, "kalca")
        kemik(f"bacak_alt_{t}", diz, (ayak[0], ayak[1], Z(0.03)), f"bacak_ust_{t}", True)
    bpy.ops.object.mode_set(mode="OBJECT")
    arm["H"] = H
    arm["atis_kemigi"] = "kol_alt_L"
    agirlik_ver(model, arm)
    return arm


def hareket_yaz_insan(arm, ad, n, H=1.0):
    arm.animation_data_create()
    act = bpy.data.actions.new(ad)
    arm.animation_data.action = act
    if ad == "bekleme":  # sinsi salınım
        for k in range(1, n + 2, 2):
            t = 2 * math.pi * (k - 1) / n
            s = math.sin(t)
            d = {"govde": 3 * s, "gogus": (2 * s, 3 * math.sin(t + 1)), "kafa": (4 * math.sin(t + 0.6), -4 * s),
                 "kol_ust_L": (0, 6 * s, 4 * s), "kol_ust_R": (0, -5 * s, -3 * s)}
            poz(arm, k, d, (0, 0.012 * H * (s - 1)))
    elif ad == "saldiri":  # ateşli eli geriye çek, öne savur, ateşi fırlat
        anahtar = [
            (1, {}, (0, 0)),
            (6, {"govde": (8, 0, 25), "gogus": (6, 0, 15), "kafa": (-6, 0, -20),
                 "kol_ust_L": (0, 35, 55), "kol_alt_L": (0, 10, 30), "kol_ust_R": (0, -10, 20),
                 "bacak_ust_L": -10, "bacak_ust_R": 12}, (-0.06, -0.03)),
            (10, {"govde": (-12, 0, -25), "gogus": (-8, 0, -15), "kafa": (6, 0, 10),
                  "kol_ust_L": (45, 10, -35), "kol_alt_L": (15, 0, 0), "kol_ust_R": (0, -15, -25),
                  "bacak_ust_L": 18, "bacak_ust_R": -14}, (0.12, -0.04)),
            (14, {"govde": (-8, 0, -18), "gogus": (-5, 0, -10), "kol_ust_L": (35, 8, -30), "kol_alt_L": (10, 0, 0),
                  "bacak_ust_L": 14, "bacak_ust_R": -10}, (0.1, -0.03)),
            (20, {}, (0, 0)),
        ]
        for k, d, konum in anahtar:
            poz(arm, k, d, konum)
    elif ad == "darbe":
        for k, g in ((1, 0), (3, 1), (6, 0.55), (10, 0)):
            d = {"govde": 10 * g, "gogus": 8 * g, "kafa": 18 * g,
                 "kol_ust_L": (0, 30 * g, 25 * g), "kol_ust_R": (0, -30 * g, -25 * g)}
            poz(arm, k, d, (-0.15 * g, 0))
    elif ad == "olum":  # dizlerinin üstüne çöker, öne kapanır
        anahtar = [
            (1, {}, (0, 0)),
            (6, {"govde": 12, "gogus": 8, "kafa": 20, "kol_ust_L": (0, 30, 20), "kol_ust_R": (0, -30, -20)}, (-0.05, 0)),
            (13, {"govde": -10, "gogus": -12, "kafa": -15, "bacak_ust_L": 80, "bacak_ust_R": 80,
                  "bacak_alt_L": -120, "bacak_alt_R": -120, "kol_ust_L": (0, -40, 0), "kol_ust_R": (0, 40, 0)},
             (0.05, -0.2 * H)),
            (19, {"kok": -60, "govde": -15, "gogus": -10, "kafa": -10, "bacak_ust_L": 85, "bacak_ust_R": 85,
                  "bacak_alt_L": -125, "bacak_alt_R": -125, "kol_ust_L": (0, -60, -30), "kol_ust_R": (0, 60, 30)},
             (0.2, -0.12 * H)),
            (24, {"kok": -72, "govde": -15, "gogus": -10, "kafa": -10, "bacak_ust_L": 85, "bacak_ust_R": 85,
                  "bacak_alt_L": -125, "bacak_alt_R": -125, "kol_ust_L": (0, -65, -30), "kol_ust_R": (0, 65, 30)},
             (0.25, -0.1 * H)),
        ]
        for k, d, konum in anahtar:
            poz(arm, k, d, konum)
    return act


# ---------------------------------------------------------------- görünüm

def cel_malzeme(model, parlak=1.0):
    """Cycles'ta ışıktan bağımsız cel gölgeleme: normal·ışık -> sabit renk rampası -> emisyon.
    Örnekleme düşük kalır, CPU'da hızlı render olur."""
    isik = Vector((0.45, -0.55, 0.7)).normalized()
    for slot in model.material_slots:
        m = slot.material
        if m is None:
            continue
        m.use_nodes = True
        nt = m.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        renk_kaynak = None
        if bsdf and bsdf.inputs["Base Color"].is_linked:
            renk_kaynak = bsdf.inputs["Base Color"].links[0].from_socket
        sabit = bsdf.inputs["Base Color"].default_value[:] if bsdf else (0.5, 0.5, 0.5, 1)
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")

        geo = nt.nodes.new("ShaderNodeNewGeometry")
        dot = nt.nodes.new("ShaderNodeVectorMath")
        dot.operation = "DOT_PRODUCT"
        dot.inputs[1].default_value = isik
        nt.links.new(geo.outputs["Normal"], dot.inputs[0])
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        r = ramp.color_ramp
        r.interpolation = "CONSTANT"
        r.elements[0].position = 0.0
        r.elements[0].color = (0.28, 0.22, 0.26, 1)   # gölge: morumsu koyu
        r.elements[1].position = 0.12
        r.elements[1].color = (0.72, 0.66, 0.6, 1)    # ara ton
        e = r.elements.new(0.55)
        e.color = (1.0, 0.95, 0.85, 1)                # ışık: sıcak
        maprange = nt.nodes.new("ShaderNodeMapRange")
        maprange.inputs["From Min"].default_value = -1
        nt.links.new(dot.outputs["Value"], maprange.inputs["Value"])
        nt.links.new(maprange.outputs["Result"], ramp.inputs["Fac"])

        carp = nt.nodes.new("ShaderNodeMix")
        carp.data_type = "RGBA"
        carp.blend_type = "MULTIPLY"
        carp.inputs["Factor"].default_value = 1.0
        if renk_kaynak:
            nt.links.new(renk_kaynak, carp.inputs[6])
        else:
            carp.inputs[6].default_value = sabit
        nt.links.new(ramp.outputs["Color"], carp.inputs[7])

        # köz turuncu kenar ışığı
        lw = nt.nodes.new("ShaderNodeLayerWeight")
        lw.inputs["Blend"].default_value = 0.25
        kenar = nt.nodes.new("ShaderNodeValToRGB")
        kenar.color_ramp.interpolation = "CONSTANT"
        kenar.color_ramp.elements[1].position = 0.75
        kenar.color_ramp.elements[0].color = (0, 0, 0, 1)
        kenar.color_ramp.elements[1].color = (0.9, 0.45, 0.15, 1)
        nt.links.new(lw.outputs["Facing"], kenar.inputs["Fac"])
        topla = nt.nodes.new("ShaderNodeMix")
        topla.data_type = "RGBA"
        topla.blend_type = "ADD"
        topla.inputs["Factor"].default_value = 0.6
        nt.links.new(carp.outputs[2], topla.inputs[6])
        nt.links.new(kenar.outputs["Color"], topla.inputs[7])

        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Strength"].default_value = parlak
        nt.links.new(topla.outputs[2], em.inputs["Color"])
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])


def kamera_ve_render(boyut, aci="yan"):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 8
    sc.cycles.use_denoising = False
    sc.render.film_transparent = True
    sc.render.resolution_x = boyut
    sc.render.resolution_y = boyut
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    # konturlar
    sc.render.use_freestyle = False  # TRELLIS ağında kontur dağınık çıkıyor
    sc.render.line_thickness_mode = "ABSOLUTE"
    sc.render.line_thickness = max(1.0, boyut / 200)
    ls = sc.view_layers[0].freestyle_settings.linesets[0]
    if ls.linestyle is None:
        ls.linestyle = bpy.data.linestyles.new("kontur")
    ls.linestyle.color = (0.1, 0.06, 0.04)
    ls.select_by_visibility = True

    bpy.ops.object.camera_add()
    cam = bpy.context.object
    cam.data.type = "ORTHO"
    if aci == "capraz":
        # savaş alanı: kamera kuzeye, 35 derece yukarıdan bakar; kahraman --yon ile döndürülür
        yuk = math.radians(35)
        cam.data.ortho_scale = 3.8
        hedef = Vector((0, 0, 0.55))
        cam.location = hedef + 10 * Vector((0, -math.cos(yuk), math.sin(yuk)))
        cam.rotation_euler = (math.radians(90) - yuk, 0, 0)
    else:
        cam.data.ortho_scale = 3.2
        cam.location = (0.3, -6, 1.0)
        cam.rotation_euler = (math.radians(90), 0, 0)
    sc.camera = cam
    w = bpy.data.worlds.new("dunya")
    w.color = (0, 0, 0)
    sc.world = w


def render_hepsi(arm, cikti, boyut, fps, yalniz, tur="dortayak"):
    sc = bpy.context.scene
    from bpy_extras.object_utils import world_to_camera_view
    bpy.context.view_layer.update()
    z = world_to_camera_view(sc, sc.camera, Vector((0, 0, 0)))
    meta = {"boyut": boyut, "fps": fps, "zemin_noktasi": [round(z.x * boyut, 1), round((1 - z.y) * boyut, 1)],
            "hareketler": {}}
    hareketler, vurus, yaz = {
        "dortayak": (HAREKETLER, VURUS_KARESI, hareket_yaz),
        "kanatli": (HAREKETLER_KANATLI, VURUS_KARESI_KANATLI, hareket_yaz_kanatli),
        "insan": (HAREKETLER_INSAN, VURUS_KARESI_INSAN, hareket_yaz_insan),
    }[tur]
    for ad, (n, dongu) in hareketler.items():
        if yalniz and ad not in yalniz:
            continue
        act = yaz(arm, ad, n, H=arm["H"])
        sc.frame_start = 1
        sc.frame_end = n
        klasor = os.path.join(cikti, ad)
        os.makedirs(klasor, exist_ok=True)
        dosyalar = []
        for k in range(1, n + 1):
            sc.frame_set(k)
            sc.render.filepath = os.path.join(klasor, f"{k:03d}.png")
            bpy.ops.render.render(write_still=True)
            dosyalar.append(sc.render.filepath)
        meta["hareketler"][ad] = {"kare": n, "dongu": dongu, "sayfa": f"{ad}/sheet.png"}
        if ad in vurus:
            meta["hareketler"][ad]["vurus_karesi"] = vurus[ad]
            sc.frame_set(vurus[ad])
            bpy.context.view_layer.update()
            agiz = arm.matrix_world @ arm.pose.bones[arm.get("atis_kemigi", "kafa")].tail
            z = world_to_camera_view(sc, sc.camera, agiz)
            meta["hareketler"][ad]["agiz_noktasi"] = [round(z.x * boyut, 1), round((1 - z.y) * boyut, 1)]
        sayfa_yap(dosyalar, os.path.join(klasor, "sheet.png"))
        print("bitti:", ad)
    with open(os.path.join(cikti, "meta.json"), "w") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)


def sayfa_yap(dosyalar, hedef):
    imgs = [bpy.data.images.load(p) for p in dosyalar]
    w, h = imgs[0].size
    sayfa = bpy.data.images.new("sayfa", w * len(imgs), h, alpha=True)
    import array
    hepsi = array.array("f", [0.0]) * (w * len(imgs) * h * 4)
    for i, im in enumerate(imgs):
        px = array.array("f", [0.0]) * (w * h * 4)
        im.pixels.foreach_get(px)
        for satir in range(h):
            bas = (satir * w * len(imgs) + i * w) * 4
            hepsi[bas:bas + w * 4] = px[satir * w * 4:(satir + 1) * w * 4]
    sayfa.pixels.foreach_set(hepsi)
    sayfa.filepath_raw = hedef
    sayfa.file_format = "PNG"
    sayfa.save()


def main():
    a = argumanlar()
    sahneyi_temizle()
    model = glb_yukle(a.glb, a.bas) if a.glb else yer_tutucu_kurt()
    mn, mx = normallestir(model, a.tur)
    arm = {"dortayak": iskelet_kur, "kanatli": iskelet_kur_kanatli, "insan": iskelet_kur_insan}[a.tur](model, mn, mx)
    cel_malzeme(model, a.parlak)
    if a.aci == "capraz":
        # ekranda yukarı = dünya +Y; yön 45 => sağ üst. Model +X'e bakıyor.
        arm.rotation_euler[2] = math.radians(a.yon)
    kamera_ve_render(a.boyut, a.aci)
    os.makedirs(a.out, exist_ok=True)
    render_hepsi(arm, a.out, a.boyut, a.fps, a.yalniz.split(",") if a.yalniz else None, a.tur)


if __name__ == "__main__":
    main()
