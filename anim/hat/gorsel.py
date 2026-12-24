"""Onaylı görselin kendisini modelin görünen yüzüne işler: rünler, damarlar, gözler görseldeki kadar keskin olur.

  python3 gorsel.py SADE_KLASORU ad KESIK.png [--bak DENEME_KLASORU]

1. Modelin görselle örtüştüğü bakış bulunur (yön, eğim, uzaklık, ölçek): silüetler çakıştırılır.
2. Kalan küçük kaymalar esnek örtüştürmeyle giderilir (SimpleITK, karşılıklı bilgi).
3. O bakıştan bütünüyle görünen yüzler, dokunun üstüne eklenen şeritteki görselden boyanır; kenarlarda eski dokuya karışır.
   Eski dokunun rengi önce görselinkine yaklaştırılır, böylece modelin arkası da aynı tonda kalır.
Kaynak {ad}_yuzsuz.blend'dir (yoksa {ad}.blend ondan kopyalanır), sonuç {ad}.blend'e yazılır.
"""
import argparse
import os

import bpy
import numpy as np
from PIL import Image

from yuz import adim, bitir

ORTA = np.array([0, 0, 1.1])


def izdusum(P, X):
    """Bakışa göre görseldeki yer (x, y) ve yakınlık."""
    y, e, uz, ol, kx, ky = X
    y, e = np.radians([y, e])
    c = np.array([np.cos(e) * np.cos(y), np.cos(e) * np.sin(y), np.sin(e)])
    sag = np.array([-np.sin(y), np.cos(y), 0])
    yuk = np.cross(c, sag)
    q = P - ORTA
    z = q @ c
    w = uz / (uz - z)
    return np.c_[kx + ol * (q @ sag) * w, ky - ol * (q @ yuk) * w, z]


def goz_yeri(X):
    y, e = np.radians(X[:2])
    return ORTA + X[2] * np.array([np.cos(e) * np.cos(y), np.cos(e) * np.sin(y), np.sin(e)])


