"""TRELLIS'in yanlış çıkardığı yüzü onaylı görselden modele geri işler (Tepegöz'ün tek gözü iki göze dönmüştü).

  python3 yuz.py SADE_KLASORU KAYNAK_KLASORU tepegoz_1 ...

Yüz bölgesine önden görselin kendisi izdüşürülür; istenmeyen göz çukurları düzlenir, gözün yeri hafifçe kabartılır.
"""
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

# gorsel: görseldeki yer (piksel), model: önden görünüşte (y, z). tepe, burun ucu, ağız, iki yan kenar ve göz
YUZ = {
    "tepegoz_1": dict(dosya="tepegoz/perioglu_kaynak.jpg", g=dict(tepe=211, burun=481, agiz=545, sol=778, sag=1065, goz=(950, 406)),
                      m=dict(tepe=2.0, burun=1.717, agiz=1.637, sol=-0.147, sag=0.147)),
    "tepegoz_2": dict(dosya="tepegoz/tepegoz_kaynak.jpg", g=dict(tepe=313, burun=509, agiz=570, sol=792, sag=1011, goz=(928, 456)),
                      m=dict(tepe=1.788, burun=1.603, agiz=1.53, sol=-0.108, sag=0.111)),
    "tepegoz_3": dict(ort=0.0, dosya="tepegoz/demirdev_kaynak.jpg", g=dict(tepe=154, burun=339, agiz=401, sol=758, sag=962, goz=(860, 295)),
                      m=dict(tepe=2.0, burun=1.83, agiz=1.762, sol=-0.008, sag=0.188)),
}


def adim(a, b, x):
    u = np.clip((x - a) / (b - a), 0, 1)
    return u * u * (3 - 2 * u)


