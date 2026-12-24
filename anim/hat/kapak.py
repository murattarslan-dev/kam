"""Göz kapağı: ölürken inen ve beklerken arada bir kırpan, kendi derisiyle aynı renkte ince bir yüz.

M["goz"] = [(merkez (x, y, z), bakış açısı (derece, sola), (yarı en, yarı boy))...], M["kapak"] = {hareket: [(an, kapalılık)...]}.
Her gözün kemiği (kapak1, kapak2) kafaya bağlıdır; kapanıp açılması kemiğin ölçeğidir.
"""
import numpy as np

from cekirdek import FPS, YUMUSAK, noktalar

EN, BOY = 9, 6


def kemikler(goz):
    """Kemik gözün üst kenarında durur, kapak oradan iner."""
    return {f"kapak{i + 1}": (np.array(p, float) + (0, 0, r[1]), np.array(p, float) + (0, 0, r[1] + 0.03), "kafa", 0.0) for i, (p, _, r) in enumerate(goz)}


def ekle(model, isk, adlar, W, goz):
    import bmesh
    from mathutils.bvhtree import BVHTree
    me = model.data
    im = next(n.image for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE")
    w, h = im.size
    T = np.array(im.pixels[:], np.float32).reshape(h, w, 4)[..., :3]
    P = noktalar(model)
    uvler = np.array([d.uv for d in me.uv_layers.active.data])
    renkler = T[np.clip((uvler[:, 1] * h).astype(int), 0, h - 1), np.clip((uvler[:, 0] * w).astype(int), 0, w - 1)]
    kose = P[np.array([l.vertex_index for l in me.loops])]
    agac = BVHTree.FromPolygons(P.tolist(), [tuple(f.vertices) for f in me.polygons])
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.active
    n0, yeni = len(bm.verts), []
    for i, (p, yon, (en, boy)) in enumerate(goz):
        p, a = np.array(p, float), np.radians(yon)
        c, sag = np.array([np.cos(a), np.sin(a), 0]), np.array([-np.sin(a), np.cos(a), 0])
        cevre = np.linalg.norm(kose - p, axis=1)
        cevre = (cevre > 1.3 * en) & (cevre < 2.6 * en)
        orta = np.median(renkler[cevre], 0)
        renk = lambda x: tuple(uvler[cevre][np.linalg.norm(renkler[cevre] - x, axis=1).argmin()])  # noqa: E731
        deri, kirpik = renk(orta), renk(orta * 0.35)
        izgara = []
        for y in range(BOY + 1):
            for x in range(EN + 1):
                u, v = 2 * x / EN - 1, 2 * y / BOY - 1
                q = p + sag * u * en + np.array([0, 0, v * boy * np.sqrt(max(1 - 0.85 * u * u, 0))])
                v_ = agac.ray_cast((q + 0.12 * c).tolist(), (-c).tolist(), 0.24)[0]
                d = (np.array(v_) - p) @ c if v_ else 0.0
                izgara.append(bm.verts.new(q + c * (np.clip(d, -0.02, 0.02) + 0.006)))
                yeni.append(f"kapak{i + 1}")
        for y in range(BOY):
            for x in range(EN):
                k = y * (EN + 1) + x
                for u in ((k, k + 1, k + EN + 2), (k, k + EN + 2, k + EN + 1)):
                    f = bm.faces.new([izgara[j] for j in u])
                    f.smooth = True
                    for z in f.loops:
                        z[uv].uv = kirpik if y == 0 else deri
    bm.to_mesh(me)
    bm.free()
    me.update()
    ek = [f"kapak{i + 1}" for i in range(len(goz))]
    adlar = [*adlar, *ek]
    E = np.zeros((len(yeni), len(adlar)))
    for i, k in enumerate(yeni):
        E[i, adlar.index(k)] = 1
    assert len(me.vertices) == n0 + len(yeni)
    isk.serbest = (*isk.serbest, *ek)
    isk.olcekli = (*isk.olcekli, *ek)
    return adlar, np.r_[np.c_[W, np.zeros((len(W), len(ek)))], E]


def oynat(isk, kareler, anlar):
    """anlar: [(an, kapalılık 0..1)...], arası yumuşak geçiş."""
    for i, (D, _) in enumerate(kareler):
        t, u = i / FPS, anlar[0][1]
        for (a, x), (b, y) in zip(anlar, anlar[1:]):
            if t >= a:
                u = x + (y - x) * YUMUSAK(min(max((t - a) / (b - a), 0), 1))
        for k in isk.olcekli:
            if k.startswith("kapak"):
                D["#" + k] = float(u)
