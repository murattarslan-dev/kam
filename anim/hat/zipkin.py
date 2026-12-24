"""Kemik uçlu zıpkın: modelinde eli boş olan kahramana sonradan verilir.

M["zipkin"] = dict(kavra: yumruğun ortası, yon: yumruğun içinden uca doğru, alt, ust: kavradığı yerden dibe ve uca kaç
birim, dur=(x, y, yön): ayakta dururken dibin yerdeki yeri ve zıpkının yönü). Ağırlığı bütünüyle sağ eldedir; insan.py
el pozlarını zıpkının yönüyle okur. Renkleri dokunun altına eklenen şeride boyanır.
"""
import numpy as np

from cekirdek import birim

SERIT = 96  # dokuya eklenen satır
YAN = 8  # sapın köşe sayısı


def dip(z):
    """Dinlenme pozunda zıpkının dibi."""
    return np.array(z["kavra"], float) - birim(np.array(z["yon"], float)) * z["alt"]


def _boya(w):
    """Üstte sap (dipten uca), altta kemik uç; ikisi de soldan sağa uzar."""
    r = np.random.default_rng(7)

    def gurultu(h, a, b):
        """Enine b, boyuna a adım arayla yumuşak benek."""
        n = r.random((h // b + 2, w // a + 2))
        y, x = np.mgrid[0:h, 0:w] / np.array([b, a])[:, None, None]
        i, j = y.astype(int), x.astype(int)
        y, x = y - i, x - j
        return (n[i, j] * (1 - x) + n[i, j + 1] * x) * (1 - y) + (n[i + 1, j] * (1 - x) + n[i + 1, j + 1] * x) * y
    h = SERIT // 2
    x = np.linspace(0, 1, w)[None]
    damar = gurultu(h, 90, 3) * 0.6 + gurultu(h, 25, 6) * 0.4
    sap = np.array([0.36, 0.27, 0.19]) * (0.62 + 0.75 * damar)[..., None]
    y = np.arange(h)[:, None]
    for a, b in ((0.44, 0.6), (0.93, 1.0), (0.0, 0.025)):  # deri sargılar
        ic = (x >= a) & (x <= b)
        cizgi = 0.5 + 0.5 * np.cos((np.arange(w)[None] + y * 0.35) * 2 * np.pi / 13)
        deri = np.array([0.27, 0.17, 0.11]) * (0.6 + 0.75 * cizgi)[..., None] * (0.85 + 0.3 * damar)[..., None]
        sap = np.where(ic[..., None], deri, sap)
    lif = gurultu(h, 60, 5) * 0.5 + gurultu(h, 14, 8) * 0.5
    kemik = np.array([0.86, 0.75, 0.56]) * (0.78 + 0.34 * lif)[..., None]
    kemik *= 1 - np.array([0.38, 0.46, 0.55]) * (np.clip(1 - x / 0.3, 0, 1) ** 1.5)[..., None]  # kökü koyu
    kemik *= (0.8 + 0.2 * np.minimum(1, np.abs(y - h / 2) / (h * 0.3)))[..., None]  # kenarı açık, sırtı koyu
    return np.clip(np.concatenate([kemik, sap]), 0, 1)  # blender'da satırlar alttan başlar


def ekle(model, adlar, W, z):
    """Zıpkını modele, ağırlığını el_R'ye ekler."""
    import bmesh
    import bpy
    me = model.data
    dugum = next(n for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE")
    w, h = dugum.image.size
    T = np.empty(w * h * 4, np.float32)
    dugum.image.pixels.foreach_get(T)
    yeni = np.ones((h + SERIT, w, 4), np.float32)
    yeni[SERIT:] = T.reshape(h, w, 4)
    yeni[:SERIT, :, :3] = _boya(w)
    im = bpy.data.images.new("renk_zipkin", w, h + SERIT)
    im.colorspace_settings.name = dugum.image.colorspace_settings.name
    im.pixels.foreach_set(yeni.ravel())
    im.pack()
    dugum.image = im
    H = h + SERIT
    uv = me.uv_layers.active.data
    U = np.empty(len(uv) * 2, np.float32)
    uv.foreach_get("uv", U)
    U[1::2] = (U[1::2] * h + SERIT) / H
    uv.foreach_set("uv", U)

    o, d = np.array(z["kavra"], float), birim(np.array(z["yon"], float))
    e1 = birim(np.cross(d, (0, 0, 1.0)))
    e2 = np.cross(d, e1)
    boy = z["alt"] + z["ust"]
    uc = 0.36  # kemik ucun boyu
    bm = bmesh.new()
    bm.from_mesh(me)
    n0 = len(bm.verts)
    kat = bm.loops.layers.uv.active
    nokta = lambda t, a, b: bm.verts.new(o + d * (t - z["alt"]) + e1 * a + e2 * b)  # noqa: E731

    def yuz(v, r, ters=False):
        if ters:
            v, r = v[::-1], r[::-1]
        for u in ((0, 1, 2), (0, 2, 3)):
            f = bm.faces.new([v[i] for i in u])
            f.smooth = True
            for l, i in zip(f.loops, u):
                l[kat].uv = ((2 + r[i][0] * (w - 4)) / w, r[i][1] * SERIT / H)

    # sap: hafif eğri, boğumlu; dibi ve başı sargılı
    L = boy - uc + 0.05
    halkalar = [(0.0, 0.012), (0.012, 0.027), (0.05, 0.027), (0.06, 0.021), (0.24, 0.0225), (0.42, 0.02), (0.438, 0.021), (0.445, 0.026),
                (0.595, 0.026), (0.603, 0.02), (0.75, 0.0205), (0.925, 0.0185), (0.932, 0.026), (0.99, 0.026), (1.0, 0.012)]
    onceki = None
    for t, r in halkalar:
        s = 0.009 * np.sin(t * 9 + 0.6)
        simdi = [nokta(t * L, s + r * np.cos(a), 0.6 * s + r * np.sin(a)) for a in np.arange(YAN) * 2 * np.pi / YAN]
        if onceki:
            for i in range(YAN):
                j = (i + 1) % YAN
                a, b = 0.53 + 0.44 * i / YAN, 0.53 + 0.44 * (i + 1) / YAN
                yuz([onceki[1][i], onceki[1][j], simdi[j], simdi[i]], [(onceki[0], a), (onceki[0], b), (t, b), (t, a)])
        onceki = (t, simdi)

    # kemik uç: ortası kalın, kenarı keskin, geriye bakan dişli
    kenar = [(0.0, 0.0, 0.016), (0.02, 0.0, 0.024), (-0.02, 0.06, 0.068), (0.075, 0.075, 0.04), (0.13, 0.12, 0.03), (0.1, 0.14, 0.057),
             (0.19, 0.19, 0.036), (0.215, 0.21, 0.027), (0.19, 0.225, 0.047), (0.27, 0.27, 0.025), (uc, uc, 0.0)]  # (kenarın yeri, sırtın yeri, en)
    for on in (1, -1):
        sirt = [nokta(boy - uc + b, 0, on * 0.021 * min(1, (1.02 - b / uc) * 1.5)) for _, b, _ in kenar]
        for s in (1, -1):
            dis = [nokta(boy - uc + a - (0.012 if s < 0 and 0 < i < 10 else 0), s * e, 0) for i, (a, _, e) in enumerate(kenar)]
            for i in range(len(kenar) - 1):
                k = [(min(max(kenar[m][n] / uc, 0), 1), 0.25 + s * c) for m, n, c in ((i, 1, 0), (i, 0, 0.21), (i + 1, 0, 0.21), (i + 1, 1, 0))]
                yuz([sirt[i], dis[i], dis[i + 1], sirt[i + 1]], k, ters=on * s < 0)

    # başından sarkan iki deri ip
    for yon, bo in ((e1, 0.17), (birim(e2 - e1 * 0.4), 0.13)):
        yan = np.cross(d, yon)
        onceki = None
        for t in (0, 0.5, 1):
            p = o + d * (L * 0.945 - z["alt"] - t * bo) + yon * (0.024 + 0.03 * np.sin(t * 2.2))
            simdi = [p + yan * g * 0.007 * (1 - 0.6 * t) for g in (-1, 1)]
            if onceki:
                for ters in (False, True):
                    yuz([bm.verts.new(x) for x in (*onceki, *simdi[::-1])], [(0.5, 0.6), (0.5, 0.62), (0.52, 0.62), (0.52, 0.6)], ters)
            onceki = simdi
    bm.to_mesh(me)
    bm.free()
    me.update()
    E = np.zeros((len(me.vertices) - n0, len(adlar)))
    E[:, adlar.index("el_R")] = 1
    return adlar, np.r_[W, E]
