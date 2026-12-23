"""Yay ve ok: modeldeki sabit kirişin yerine gerçekten gerilen bir kiriş, elde de sadaktan alınan bir ok.

M["yay"] = dict(ust, alt: yay uçları, kavra: tuttuğu yer, ok: okun boyu, an: dict(al, tak, ger, birak)[, yanak: kirişin yüzün
ne kadar önüne çekileceği]). İskelette yayust/yayalt (kollar), kiris (kirişin ortası) ve ok kemikleri bulunur; son ikisinin
ağırlığı burada verilir. Saldırıda eller kirişe ve oka göre yeniden çözülür, bırakılan oku oyun çizer.
"""
import numpy as np

from cekirdek import FPS, YUMUSAK, ara_donme, birim, cerceve, donme, noktalar, yay_donme

NISAN = np.array([1.0, 0, 0])


def kirisin_ortasi(y):
    """Kirişin kavrama yerine en yakın noktası: ok buraya takılır."""
    u, a, k = (np.array(y[n], float) for n in ("ust", "alt", "kavra"))
    return a + (u - a) * ((k - a) @ (u - a)) / ((u - a) @ (u - a))


def kemikler(y):
    """İskelete eklenecek kemikler: ad -> (baş, uç, ebeveyn, kalınlık 0: ağırlığı elle)."""
    o = kirisin_ortasi(y)
    d = birim(np.array(y["kavra"], float) - o)
    return {"kiris": (o, o + 0.05 * d, "el_L", 0.0), "ok": (o, o + y["ok"] * d, "el_R", 0.0)}


def ekle(model, isk, adlar, W, y):
    """Eski kirişi siler; yeni kirişi ve oku modele, ağırlıklarını W'ye ekler."""
    import bmesh
    P = noktalar(model)
    u, a = np.array(y["ust"], float), np.array(y["alt"], float)
    t = np.clip((P - a) @ (u - a) / ((u - a) @ (u - a)), 0, 1)
    uzak = np.linalg.norm(P - a - t[:, None] * (u - a), axis=1)

    def ada(f):
        """Üçgenin bağlı olduğu parça; büyükse yarıda kesilir."""
        g, ac = {f}, [f]
        while ac and len(g) < 12:
            for v in ac.pop().verts:
                for y_ in v.link_faces:
                    if y_ not in g:
                        g.add(y_)
                        ac.append(y_)
        return g

    def ip(f, r=0.045):
        """Kirişin üçgeni mi: hepsi uçtan uca çizginin üstünde; seyreltilmiş ağda bir üçgen çok uzun olabilir."""
        i = [v.index for v in f.verts]
        return (uzak[i].max() < r and t[i].min() > 0.06 and t[i].max() < 0.94) or (uzak[i].max() < 0.07 and np.ptp(t[i]) > 0.06)
    me = model.data
    im = next(n.image for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE")
    w, h = im.size
    T = np.array(im.pixels[:]).reshape(h, w, 4)[..., :3]
    uvler = np.array([d.uv for d in me.uv_layers.active.data])
    renkler = T[np.clip((uvler[:, 1] * h).astype(int), 0, h - 1), np.clip((uvler[:, 0] * w).astype(int), 0, w - 1)]
    renk = lambda c: tuple(uvler[np.linalg.norm(renkler - c, axis=1).argmin()])  # noqa: E731
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    n0 = len(bm.verts)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if ip(f)], context="FACES_ONLY")
    for f in [f for f in bm.faces if ip(f, 0.12) and len(ada(f)) < 12]:  # eski kirişten kopan kırıntılar
        if f.is_valid:
            bmesh.ops.delete(bm, geom=list(ada(f)), context="FACES_ONLY")
    bm.verts.ensure_lookup_table()
    uv = bm.loops.layers.uv.active
    yeni = []

    def serit(p, q, yon, kal, kal2, kp, kq, r):
        """p'den q'ya düz şerit; kp, kq uçların kemikleri."""
        v = []
        for x, k, g in ((p, kp, kal), (q, kq, kal2)):
            for s in (-1, 1):
                v.append(bm.verts.new(x + yon * s * g / 2))
                yeni.append(k)
        for l in ((v[0], v[1], v[3]), (v[0], v[3], v[2])):
            f = bm.faces.new(l)
            f.smooth = True
            for z in f.loops:
                z[uv].uv = r
    o, ip_r = kirisin_ortasi(y), renk((0.62, 0.52, 0.36))
    d = birim(np.array(y["kavra"], float) - o)
    yan = birim(np.cross(d, u - a))
    dik = np.cross(yan, d)
    for e in (d, yan):
        serit(u, o, e, 0.011, 0.011, "yayust", "kiris", ip_r)
        serit(o, a, e, 0.011, 0.011, "kiris", "yayalt", ip_r)
    b, sap, demir, tuy = y["ok"], renk((0.7, 0.55, 0.36)), renk((0.72, 0.7, 0.66)), renk((0.85, 0.8, 0.72))
    for e in (yan, dik):
        serit(o, o + d * b * 0.9, e, 0.014, 0.014, "ok", "ok", sap)
        serit(o + d * b * 0.88, o + d * b, e, 0.045, 0.002, "ok", "ok", demir)
        serit(o + d * 0.03, o + d * 0.15, e, 0.06, 0.02, "ok", "ok", tuy)
    bm.to_mesh(me)
    bm.free()
    me.update()
    adlar = [*adlar, "kiris", "ok"]
    E = np.zeros((len(yeni), len(adlar)))
    for i, k in enumerate(yeni):
        E[i, adlar.index(k)] = 1
    assert len(me.vertices) == n0 + len(yeni)
    isk.serbest = ("kiris", "ok")
    isk.olcekli = ("ok",)
    return adlar, np.r_[np.c_[W, np.zeros((len(W), 2))], E]