def bakis_bul(P, A, kaba=8):
    """Modelin silüetini görselinkine oturtan bakış. A: görselin dolu yerleri."""
    from scipy.ndimage import distance_transform_edt
    from scipy.optimize import differential_evolution, minimize
    H, W = A.shape
    a = A[:H // kaba * kaba, :W // kaba * kaba].reshape(H // kaba, kaba, W // kaba, kaba).mean((1, 3)) > 0.5
    uzak = distance_transform_edt(~a)

    def bedel(X):
        i = np.round(izdusum(P, X)[:, :2] / kaba).astype(int)
        ok = (i >= 0).all(1) & (i[:, 0] < a.shape[1]) & (i[:, 1] < a.shape[0])
        if not ok.any():
            return 9
        j, m = i[ok], np.zeros(a.shape, bool)
        m[j[:, 1], j[:, 0]] = True
        m |= np.roll(m, 1, 0) | np.roll(m, 1, 1)
        return -(m & a).sum() / (m | a).sum() + 0.02 * np.minimum(uzak[j[:, 1], j[:, 0]], 20).mean() + 0.5 * (1 - ok.mean())
    ys, xs = np.nonzero(A)
    ol, cx, cy = np.ptp(ys) / np.ptp(P[:, 2]), (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2
    r = differential_evolution(bedel, [(-80, 80), (-10, 30), (3, 12), (ol * 0.75, ol * 1.2), (cx - 200, cx + 200), (cy - 200, cy + 200)], seed=1, maxiter=70, popsize=14)
    r = minimize(bedel, r.x, method="Nelder-Mead", options=dict(maxiter=600))
    print("bakış:", r.x.round(2).tolist(), "örtüşme bedeli", round(float(r.fun), 3))
    return r.x


def ucgen_noktalari(Q, F, pay=1.0):
    """Üçgenlerin içine düşen piksellerin (üçgen no, x, y, ağırlıklar) listesi; pay: kenardan taşma (piksel)."""
    fl, xl, yl, bl = [], [], [], []
    for i, f in enumerate(F):
        q = Q[f][:, :2]
        x0, y0 = np.floor(q.min(0) - pay).astype(int)
        x1, y1 = np.ceil(q.max(0) + pay).astype(int)
        M = np.array([q[1] - q[0], q[2] - q[0]]).T
        d = np.linalg.det(M)
        if abs(d) < 1e-6:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        p = np.c_[X.ravel(), Y.ravel()]
        s = (p + 0.5 - q[0]) @ np.linalg.inv(M).T
        B = np.c_[1 - s.sum(1), s]
        boy = np.array([np.linalg.norm(q[(k + 1) % 3] - q[(k + 2) % 3]) for k in range(3)]) / abs(d)
        ic = (B >= -pay * boy).all(1)
        fl.append(np.full(ic.sum(), i))
        xl.append(p[ic, 0])
        yl.append(p[ic, 1])
        bl.append(B[ic])
    return map(np.concatenate, (fl, xl, yl, bl))


def ornekle(G, x, y):
    """İki yönlü ara değer."""
    x, y = np.clip(x - 0.5, 0, G.shape[1] - 1.001), np.clip(y - 0.5, 0, G.shape[0] - 1.001)
    i, j = x.astype(int), y.astype(int)
    u, v = (x - i)[:, None], (y - j)[:, None]
    return (G[j, i] * (1 - u) + G[j, i + 1] * u) * (1 - v) + (G[j + 1, i] * (1 - u) + G[j + 1, i + 1] * u) * v


def esnek(G, dolu, R, maske, kaba=4, aralik=150):
    """Görseldeki yer = f(modelin çizimindeki yer): B-spline kayma alanı (piksel)."""
    import SimpleITK as sitk
    H, W = maske.shape

    def gri(A, m):
        a = np.where(m, A @ np.array([0.3, 0.55, 0.15]), 1.0)[:H // kaba * kaba, :W // kaba * kaba]
        return sitk.GetImageFromArray(a.reshape(H // kaba, kaba, W // kaba, kaba).mean((1, 3)).astype(np.float32))
    sabit, oynak = gri(R, maske), gri(G, dolu)
    t = sitk.BSplineTransformInitializer(sabit, [max(3, int(s * kaba / aralik)) for s in sabit.GetSize()], 3)
    r = sitk.ImageRegistrationMethod()
    r.SetMetricAsMattesMutualInformation(40)
    r.SetMetricFixedMask(sitk.BinaryDilate(sitk.Cast(sabit < 0.98, sitk.sitkUInt8), [4, 4]))
    r.SetInterpolator(sitk.sitkLinear)
    r.SetOptimizerAsGradientDescent(1.0, 50, 1e-6, 8)
    r.SetOptimizerScalesFromIndexShift()
    r.SetMetricSamplingStrategy(r.RANDOM)
    r.SetMetricSamplingPercentage(0.25, 7)
    r.SetShrinkFactorsPerLevel([2, 1])
    r.SetSmoothingSigmasPerLevel([2, 0.7])
    r.SetInitialTransform(t, True)
    import time
    t0 = time.time()
    r.AddCommand(sitk.sitkIterationEvent, lambda: r.GetOptimizerIteration() % 10 or print(r.GetOptimizerIteration(), round(r.GetMetricValue(), 4), round(time.time() - t0, 1), flush=True))
    son = r.Execute(sabit, oynak)
    alan = sitk.GetArrayFromImage(sitk.TransformToDisplacementField(son, sitk.sitkVectorFloat64, sabit.GetSize())) * kaba
    alan = np.dstack([np.array(Image.fromarray(alan[..., i].astype(np.float32)).resize((W, H), Image.BILINEAR)) for i in (0, 1)])
    print("esnek örtüştürme:", round(r.GetMetricValue(), 3), "en çok kayma", round(float(np.linalg.norm(alan, axis=-1)[maske].max()), 1), "piksel", flush=True)
    return alan


def isle(ad, sade, kesik, bak=None, en=1024, bakis=None, yesil=0.75, dur=0.62, soluk=None):
    yedek, yol = os.path.abspath(f"{sade}/{ad}_yuzsuz.blend"), os.path.abspath(f"{sade}/{ad}.blend")
    if not os.path.exists(yedek):
        bpy.ops.wm.open_mainfile(filepath=yol)
        bpy.ops.wm.save_as_mainfile(filepath=yedek)
    bpy.ops.wm.open_mainfile(filepath=yedek)
    me = bpy.data.objects["sade"].data
    P = np.array([v.co for v in me.vertices])
    F = np.array([f.vertices[:] for f in me.polygons])
    L = np.array([f.loop_indices[:] for f in me.polygons])
    N = np.array([f.normal for f in me.polygons])
    im = next(n.image for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE")
    w, h = im.size
    T = np.array(im.pixels[:], np.float32).reshape(h, w, 4)[..., :3]
    UV = np.array([d.uv for d in me.uv_layers.active.data]) * (w, h)
    G = np.array(Image.open(kesik).convert("RGBA"), np.float32) / 255
    dolu = G[..., 3] > 0.5
    G = G[..., :3]
    rng = np.random.default_rng(0)
    nok = np.r_[np.einsum("fsk,fkd->fsd", rng.dirichlet((1, 1, 1), (len(F), 4)), P[F]).reshape(-1, 3), P]
    X = np.array(bakis) if bakis else bakis_bul(nok, dolu)

    # modelin o bakıştan çizimi: derinlik, renk ve hangi yüzün göründüğü
    H, W = dolu.shape
    Q = izdusum(P, X)
    fi, x, y, B = ucgen_noktalari(Q, F, 0.0)
    ic = (x >= 0) & (y >= 0) & (x < W) & (y < H)
    fi, x, y, B = fi[ic], x[ic], y[ic], B[ic]
    z = (B * Q[F[fi], 2]).sum(1)
    s = np.argsort(z)
    Z, K = np.full((H, W), -9.0), np.full((H, W), -1)
    Z[y[s], x[s]], K[y[s], x[s]] = z[s], fi[s]
    maske = K >= 0
    uvp = (B[..., None] * UV[L[fi]]).sum(1)
    R = np.ones((H, W, 3), np.float32)
    R[y[s], x[s]] = ornekle(T, uvp[:, 0], uvp[:, 1])[s]
    alan = esnek(G, dolu, R, maske)

    # eski dokunun rengi görselinkine yaklaşır (kaydırılmış görselle karşılaştırılarak)
    yy, xx = np.nonzero(maske)
    k = alan[yy, xx]
    hd = ornekle(np.dstack([G, dolu]).astype(np.float32), xx + 0.5 + k[:, 0], yy + 0.5 + k[:, 1])
    a, b = R[yy, xx][hd[:, 3] > 0.99], hd[hd[:, 3] > 0.99, :3]
    gri = lambda c: c[:, 1] - np.maximum(c[:, 0], c[:, 2])  # noqa: E731
    kah = (gri(a) < 0.03) & (gri(b) < 0.06)
    kat = np.median(b[kah], 0) / np.median(a[kah], 0)
    kat[2] = min(kat[2], kat[:2].mean())  # demir maviye kaçmasın
    print("renk çarpanı:", kat.round(2))
    T2 = np.clip(T * kat, 0, 1)
    ye = T2[..., 1] - np.maximum(T2[..., 0], T2[..., 2])  # aşırı yeşil yosun soldurulur, parlayan rün kalır
    m = (adim(-0.03, 0.05, ye) * (1 - adim(0.55, 0.75, T2[..., 1])) * yesil)[..., None]
    T2 = T2 + (T2.mean(-1, keepdims=True) * np.median(b[kah], 0) / np.median(b[kah]) * 0.95 - T2) * m

    if soluk is not None:  # görselde uzakta kaldığı için pusla ağarmış arka bacak öbürünün rengini alır
        mr = np.zeros(T2.shape[:2], bool)
        _, tx, ty, _ = ucgen_noktalari(np.c_[UV[L.ravel()], np.zeros(3 * len(F))], np.arange(3 * len(F)).reshape(-1, 3)[soluk(P[F].mean(1))], 1.5)
        mr[np.clip(ty, 0, h - 1), np.clip(tx, 0, w - 1)] = True
        isik, doy = T2.mean(-1, keepdims=True), np.ptp(T2, -1)[..., None] / np.maximum(T2.max(-1), 0.02)[..., None]
        hedef = np.median(b[kah], 0) / np.median(b[kah], 0).mean() * isik * np.clip(np.median(b[kah]) / np.median(isik[mr]), 0.6, 1.0)
        T2 = np.where(mr[..., None], T2 + (hedef - T2) * (1 - adim(0.25, 0.5, doy)), T2)

    # bütünüyle görünen ve bakışa dönük yüzler
    goz = goz_yeri(X)
    yon = goz - P[F].mean(1)
    don = (N * yon).sum(1) / np.linalg.norm(yon, axis=1)
    gor = np.full(len(F), 1.0)
    on = z > Z[y, x] - 0.012
    say = np.bincount(fi, minlength=len(F))
    gor = np.bincount(fi, on, len(F)) / np.maximum(say, 1)
    kose = Q[F].astype(int)
    kose = np.clip(kose[..., :2], 0, (W - 1, H - 1))
    kz = Q[F][..., 2] > np.stack([Z[kose[:, i, 1], kose[:, i, 0]] for i in range(3)], 1) - 0.03
    sec = (don > 0.12) & (gor > 0.93) & kz.all(1) & (say > 0)
    # köşe ağırlığı: seçilmeyen yüze değen köşede eski renk
    _, tek = np.unique((P / 1e-4).round().astype(np.int64), axis=0, return_inverse=True)
    tek = tek.ravel()
    n = tek.max() + 1
    kv = np.ones(n)
    kv[np.unique(tek[F[~sec]])] = 0
    dv = np.bincount(tek[F].ravel(), np.repeat(don, 3), n) / np.maximum(np.bincount(tek[F].ravel(), minlength=n), 1)
    kv = np.maximum(kv, dur * (np.bincount(tek[F].ravel(), np.repeat(sec, 3), n) / np.maximum(np.bincount(tek[F].ravel(), minlength=n), 1) > 0.7)) * adim(0.12, 0.4, dv)
    # görselin kullanılan yeri şeride sığdırılır
    q = Q[F[sec]][..., :2]
    x0, y0 = q.min((0, 1)) - 4
    x1, y1 = q.max((0, 1)) + 4
    ol = en / (x1 - x0)
    S = int(np.ceil((y1 - y0) * ol))
    dol = lambda p: np.c_[(p[:, 0] - x0) * ol, S - (p[:, 1] - y0) * ol]  # noqa: E731
    D = np.c_[dol(Q[:, :2]), Q[:, 2]]
    sf = np.nonzero(sec)[0]
    fi, x, y, B = ucgen_noktalari(D, F[sf], 1.6)
    ic = (x >= 0) & (y >= 0) & (x < en) & (y < S)
    fi, x, y, B = sf[fi[ic]], x[ic], y[ic], B[ic]
    s = np.argsort(-np.minimum(B.min(1), 0) * -1, kind="stable")  # taşan pikseller önce, içtekiler sonra yazılır
    fi, x, y, B = fi[s], x[s], y[s], B[s]
    Bk = np.clip(B, 0, 1)
    Bk /= Bk.sum(1, keepdims=True)
    uvp = (Bk[..., None] * UV[L[fi]]).sum(1)
    eski = ornekle(T2, uvp[:, 0], uvp[:, 1])
    px, py = (x + 0.5) / ol + x0, (S - y - 0.5) / ol + y0
    k = alan[np.clip(py.astype(int), 0, H - 1), np.clip(px.astype(int), 0, W - 1)]
    yeni = ornekle(np.dstack([G, dolu]).astype(np.float32), px + k[:, 0], py + k[:, 1])
    ag = ((Bk * kv[tek[F[fi]]]).sum(1) * adim(0.9, 1.0, yeni[:, 3]))[:, None]
    Y = np.zeros((S, en, 3), np.float32)
    Y[y, x] = eski * (1 - ag) + yeni[:, :3] * ag
    assert w == en
    UV[L[sec].ravel()] = D[F[sec].ravel(), :2] + (0, h)
    for d, t in zip(me.uv_layers.active.data, UV / (en, h + S)):
        d.uv = t
    im.scale(en, h + S)
    im.pixels = np.dstack([np.concatenate([T2, Y]), np.ones((h + S, en), np.float32)]).ravel().tolist()
    im.pack()
    print("boyanan yüz:", int(sec.sum()), "/", len(F), "doku", en, "x", h + S)
    if bak:
        o = np.concatenate([np.where(dolu[..., None], G, 1), R, np.where(maske[..., None], 0.5, 1) * R + 0], 1)
        kg = ornekle(G, np.tile(np.arange(W) + 0.5, H) + alan[..., 0].ravel(), np.repeat(np.arange(H) + 0.5, W) + alan[..., 1].ravel()).reshape(H, W, 3)
        o[:, 2 * W:] = 0.5 * kg + 0.5 * R
        Image.fromarray((o.clip(0, 1) * 255).astype(np.uint8)).save(f"{bak}/{ad}_ortusme.png")
    bitir(ad, yol, sade, "görsel işlendi")


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("sade")
    a.add_argument("ad")
    a.add_argument("kesik")
    a.add_argument("--bak")
    a.add_argument("--bakis", help="bulunmuş bakış, virgüllü")
    a.add_argument("--soluk", type=float, nargs=2, help="ön sınır x, üst sınır z: bunun gerisindeki soluk arka bacaklar renklenir")
    a = a.parse_args()
    isle(a.ad, a.sade, a.kesik, a.bak, bakis=[float(x) for x in a.bakis.split(",")] if a.bakis else None,
         soluk=(lambda p: (p[:, 0] < a.soluk[0]) & (p[:, 2] < a.soluk[1])) if a.soluk else None)
