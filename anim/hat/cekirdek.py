"""3D hattın gövdeden bağımsız çekirdeği: ağırlık, poz çözücü, ikincil hareket, zemin, GLB.

Gövde türleri (insan.py, dortayak.py, kus.py) eklem listesini ve hareketleri verir; burası her kare için
kemik dönüşlerini hesaplar. Eksenler: +X ileri, +Y sol, +Z yukarı; açılar derece.

Eklem: ad -> (baş, uç, ebeveyn, kalınlık). Kalınlık uzvun yaklaşık yarıçapıdır; ağırlık dağılımını belirler.
Kemik açısı (eğ, yatır, çevir): eğ + geriye/burun yukarı, yatır + sağa yatma, çevir + sola dönme.
"""
import math
import os

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

FPS = 30
ALT = 4  # yay hesabında kare başına alt adım


# ---------------------------------------------------------------- dönüşler

def donme(eksen, derece):
    x, y, z = eksen
    a = math.radians(derece)
    c, s, k = math.cos(a), math.sin(a), 1 - math.cos(a)
    return np.array([[c + x * x * k, x * y * k - z * s, x * z * k + y * s],
                     [y * x * k + z * s, c + y * y * k, y * z * k - x * s],
                     [z * x * k - y * s, z * y * k + x * s, c + z * z * k]])


def aci3(v):
    """(eğ, yatır, çevir): önce eğilir, sonra yatar, en son döner."""
    return donme((0, 0, 1), v[2]) @ donme((1, 0, 0), v[1]) @ donme((0, -1, 0), v[0])


def birim(v):
    n = np.linalg.norm(v)
    return v / n if n > 1e-9 else np.array([1.0, 0, 0])


def yay_donme(a, b):
    """a yönünü b yönüne en kısa yoldan çeviren dönüş."""
    a, b = birim(a), birim(b)
    v, c = np.cross(a, b), float(a @ b)
    if c < -0.9999:
        dik = birim(np.cross(a, (0, 0, 1) if abs(a[2]) < 0.9 else (0, 1, 0)))
        return donme(dik, 180)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def ara_donme(A, B, u):
    if u <= 0:
        return A
    if u >= 1:
        return B
    q = Matrix(A.tolist()).to_quaternion().slerp(Matrix(B.tolist()).to_quaternion(), u)
    return np.array(q.to_matrix())


def cerceve(u, ipucu):
    """u yönünde, ipucuna bakan dik eksen takımı."""
    u = birim(u)
    n = birim(np.cross(u, ipucu))
    return np.stack([u, n, np.cross(u, n)], 1)


# ---------------------------------------------------------------- geçiş eğrileri

YUMUSAK = lambda u: u * u * (3 - 2 * u)            # noqa: E731
CIK = lambda u: 1 - (1 - u) ** 3                    # hızlı başlar, yavaşlayarak durur  # noqa: E731
DAL = lambda u: u ** 2.4                            # yavaş başlar, hızlanarak çarpar   # noqa: E731
DUZ = lambda u: u                                   # noqa: E731


def ara_poz(anahtar, t):
    """Anahtarlar arasında geçiş. Son pozu None olan hareket bir önceki pozda kalır."""
    for (t0, a, _), (t1, b, egri) in zip(anahtar, anahtar[1:]):
        if t <= t1:
            break
    if b is None:
        return a
    u = egri(min(max((t - t0) / (t1 - t0), 0), 1))
    return {k: a[k] + (b[k] - a[k]) * u for k in a}


# ---------------------------------------------------------------- iskelet

class Uzuv:
    """İki kemikli kol ya da bacak. uc: el/ayak kemiği; tarak: varsa topuk ile parmak arası kemik.
    ip: dirsek/diz ipucu, dinlenme pozunda eklem düz duruyorsa kullanılır."""

    def __init__(self, ad, ust, alt, uc, uzay, ip, tarak=None, el=False):
        self.ad, self.ust, self.alt, self.uc, self.uzay, self.tarak, self.el = ad, ust, alt, uc, uzay, tarak, el
        self.ip = np.array(ip, float)