def isle(ad, sade, kaynak):
    k = YUZ[ad]
    g, m = k["g"], k["m"]
    yedek, yol = os.path.abspath(f"{sade}/{ad}_yuzsuz.blend"), os.path.abspath(f"{sade}/{ad}.blend")
    if not os.path.exists(yedek):
        bpy.ops.wm.open_mainfile(filepath=yol)
        bpy.ops.wm.save_as_mainfile(filepath=yedek)
    bpy.ops.wm.open_mainfile(filepath=yedek)
    o = bpy.data.objects["sade"]
    me = o.data
    P = np.array([v.co for v in me.vertices])
    ort = k["ort"] if "ort" in k else (P[:, 1].min() + P[:, 1].max()) / 2
    zs = [m["agiz"] - 0.12, m["agiz"], m["burun"], m["tepe"]]
    dz = (g["agiz"] - g["burun"]) / (m["burun"] - m["agiz"])
    gs = [g["agiz"] + 0.12 * dz, g["agiz"], g["burun"], g["tepe"]]
    px = lambda y: g["sol"] + (y - ort - m["sol"]) / (m["sag"] - m["sol"]) * (g["sag"] - g["sol"])  # noqa: E731
    py = lambda z: np.interp(z, zs, gs)  # noqa: E731
    genis = m["sag"] - m["sol"]
    gy = ort + m["sol"] + (g["goz"][0] - g["sol"]) / (g["sag"] - g["sol"]) * genis
    gz = np.interp(-g["goz"][1], [-v for v in gs], zs)

    # göz çukurları: burun ile kaş arasındaki şerit yumuşatılır
    N = np.array([v.normal for v in me.vertices])
    on = P[:, 0] > np.percentile(P[(abs(P[:, 1] - gy) < genis * 0.2) & (abs(P[:, 2] - gz) < 0.05), 0], 90) - genis * 0.75
    serit = on & (N[:, 0] > -0.2) & (abs(P[:, 1] - gy) < genis * 0.47) & (P[:, 2] > m["burun"] + 0.015) & (P[:, 2] < gz + genis * 0.27)
    kom = [set() for _ in P]
    for e in me.edges:
        a, b = e.vertices
        kom[a].add(b)
        kom[b].add(a)
    # aynı yerdeki ikiz köşeler birlikte gitsin
    _, tek = np.unique((P / 1e-4).round().astype(int), axis=0, return_inverse=True)
    tek = tek.ravel()
    i = np.nonzero(serit)[0]
    X = P.copy()
    for _ in range(60):
        Y = X.copy()
        for v in i:
            Y[v] = X[v] * 0.4 + X[list(kom[v])].mean(0) * 0.6
        s = np.zeros((tek.max() + 1, 3))
        np.add.at(s, tek, Y)
        X = (s / np.bincount(tek)[:, None])[tek]
    r2 = ((X[:, 1] - gy) / (genis * 0.17)) ** 2 + ((X[:, 2] - gz) / (genis * 0.11)) ** 2
    X[serit, 0] += genis * 0.06 * np.exp(-r2[serit])
    for v in i:
        me.vertices[v].co = Vector(X[v])
    me.update()
    P = X
    N = np.array([v.normal for v in me.vertices])

    im = next(n.image for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE")
    w, h = im.size
    T = np.array(im.pixels[:]).reshape(h, w, 4)
    kay = bpy.data.images.load(f"{kaynak}/{k['dosya']}")
    gw, gh = kay.size
    G = np.array(kay.pixels[:]).reshape(gh, gw, 4)[::-1, :, :3]
    # yüz, dokunun üstüne eklenen şeride önden izdüşümüyle taşınır; kenarlarda eski renge karışır
    SERIT = 256
    UV = np.array([d.uv for d in me.uv_layers.active.data]) * (w, h)
    alt, ust = m["agiz"] - genis * 0.45, m["tepe"]
    olc = (SERIT - 8) / (ust - alt)
    orta = ort + (m["sol"] + m["sag"]) / 2
    dol = lambda p: np.c_[(p[:, 1] - orta + genis * 0.6) * olc + 4, (p[:, 2] - alt) * olc + 4]  # noqa: E731
    xon = P[serit, 0].min()
    sec = [f for f in me.polygons if P[f.vertices[:], 2].min() > alt and abs(P[f.vertices[:], 1] - orta).max() < genis * 0.58
           and P[f.vertices[:], 0].min() > xon - genis * 0.35 and f.normal.x > 0.2]
    sec.sort(key=lambda f: P[f.vertices[:], 0].mean())
    Y = np.zeros((SERIT, w, 4), np.float32)
    maske = np.zeros((SERIT, w), bool)
    agir = np.zeros((SERIT, w), np.float32)
    for f in sec:
        v, l = list(f.vertices), list(f.loop_indices)
        a, b, d = q3 = dol(P[v])
        x0, y0 = np.maximum(np.floor(q3.min(0) - 1.5).astype(int), 0)
        x1, y1 = np.ceil(q3.max(0) + 1.5).astype(int)
        X_, Y_ = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, min(y1, SERIT - 1) + 1))
        q = np.stack([X_.ravel(), Y_.ravel()], 1)
        M = np.array([b - a, d - a]).T
        if abs(np.linalg.det(M)) < 1e-6:
            continue
        s = np.linalg.solve(M, (q + 0.5 - a).T).T
        B = np.c_[1 - s.sum(1), s]
        ic = (B >= -1e-6).all(1)
        dis = ~ic & (np.linalg.norm(np.clip(B, 0, 1) / np.clip(B, 0, 1).sum(1, keepdims=True) @ q3 - q - 0.5, axis=1) < 2) & ~maske[q[:, 1], q[:, 0]]
        B = np.clip(B, 0, 1)
        B /= B.sum(1, keepdims=True)
        al = ic | dis
        B, qa = B[al], q[al]
        p, n = B @ P[v], B @ N[v]
        t = np.clip((B @ UV[l]).astype(int), 0, (w - 1, h - 1))
        e = np.sqrt(((p[:, 1] - gy) / (genis * 0.5)) ** 2 + (np.where(p[:, 2] > gz, (p[:, 2] - gz) / (ust - gz), (gz - p[:, 2]) / (gz - alt))) ** 2)
        Y[qa[:, 1], qa[:, 0]] = T[t[:, 1], t[:, 0]]
        agir[qa[:, 1], qa[:, 0]] = adim(0.2, 0.5, n[:, 0]) * (1 - adim(0.7, 0.95, e))
        maske[q[ic, 1], q[ic, 0]] = True
    yy, xx = np.mgrid[0:SERIT, 0:w]
    renk = G[np.clip(py((yy + 0.5 - 4) / olc + alt), 0, gh - 1).astype(int), np.clip(px((xx + 0.5 - 4) / olc + orta - genis * 0.6), 0, gw - 1).astype(int)]
    k_ = agir > 0.6
    kazanc = np.clip(np.median(Y[k_][:, :3], 0) / np.median(renk[k_], 0), 0.8, 1.35)
    parlak = (renk[..., 0] - renk[..., 2] > 0.45)[..., None]  # gözün koru olduğu gibi kalır
    renk = np.where(parlak, renk, np.clip(renk * kazanc, 0, 1))
    Y[..., :3] = Y[..., :3] * (1 - agir[..., None]) + renk * agir[..., None]
    Y[..., 3] = 1
    toplam = h + SERIT
    uv = me.uv_layers.active.data
    yeni_uv = UV / (w, toplam)
    for f in sec:
        yeni_uv[list(f.loop_indices)] = dol(P[list(f.vertices)]) / (w, toplam) + (0, h / toplam)
    for d, t in zip(uv, yeni_uv):
        d.uv = t
    im.scale(w, toplam)
    im.pixels = np.concatenate([T, Y]).ravel().tolist()
    im.pack()
    bpy.data.images.remove(kay)
    bpy.ops.wm.save_as_mainfile(filepath=yol)
    for son in ("_ince.blend", "_bagli.blend", ".npz"):
        if os.path.exists(f"{sade}/{ad}{son}"):
            os.remove(f"{sade}/{ad}{son}")
    print("YÜZ", ad, len(sec), "yüz, kazanç", kazanc.round(2))


if __name__ == "__main__":
    for ad in sys.argv[3:]:
        isle(ad, sys.argv[1], sys.argv[2])
