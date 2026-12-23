"""Modelin iç yüzü boştur: baş eğilince boyun kökünde, bacak açılınca kasıkta delik görünür. Oraya deri renginde top konur.

dolgu: [(kemik, orta, (x, y, z yarıçapları), rengin alınacağı nokta)]; top dururken derinin içinde kalmalıdır.
"""
import numpy as np

from cekirdek import noktalar


def ekle(model, adlar, W, dolgu):
    import bmesh
    from mathutils import Matrix, Vector
    me = model.data
    P = noktalar(model)
    kose = P[np.array([d.vertex_index for d in me.loops])]
    uvler = np.array([d.uv for d in me.uv_layers.active.data])
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.active
    ek = []
    for kemik, orta, r, renk in dolgu:
        yer = uvler[np.linalg.norm(kose - renk, axis=1).argmin()]
        y = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0, matrix=Matrix.Translation(Vector(orta)) @ Matrix.Diagonal((*r, 1.0)))["verts"]
        for f in {f for v in y for f in v.link_faces}:
            f.smooth = True
            for d in f.loops:
                d[uv].uv = yer
        satir = np.zeros(W.shape[1])
        satir[list(adlar).index(kemik)] = 1.0
        ek += [satir] * len(y)
    bm.verts.index_update()
    bm.to_mesh(me)
    bm.free()
    me.update()
    return np.vstack([W, ek])