class Iskelet:
    def __init__(self, eklem, uzuvlar, sallan, yay):
        """sallan: kemik -> (frekans, sönüm): ucu gerçek ataletle savrulur (kuyruk, saç, tüy, etek).
        yay: kemik ya da uzuv -> (frekans, sönüm): poz değerini hafifçe geriden izler."""
        self.eklem = {a: (np.array(b, float), np.array(u, float), e, r) for a, (b, u, e, r) in eklem.items()}
        self.sira = list(eklem)
        self.kok = self.sira[0]
        self.uzuvlar = {u.ad: u for u in uzuvlar}
        self.sallan, self.yay = sallan, yay
        self.uzuv_kemik = {}
        for u in uzuvlar:
            for k in (u.ust, u.alt, u.tarak, u.uc):
                if k:
                    self.uzuv_kemik[k] = u
            A, B, C = self.bas(u.ust), self.bas(u.alt), self.bas(u.tarak or u.uc)
            d = birim(C - A)
            sap = (B - A) - ((B - A) @ d) * d
            u.boy1, u.boy2 = np.linalg.norm(B - A), np.linalg.norm(C - B)
            u.boy = u.boy1 + u.boy2
            u.ip0 = birim(sap) if np.linalg.norm(sap) > 0.12 * u.boy else birim(u.ip - (u.ip @ d) * d)
            u.yon0 = birim(self.uc(u.uc) - self.bas(u.uc))

    def bas(self, a):
        return self.eklem[a][0]

    def uc(self, a):
        return self.eklem[a][1]

    def bos(self):
        """Dinlenme pozu: modelin kendi duruşu."""
        p = {"govde": np.zeros(3)}
        for a in self.sira:
            if a not in self.uzuv_kemik:
                p[a] = np.zeros(3)
        for u in self.uzuvlar.values():
            if u.el:
                p[u.ad] = np.r_[(self.bas(u.uc) - self.bas(u.ust)) / u.boy, u.yon0, 0.0]
            else:
                p[u.ad] = np.zeros(8)
        return p

    # Uzuv değerleri:
    #   el:   omuza göre yer (kol boyu birimi: ileri, sola, yukarı), elin/silahın yönü, eksen etrafında burulma
    #   ayak: (ileri, sola, yukarı) kayma, topuk kalkışı, parmak eğimi, bağ (1: ayak gövdeyle döner), dışa dönme, yatma
    def _uzuv(self, u, v, D, H):
        g = u.uzay
        if u.el:
            hedef = H[u.ust] + D[g] @ (v[:3] * u.boy)
            yon = D[g] @ birim(v[3:6])
            Duc = yay_donme(D[g] @ u.yon0, yon) @ D[g]
            if v[6]:
                Duc = donme(yon, v[6]) @ Duc
            uzak = np.linalg.norm(v[:3] - (self.bas(u.uc) - self.bas(u.ust)) / u.boy)
            k = YUMUSAK(min(uzak / 0.7, 1))
            ip = D[g] @ (u.ip0 * (1 - k) + birim(u.ip) * k)
            Dt = None
        else:
            kok = self.kok
            yer = self.bas(u.uc) + v[:3]
            hedef = yer + (H[kok] + D[kok] @ (yer - self.bas(kok)) - yer) * v[5]
            taban = ara_donme(np.eye(3), D[kok], v[5]) @ donme((0, 0, 1), v[6]) @ donme((1, 0, 0), v[7])
            Duc = taban @ donme((0, 1, 0), v[4])
            ip = ara_donme(np.eye(3), D[g], 0.5 + 0.5 * v[5]) @ donme((0, 0, 1), v[6] * 0.5) @ u.ip0
            Dt = None
            if u.tarak:
                Dt = taban @ donme((0, 1, 0), v[3])
                hedef = hedef + Dt @ (self.bas(u.tarak) - self.bas(u.uc))
            elif v[3]:
                Duc = Duc @ donme((0, 1, 0), v[3])
        A = H[u.ust]
        fark = hedef - A
        d = np.linalg.norm(fark)
        yon = birim(fark)
        # uzuv tam gerilmez; ulaşamadığı hedefe doğru uzanır
        d = min(max(d, abs(u.boy1 - u.boy2) * 1.05 + 1e-4), u.boy * 0.995)
        c = (u.boy1 ** 2 + d * d - u.boy2 ** 2) / (2 * u.boy1 * d)
        yan = birim(ip - (ip @ yon) * yon)
        eklem = A + yon * (u.boy1 * c) + yan * (u.boy1 * math.sqrt(max(0, 1 - c * c)))
        son = A + yon * d
        A0, B0, C0 = self.bas(u.ust), self.bas(u.alt), self.bas(u.tarak or u.uc)
        D[u.ust] = cerceve(eklem - A, yan) @ cerceve(B0 - A0, u.ip0).T
        D[u.alt] = cerceve(son - eklem, yan) @ cerceve(C0 - B0, u.ip0).T
        H[u.alt] = eklem
        if u.tarak:
            D[u.tarak], H[u.tarak] = Dt, son
            H[u.uc] = son + Dt @ (self.bas(u.uc) - self.bas(u.tarak))
        else:
            H[u.uc] = son
        D[u.uc] = Duc

    def coz(self, poz, fizik=None, dt=0.0):
        """Poz -> her kemiğin dünya dönüşü D ve başı H. fizik: savrulan uçların (yer, hız) durumu."""
        D, H = {}, {}
        for a in self.sira:
            b, u, e, _ = self.eklem[a]
            if a in H and a in D:
                continue
            if e is None:
                H[a] = b + poz["govde"]
                D[a] = aci3(poz[a])
                continue
            H[a] = H[e] + D[e] @ (b - self.bas(e))
            uz = self.uzuv_kemik.get(a)
            if uz:
                self._uzuv(uz, poz[uz.ad], D, H)
                continue
            D[a] = D[e] @ aci3(poz[a])
            if fizik is not None and a in self.sallan:
                w, z = self.sallan[a]
                w *= 2 * math.pi
                hedef = H[a] + D[a] @ (u - b)
                x, v = fizik.get(a, (hedef, np.zeros(3)))
                v = v + (w * w * (hedef - x) - 2 * z * w * v) * dt
                x = x + v * dt
                boy = np.linalg.norm(u - b)
                x = H[a] + birim(x - H[a]) * boy
                # en çok 65 derece savrulur
                fizik[a] = (x, v)
                D[a] = yay_donme(D[a] @ (u - b), x - H[a]) @ D[a]
        return D, H

    def oynat(self, sure, dongu, kaynak):
        """Hareketin kare listesi: her karede (D, H)."""
        poz = kaynak if callable(kaynak) else (lambda t: ara_poz(kaynak, t))
        n = round(sure * FPS)
        adet = n * ALT
        dt = 1 / FPS / ALT
        hedef = [poz(min(i * dt, sure)) for i in range(adet + 1)]
        # değer yayları
        tur = 3 if dongu else 1
        for k in hedef[0]:
            f = self.yay.get(k) or self.yay.get(k.rsplit("_", 1)[0])
            if not f:
                continue
            w, z = 2 * math.pi * f[0], f[1]
            S = np.array([h[k] for h in hedef])
            x, v = S[0].copy(), np.zeros(S.shape[1])
            for tr in range(tur):
                for i in range(adet + 1):
                    if tr == tur - 1:
                        hedef[i] = {**hedef[i], k: x.copy()} if i == 0 or k not in hedef[i] else hedef[i]
                        hedef[i][k] = x.copy()
                    if i < adet:
                        v = v + (w * w * (S[i] - x) - 2 * z * w * v) * dt
                        x = x + v * dt
            if not dongu:  # sonda yay tam hedefe oturur, beklemeye geçiş zıplamaz
                s = min(12 * ALT, adet // 3)
                for i in range(adet - s, adet + 1):
                    u = YUMUSAK((i - adet + s) / s)
                    hedef[i][k] = hedef[i][k] + (S[i] - hedef[i][k]) * u
        fizik = {}
        kareler = []
        for tr in range(tur):
            for i in range(adet + 1):
                c = self.coz(hedef[i], fizik, dt if (i or tr) else 0.0)
                if tr == tur - 1 and i % ALT == 0:
                    kareler.append(c)
                if dongu and i == adet - 1 and tr < tur - 1:
                    break
        if dongu:
            kareler[-1] = kareler[0]
        else:
            # savrulan uçlar son karelerde yerine oturur
            D1, _ = self.coz(hedef[-1])
            s = min(12, n // 3)
            for i in range(n - s, n + 1):
                D, H = kareler[i]
                u = YUMUSAK((i - n + s) / s)
                for a in self.sallan:
                    e = self.eklem[a][2]
                    yerel = ara_donme(D[e].T @ D[a], D1[e].T @ D1[a], u)
                    D[a] = D[e] @ yerel
                    H[a] = H[e] + D[e] @ (self.bas(a) - self.bas(e))
        return kareler


# ---------------------------------------------------------------- ağırlık

def noktalar(model):
    n = len(model.data.vertices)
    P = np.empty(n * 3)
    model.data.vertices.foreach_get("co", P)
    return P.reshape(n, 3)


def agirlik(model, isk, coz=120, us=5, yayilim=0.05):
    """Gövdenin içinden geçen en kısa yolla ağırlık: gövdeye sarkan kol ya da kanat, dokunmadıkça ona karışmaz.
    Ağ kapalı olmadığından hesap, içi doldurulmuş küçük küplerde yapılır."""
    from scipy import ndimage
    from scipy.sparse import coo_matrix, diags
    from scipy.sparse.csgraph import dijkstra
    P = noktalar(model)
    n = len(P)
    model.data.calc_loop_triangles()
    F = np.empty(len(model.data.loop_triangles) * 3, np.int32)
    model.data.loop_triangles.foreach_get("vertices", F)
    F = F.reshape(-1, 3)
    mn = P.min(0)
    h = (P.max(0) - mn).max() / coz
    boyut = np.ceil((P.max(0) - mn) / h).astype(int) + 5
    ku = lambda q: np.clip(((q - mn) / h).round().astype(int) + 2, 0, boyut - 1)  # noqa: E731
    dolu = np.zeros(boyut, bool)
    A, B, C = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]
    adim = max(2, int(np.ceil(np.percentile(np.linalg.norm(np.r_[B - A, C - A, C - B], axis=1), 99.5) / h * 1.3)))
    for i in range(adim + 1):
        for j in range(adim + 1 - i):
            q = ku(A + (B - A) * (i / adim) + (C - A) * (j / adim))
            dolu[q[:, 0], q[:, 1], q[:, 2]] = True
    dolu = ndimage.binary_fill_holes(dolu)
    for e in range(3):  # dikiş yerlerindeki deliklerden boş kalan içi kesit kesit doldur
        for i in range(boyut[e]):
            s = [slice(None)] * 3
            s[e] = i
            dolu[tuple(s)] = ndimage.binary_fill_holes(dolu[tuple(s)])
    no = -np.ones(boyut, np.int64)
    I = np.argwhere(dolu)
    no[dolu] = np.arange(len(I))
    sat, sut, uz = [], [], []
    for d in [(a, b, c) for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1) if (a, b, c) > (0, 0, 0)]:
        k = no[tuple((I + d).T)]
        var = k >= 0
        sat.append(np.nonzero(var)[0])
        sut.append(k[var])
        uz.append(np.full(var.sum(), h * math.sqrt(sum(x * x for x in d))))
    cizge = coo_matrix((np.concatenate(uz), (np.concatenate(sat), np.concatenate(sut))), shape=(len(I),) * 2).tocsr()
    en_yakin = ndimage.distance_transform_edt(~dolu, return_distances=False, return_indices=True)
    kose = ku(P)
    kose = no[tuple(en_yakin[:, kose[:, 0], kose[:, 1], kose[:, 2]])]
    adlar = [a for a in isk.sira if isk.eklem[a][3] > 0]
    W = np.zeros((n, len(adlar)))
    for j, a in enumerate(adlar):
        b, u, _, r = isk.eklem[a]
        q = ku(b + (u - b) * np.linspace(0, 1, 2 + int(np.linalg.norm(u - b) / h * 1.5))[:, None])
        q = np.unique(no[tuple(en_yakin[:, q[:, 0], q[:, 1], q[:, 2]])])
        m = dijkstra(cizge, directed=False, indices=q, min_only=True)[kose]
        # küp yolu kabadır; yakında düz uzaklık daha doğru
        t = np.clip((P - b) @ (u - b) / max((u - b) @ (u - b), 1e-9), 0, 1)
        duz = np.linalg.norm(P - b - t[:, None] * (u - b), axis=1)
        m = np.where(m < duz * 1.35 + 2 * h, duz, m)
        W[:, j] = 1 / (np.where(np.isfinite(m), m, 9) / r + 0.08) ** us
    W /= W.sum(1, keepdims=True)
    # ağ üzerinde yumuşatma: eklemler kırılmadan bükülür (aynı yerdeki dikiş köşeleri birlikte)
    _, tek = np.unique((P / 1e-4).round().astype(np.int64), axis=0, return_inverse=True)
    tek = tek.ravel()
    k = tek.max() + 1
    say = np.bincount(tek, minlength=k)[:, None]
    T = np.stack([np.bincount(tek, W[:, j], k) for j in range(W.shape[1])], 1) / say
    E = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    boy = np.linalg.norm(P[E[:, 0]] - P[E[:, 1]], axis=1).mean()
    E = tek[E]
    G = coo_matrix((np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(k, k)).tocsr()
    G.data[:] = 1
    G = diags(1 / np.maximum(np.asarray(G.sum(1)).ravel(), 1)) @ G
    for _ in range(int(np.clip((yayilim / boy) ** 2 * 4, 4, 200))):
        T = 0.5 * T + 0.5 * (G @ T)
    W = T[tek]
    kes = np.sort(W, axis=1)[:, -4][:, None]  # oyun köşe başına 4 kemik ister
    W[W < kes] = 0
    W[W < 0.01] = 0
    W /= W.sum(1, keepdims=True)
    return adlar, W


# ---------------------------------------------------------------- zemin

def kose_z(isk, P, adlar, W, D, H):
    """Köşelerin o karedeki yüksekliği."""
    z = np.zeros(len(P))
    for j, a in enumerate(adlar):
        w = W[:, j]
        z += w * ((P - isk.bas(a)) @ D[a][2] + H[a][2])
    return z


def zemine_oturt(isk, P, adlar, W, kareler, bas_kare, pay=0.015):
    """[bas_kare] sonrasında gövde yere gömülüyorsa tam değecek kadar kaldırılır."""
    P, W = P[::2], W[::2]
    kaldir = [0.0] * len(kareler)
    for i in range(bas_kare, len(kareler)):
        D, H = kareler[i]
        z = kose_z(isk, P, adlar, W, D, H)
        kaldir[i] = max(0.0, -pay - float(np.percentile(z, 0.3)))
    for i in range(bas_kare, len(kareler)):
        u = min(1, (i - bas_kare + 1) / 3)
        for a in kareler[i][1]:
            kareler[i][1][a] = kareler[i][1][a] + np.array([0, 0, kaldir[i] * u])


# ---------------------------------------------------------------- Blender'a yazma

def blender_iskeleti(isk):
    bpy.ops.object.armature_add(location=(0, 0, 0))
    arm = bpy.context.object
    arm.name = "iskelet"
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    eb.remove(eb[0])
    for a in isk.sira:
        k = eb.new(a)
        k.head, k.tail = Vector(isk.bas(a)), Vector(isk.uc(a))
    for a in isk.sira:
        if isk.eklem[a][2]:
            eb[a].parent = eb[isk.eklem[a][2]]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def bagla(model, arm, adlar, W):
    for j, a in enumerate(adlar):
        g = model.vertex_groups.new(name=a)
        for i in np.nonzero(W[:, j])[0]:
            g.add([int(i)], float(W[i, j]), "REPLACE")
    model.parent = arm
    model.modifiers.new("iskelet", "ARMATURE").object = arm


def yaz(arm, isk, ad, kareler):
    """Kareleri anahtar olarak yazar; uzuvlar ve kök kemik yer de değiştirir."""
    arm.animation_data_create()
    act = bpy.data.actions.new(ad)
    act.use_fake_user = True
    arm.animation_data.action = act
    for a in isk.sira:
        pb = arm.pose.bones[a]
        pb.rotation_mode = "QUATERNION"
        M = pb.bone.matrix_local.to_3x3()
        ters = M.inverted()
        e = isk.eklem[a][2]
        once = None
        for i, (D, H) in enumerate(kareler):
            yerel = D[a] if e is None else D[e].T @ D[a]
            q = (ters @ Matrix(yerel.tolist()) @ M).to_quaternion()
            if once is not None:
                q.make_compatible(once)
            once = q
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=i)
            if e is None:
                pb.location = ters @ Vector(H[a] - isk.bas(a))
                pb.keyframe_insert("location", frame=i)
    iz = arm.animation_data.nla_tracks.new()
    iz.name = ad
    iz.strips.new(ad, 0, act)
    iz.mute = True
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.rotation_quaternion, pb.location = Quaternion(), (0, 0, 0)


def disari(model, arm, yol):
    b = next(x for x in model.material_slots[0].material.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    b.inputs["Metallic"].default_value = 0
    b.inputs["Roughness"].default_value = 1
    for iz in arm.animation_data.nla_tracks:
        iz.mute = False
    bpy.ops.export_scene.gltf(filepath=yol, export_animation_mode="NLA_TRACKS", export_image_format="WEBP",
                              export_image_quality=82, export_optimize_animation_size=True, export_tangents=False)
    print("model:", len(model.data.polygons), "üçgen", os.path.getsize(yol) // 1024, "KB")