def cek(isk, kareler, y):
    """Saldırıda yayı dikeltir, eli kirişe götürür, gerer ve bırakır."""
    z = y["an"]
    gec = lambda t, a, s: YUMUSAK(min(max((t - a) / s, 0), 1))  # noqa: E731
    ust, alt, kav = (np.array(y[n], float) for n in ("ust", "alt", "kavra"))
    o = kirisin_ortasi(y)
    u0, q0 = birim(ust - alt), birim(o - kav)
    R = cerceve(birim(np.array([0.05, -0.12, 1.0])), -NISAN) @ cerceve(u0, q0).T
    uz = isk.uzuvlar["tut_R"]
    bel, bas = isk.bas("el_L"), isk.bas("el_R")
    parmak = (isk.uc("el_R") - bas) * 0.8
    cekis, son_yer = None, None
    for i, (D, H) in enumerate(kareler):
        t = i / FPS
        # yayı tutan bilek: nişan boyunca yay dik, kirişi okçuya dönük
        w = gec(t, 0.05, z["al"]) * (1 - gec(t, len(kareler) / FPS - 0.65, 0.55))
        D["el_L"] = ara_donme(D["el_L"], R, w)
        N0 = H["el_L"] + D["el_L"] @ (o - bel)
        if cekis is None and t >= z["ger"]:  # kiriş yanağa kadar gelir
            cekis = N0[0] - H["kafa"][0] - y.get("yanak", 0.03)
    for i, (D, H) in enumerate(kareler):
        t = i / FPS
        s = t - z["birak"]
        c = gec(t, z["tak"], z["ger"] - z["tak"]) if s < 0 else -0.1 * np.cos(s * 60) * np.exp(-s * 9)
        for a, y_ in (("yayust", 1), ("yayalt", -1)):  # kollar kirişe doğru esner
            D[a] = D["el_L"] @ donme(birim(np.cross(u0, q0)), y_ * y.get("esne", 9) * c)
            H[a] = H["el_L"] + D["el_L"] @ (isk.bas(a) - bel)
        N = H["el_L"] + D["el_L"] @ (o - bel) + D["el_L"] @ q0 * cekis * c
        G = H["el_L"] + D["el_L"] @ (kav - bel)
        H["kiris"], D["kiris"] = N, D["el_L"]
        w = gec(t, z["tak"] - 0.2, 0.2) * (1 if s < 0 else 1 - gec(s, 0.0, 0.12))
        if w > 0:  # sağ el kirişte
            g = uz.uzay
            v = np.r_[D[g].T @ (H["el_R"] - H[uz.ust]) / uz.boy, D[g].T @ D["el_R"] @ uz.yon0, 0.0]
            yon = birim(G - N)
            Duc = yay_donme(D[g] @ uz.yon0, yon) @ D[g]
            x = N if s < 0 else son_yer
            hedef = np.r_[D[g].T @ (x - Duc @ parmak - H[uz.ust]) / uz.boy, D[g].T @ yon, 0.0]
            isk._uzuv(uz, v + (hedef - v) * w, D, H)
        if s < 0:
            son_yer = N
        for a in isk.sira:  # parmaklar gibi sağ ele bağlı parçalar eli izler
            if isk.eklem[a][2] == "el_R" and a != "ok":
                D[a], H[a] = D["el_R"], H["el_R"] + D["el_R"] @ (isk.bas(a) - bas)
        F = H["el_R"] + D["el_R"] @ parmak
        d0 = birim(isk.uc("ok") - isk.bas("ok"))
        w = gec(t, z["al"] + 0.05, z["tak"] - z["al"] - 0.1)
        yon = birim(D["el_R"] @ uz.yon0 * (1 - w) + birim(G - (F + (N - F) * w)) * w)
        D["ok"], H["ok"] = cerceve(yon, np.array([0.1, 0.2, 1.0])) @ cerceve(d0, np.array([0.1, 0.2, 1.0])).T, F
        D["#ok"] = 1.0 if z["al"] <= t < z["birak"] else 0.0
