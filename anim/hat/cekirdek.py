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
        self.dayak = None  # elde tutulan asanın yere basan ucu
        self.yer = None  # o ucun yerdeki yüksekliği; verilmezse modeldeki yeri
        self.es = None  # öbür el: ikisi bir sapı tutuyorsa bu el onun peşinden gider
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
        self.taban = None
        self.boylu = False  # hareketlerinden birinde gövde büyüyüp küçülüyor; ölçek hepsine yazılır
        self.serbest = ()  # ebeveyninden kopabilen kemikler (elden düşen silah)
        self.olcekli = ()  # görünüp kaybolan kemikler; D["#ad"]: ölçeği, yoksa görünmez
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
        p = {"govde": np.zeros(3), "boy": np.ones(1)}
        for a in self.sira:
            if a not in self.uzuv_kemik:
                p[a] = np.zeros(3)
        for u in self.uzuvlar.values():
            if u.el:
                p[u.ad] = np.r_[(self.bas(u.uc) - self.bas(u.ust)) / u.boy, u.yon0, 0.0]
                if u.dayak is not None:
                    p[u.ad] = np.r_[p[u.ad], 1.0, u.dayak[:2]]
                elif u.es is not None:
                    p[u.ad] = np.r_[p[u.ad], 1.0]
            else:
                p[u.ad] = np.zeros(8)
        return p

    # Uzuv değerleri:
    #   el:   omuza göre yer (kol boyu birimi: ileri, sola, yukarı), elin/silahın yönü, eksen etrafında burulma
    #         eş'li elde ayrıca: bağ (1: öbür elin tuttuğu sapta, modeldeki yerinde durur)
    #         dayak'lı elde (asa) ayrıca: bağ (1: asanın ucu yere basar, yön dünyaya göredir) ve ucun yerdeki yeri (x, y)
    #   ayak: (ileri, sola, yukarı) kayma, topuk kalkışı, parmak eğimi, bağ (1: ayak gövdeyle döner), dışa dönme, yatma
    def _uzuv(self, u, v, D, H):
        g = u.uzay
        if u.el:
            hedef = H[u.ust] + D[g] @ (v[:3] * u.boy)
            yon = D[g] @ birim(v[3:6])
            Duc = yay_donme(D[g] @ u.yon0, yon) @ D[g]
            if v[6]:
                Duc = donme(yon, v[6]) @ Duc
            if u.dayak is not None and v[7] > 1e-3:
                Dy = yay_donme(u.yon0, birim(v[3:6]))
                hedef = hedef + (np.r_[v[8:10], u.dayak[2] if u.yer is None else u.yer] - Dy @ (u.dayak - self.bas(u.uc)) - hedef) * min(v[7], 1)
                Duc = ara_donme(Duc, Dy, min(v[7], 1))
            if u.es is not None and v[7] > 1e-3:
                es = self.uzuvlar[u.es]
                if es.uc not in D:  # sapı tutan el önce yerini bulur
                    H[es.ust] = H[g] + D[g] @ (self.bas(es.ust) - self.bas(g))
                    self._uzuv(es, self.poz_[es.ad], D, H)
                w = min(v[7], 1)
                hedef = hedef + (H[es.uc] + D[es.uc] @ (self.bas(u.uc) - self.bas(es.uc)) - hedef) * w
                Duc = ara_donme(Duc, D[es.uc], w)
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
        """Poz -> her kemiğin dünya dönüşü D ve başı H. fizik: savrulan uçların (yer, hız) durumu.
        D["boy"]: gövdenin bastığı yere göre büyüyüp küçülmesi; D ve H tam boydadır, ölçek yazarken uygulanır."""
        self.poz_ = poz
        D, H = {"boy": float(poz["boy"][0]) if "boy" in poz else 1.0}, {}
        for a in self.sira:
            b, u, e, _ = self.eklem[a]
            if a in H and a in D:
                continue
            if e is None and a != self.kok:  # yere serilen kumaşın kemiği yerinde durur
                H[a], D[a] = b, np.eye(3)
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
            if self.taban is not None and a in self.sallan:  # yere serilen kuyruk zeminin altına inmez
                x, alt = H[a] + D[a] @ (u - b), min(u[2], self.taban) if u[2] > 0 else self.taban
                if x[2] < alt:
                    y, boy = x - H[a], np.linalg.norm(u - b)
                    dik = min(max(alt - H[a][2], -boy), 0.9 * boy)
                    yatay = np.linalg.norm(y[:2]) or 1.0
                    y = np.r_[y[:2] * math.sqrt(boy * boy - dik * dik) / yatay, dik]
                    D[a] = yay_donme(D[a] @ (u - b), y) @ D[a]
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

def gizli_yuzleri_sil(o, isin=48, esik=0.1, iki_yan=False):
    """Kumaşın altında kalıp ancak aralıktan görünen yüzleri atar; hareket ederken üstteki katmanı deliyorlardı.
    iki_yan: yüzü ters dönmüş üçgenler de vardır, arkası görünen kalır."""
    import bmesh
    from mathutils.bvhtree import BVHTree
    bm = bmesh.new()
    bm.from_mesh(o.data)
    agac = BVHTree.FromBMesh(bm)
    alt = math.pi * (3 - math.sqrt(5))
    yon = []
    for i in range(isin):
        z = 1 - 2 * (i + 0.5) / isin
        r = math.sqrt(1 - z * z)
        yon.append(Vector((r * math.cos(alt * i), r * math.sin(alt * i), z)))
    sil = []
    for f in bm.faces:
        for n in (f.normal, -f.normal)[:1 + iki_yan]:
            p = f.calc_center_median() + n * 2e-3
            top = acik = 0.0
            for y in yon:
                k = y.dot(n)
                if k > 0.1:
                    top += k
                    if agac.ray_cast(p, y)[0] is None:
                        acik += k
            if acik >= esik * top:
                break
        else:
            sil.append(f)
    print("gizli yüz:", len(sil), "/", len(bm.faces))
    bmesh.ops.delete(bm, geom=sil, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(o.data)
    bm.free()


def noktalar(model):
    n = len(model.data.vertices)
    P = np.empty(n * 3)
    model.data.vertices.foreach_get("co", P)
    return P.reshape(n, 3)


def agirlik(model, isk, coz=120, us=5, yayilim=0.05, katman=0.045, kirinti=0.006, dar=(), kanat_dis=None, levha=None, kutu=(), ada=None, kumas=()):
    """Gövdenin içinden geçen en kısa yolla ağırlık: gövdeye sarkan kol ya da kanat, dokunmadıkça ona karışmaz.
    kanat_dis=(iç, dış, z): z üstünde, gövdenin ortasından bu kadar yandaki her şey (kanadın sarkan tüyleri) kanada aittir;
    dördüncü değer, iki çift kanadı ayıran çizgidir [(yan, z)...].
    levha: ad -> (orta, dış yön, yarı en, yarı boy, iç sınır[, (yan, sınır)]): kalkan gibi yassı parça; bu dilimin içi ona, dışı başkasına aittir.
    İç sınır (orta, kenar) ikilisi de olabilir: çukur kalkan. Son değer, dilimin bu yandan ötesi için (kalkana değen etek) ayrı iç sınırdır.
    kutu: [(kemik adının başı, en az köşe, en çok köşe)]: kutunun içi yalnız o kemiklere aittir (kanada yakın baş gibi).
    ada: ad -> nokta: gövdeye bağlı olmayan, bu noktaya ortası en yakın büyük parça (kalkan; nokta listesi verilirse her biri) bütünüyle ona aittir;
    ad demet olabilir (omuz, ön kol, el): parça bunların arasında paylaşılır.
    Ağ kapalı olmadığından hesap, içi doldurulmuş küçük küplerde yapılır."""
    from scipy import ndimage
    from scipy.sparse import coo_matrix, diags
    from scipy.sparse.csgraph import connected_components, dijkstra
    from scipy.spatial import cKDTree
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
    yol, duz_ = np.zeros((n, len(adlar))), np.zeros((n, len(adlar)))
    for j, a in enumerate(adlar):
        b, u, _, _ = isk.eklem[a]
        q = ku(b + (u - b) * np.linspace(0, 1, 2 + int(np.linalg.norm(u - b) / h * 1.5))[:, None])
        q = np.unique(no[tuple(en_yakin[:, q[:, 0], q[:, 1], q[:, 2]])])
        m = dijkstra(cizge, directed=False, indices=q, min_only=True)[kose]
        # küp yolu kabadır; yakında düz uzaklık daha doğru
        t = np.clip((P - b) @ (u - b) / max((u - b) @ (u - b), 1e-9), 0, 1)
        duz = np.linalg.norm(P - b - t[:, None] * (u - b), axis=1)
        m = np.where(m < duz * 1.35 + 2 * h, duz, m)
        yol[:, j], duz_[:, j] = np.where(np.isfinite(m), m, 9), duz
    R = np.array([isk.eklem[a][3] for a in adlar])
    W = 1 / (yol / R + 0.08) ** us
    # kol, değdiği eteği ya da gövdeyi peşinden çekmesin: uzvun kendi kalınlığının dışına ağırlık vermez
    en = W.argmax(1)
    for j, a in enumerate(adlar):
        if not a.startswith(("kol", "el_")) and a not in dar:
            continue
        benim = duz_[en == j, j]
        r = max(np.median(benim) if len(benim) > 20 else 0, R[j] * 0.7)
        u = np.clip((duz_[:, j] / r - 1.6) / 0.6, 0, 1)
        W[:, j] *= np.maximum(1 - u * u * (3 - 2 * u), 1e-7)
    levhada = np.zeros(n, bool)
    for a, (orta, yon, en_, boy, sinir, *oteki) in (levha or {}).items():
        d, yon = P - np.array(orta), birim(np.array(yon, float))
        yan = birim(np.cross(yon, (0, 0, 1)))
        if isinstance(sinir, tuple):  # çukur kalkan: iç sınır ortadan kenara doğru geriler
            u = (d @ yan / en_) ** 2 + (d @ np.cross(yan, yon) / boy) ** 2
            sinir = sinir[0] + (sinir[1] - sinir[0]) * np.clip(u, 0, 1)
        if oteki:
            sinir = np.where(d @ yan > oteki[0][0], oteki[0][1], sinir)
        ic = (d @ yon > sinir) & ((d @ yan / en_) ** 2 + (d @ np.cross(yan, yon) / boy) ** 2 < 1)
        W[ic] *= 1e-7
        W[:, adlar.index(a)] = np.where(ic, 1.0, 1e-12)
        levhada |= ic
    ilk = W.copy()
    if kanat_dis:
        ic, dis, alt, *cift = kanat_dis
        u = np.clip((np.abs(P[:, 1]) - ic) / (dis - ic), 0, 1) * np.clip((P[:, 2] - alt) / 0.06, 0, 1)
        for j, a in enumerate(adlar):
            if not a.startswith("kanat"):
                W[:, j] *= np.maximum(1 - u, 1e-7) ** 3
            else:  # karşı yanın kanadı karışmasın
                W[:, j] *= np.where(P[:, 1] * (1 if a.endswith("L") else -1) < -0.05, 1e-7, 1)
                if cift:  # iki çift kanadın arasındaki çizgi: üstü üst çiftin, altı alt çiftin tüyleridir
                    f = (P[:, 2] - np.interp(np.abs(P[:, 1]), *zip(*cift[0]))) * (-1 if a.startswith("kanatb") else 1)
                    W[:, j] *= np.where(np.abs(P[:, 1]) > ic, np.clip(0.5 + f / 0.04, 1e-7, 1), 1)
    for a, az, cok in kutu:
        ic = ((P > az) & (P < cok)).all(1) & ~levhada
        W[ic] = np.where([q.startswith(a) for q in adlar], ilk[ic], 1e-12)
    grup = np.zeros(n, int)  # ağda kendi başına duran parçalar (ada): ağırlığı komşusuna bulaşmaz
    if ada:
        cift_ = np.r_[F[:, :2], F[:, 1:], cKDTree(P).query_pairs(1e-4, output_type="ndarray")]
        _, parca = connected_components(coo_matrix((np.ones(len(cift_)), (cift_[:, 0], cift_[:, 1])), shape=(n, n)), directed=False)
        buyuk = [i for i in range(parca.max() + 1) if (parca == i).sum() > 40]
        for no_, (a, yer) in enumerate(ada.items(), 1):
            ic = np.zeros(n, bool)
            for y in yer if isinstance(yer, list) else [yer]:
                b = min(buyuk, key=lambda i: np.linalg.norm(P[parca == i].mean(0) - y))
                buyuk.remove(b)
                ic |= parca == b
            grup[ic] = no_
            benim = np.isin(adlar, a)
            W[ic] = np.where(benim, ilk[ic] + (1e-12 if isinstance(a, tuple) else 1.0), 1e-12)
            W[np.ix_(~ic, np.isin(adlar, a[1:] if isinstance(a, tuple) else a))] = 1e-12
    W /= W.sum(1, keepdims=True)

    # Kola değen etek ya da göğse yapışan saç ağda birleşik gelir; araları kesilir, yoksa hareket ederken gerilir.
    uyar = uyum(isk, adlar, dar, kumas)
    en = W.argmax(1)
    yuz = np.stack([W[F[:, i]] for i in range(3)]).sum(0).argmax(1)
    yuz = np.where(grup[F[:, 0]] > 0, yuz, kirintilari_kat(P, F, yuz, uyar, kirinti))
    kes_ve_ayir(model, F, yuz, uyar)
    P2 = noktalar(model)
    _, eski = cKDTree(P).query(P2)
    model.data.calc_loop_triangles()
    F = np.empty(len(model.data.loop_triangles) * 3, np.int32)
    model.data.loop_triangles.foreach_get("vertices", F)
    F = F.reshape(-1, 3)
    en, grup = en[eski], grup[eski]
    for i in range(3):  # köşe, bağlı olduğu yüzün parçasına aittir
        ters = ~uyar[en[F[:, i]], yuz]
        en[F[ters, i]] = yuz[ters]
    W = W[eski] * np.where(uyar[en], 1, 1e-9)
    W /= W.sum(1, keepdims=True)
    P, n = P2, len(P2)

    # aynı yerdeki dikiş köşeleri tek köşe sayılır
    ci = cKDTree(P).query_pairs(1e-4, output_type="ndarray")
    ci = ci[uyar[en[ci[:, 0]], en[ci[:, 1]]]]
    k, tek = connected_components(coo_matrix((np.ones(len(ci)), (ci[:, 0], ci[:, 1])), shape=(n, n)), directed=False)
    say = np.bincount(tek, minlength=k)[:, None]
    T = np.stack([np.bincount(tek, W[:, j], k) for j in range(W.shape[1])], 1) / say
    Q = np.stack([np.bincount(tek, P[:, e], k) for e in range(3)], 1) / say
    et = np.zeros(k, int)
    et[tek] = en
    gt = np.zeros(k, int)
    gt[tek] = grup
    # ağ üzerinde yumuşatma: eklemler kırılmadan bükülür
    E = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    boy = np.linalg.norm(P[E[:, 0]] - P[E[:, 1]], axis=1).mean()
    E = tek[E]
    G = coo_matrix((np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(k, k)).tocsr()
    G.data[:] = 1
    G = G + diags((np.asarray(G.sum(1)).ravel() == 0).astype(float))  # yüzü olmayan köşe kendinde kalsın
    G = diags(1 / np.maximum(np.asarray(G.sum(1)).ravel(), 1)) @ G
    for _ in range(int(np.clip((yayilim / boy) ** 2 * 4, 4, 200))):
        T = 0.5 * T + 0.5 * (G @ T)
    # kumaşın içi ile dışı gibi üst üste duran katmanlar birlikte bükülsün, biri ötekini delmesin
    ci = cKDTree(Q).query_pairs(katman, output_type="ndarray")
    ci = ci[uyar[et[ci[:, 0]], et[ci[:, 1]]] & (gt[ci[:, 0]] == gt[ci[:, 1]])]
    g = np.exp(-(np.linalg.norm(Q[ci[:, 0]] - Q[ci[:, 1]], axis=1) / (katman * 0.6)) ** 2)
    K = coo_matrix((np.r_[g, g], (np.r_[ci[:, 0], ci[:, 1]], np.r_[ci[:, 1], ci[:, 0]])), shape=(k, k)).tocsr() + diags(np.ones(k))
    K = diags(1 / np.asarray(K.sum(1)).ravel()) @ K
    for _ in range(4):
        T = K @ T
    W = T[tek]
    kes = np.sort(W, axis=1)[:, -4][:, None]  # oyun köşe başına 4 kemik ister
    W[W < kes] = 0
    W[W < 0.01] = 0
    W /= W.sum(1, keepdims=True)
    return adlar, W


def yere_ser(model, adlar, W, alt, ust, kumas):
    """Yere değen eteğin ucu gövdeyle inip kalkmaz: alt yüksekliğinden aşağısı "yer" kemiğine aittir, ust yüksekliğine doğru gövdeye geçer.
    Gövde çökünce kumaş arada toplanır."""
    u = np.clip((ust - noktalar(model)[:, 2]) / (ust - alt), 0, 1)
    pay = 0.96 * u * u * (3 - 2 * u) * W[:, [a.startswith(kumas) for a in adlar]].sum(1)
    W = np.c_[W * (1 - pay[:, None]), pay]
    W[W < np.sort(W, axis=1)[:, -4][:, None]] = 0
    return [*adlar, "yer"], W / W.sum(1, keepdims=True)


def uyum(isk, adlar, dar, kumas=()):
    """Hangi iki kemik aynı yüzü paylaşabilir. Ön kol, el, silah, kanat ve savrulan parçalar yalnız komşusuyla paylaşır.
    kumas: adı bunlarla başlayan kemikler tek parça kumaşı taşır, araları kesilmez (yerlere değen elbise)."""
    ust = {a: isk.eklem[a][2] for a in isk.sira}

    def soy(a):
        l = [a]
        while ust[l[-1]]:
            l.append(ust[l[-1]])
        return l
    n = len(adlar)
    U = np.ones((n, n), bool)
    ayrik = lambda a: a in dar or a in isk.sallan or a.startswith(("kol", "el_", "kanat", "kuyruk", "parmak"))  # noqa: E731
    for i, a in enumerate(adlar):
        for j, b in enumerate(adlar[:i]):
            if not (ayrik(a) or ayrik(b)):
                continue
            A, B = soy(a), soy(b)
            ortak = next(x for x in A if x in B)
            uzak = A.index(ortak) + B.index(ortak)
            # omuz ve kanat kökü göğse, boyna ve bele yayılır; zincirin kendi halkaları hep uyumludur
            kok = lambda x: x.startswith(("kol1", "kanat1")) or x in isk.sallan and x.endswith("1")  # noqa: E731
            sinir = 3 if ortak in (a, b) and (a.rstrip("0123456789") == b.rstrip("0123456789") or a[-2:] == b[-2:] and "_" in a) \
                else 2 if kok(a) and not ayrik(b) or kok(b) and not ayrik(a) else 1
            U[i, j] = U[j, i] = uzak <= sinir or a.startswith(tuple(kumas)) and b.startswith(tuple(kumas))
    return U


def kirintilari_kat(P, F, yuz, uyar, en_az=0.006):
    """Yanlış parçaya düşmüş küçük adacıklar komşusuna katılır; yoksa hareket ederken havada kalırlar."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    from scipy.spatial import cKDTree
    _, tek = np.unique((P / 1e-4).round().astype(np.int64), axis=0, return_inverse=True)
    T = tek.ravel()[F]
    f = np.arange(len(F))
    E = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1)
    sahip = np.r_[f, f, f]
    s = np.lexsort((E[:, 1], E[:, 0]))
    E, sahip = E[s], sahip[s]
    ayni = (E[1:] == E[:-1]).all(1)
    A, B = sahip[:-1][ayni], sahip[1:][ayni]
    alan = np.linalg.norm(np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]), axis=1)
    orta = P[F].mean(1)
    yuz = yuz.copy()
    for _ in range(6):
        bag = uyar[yuz[A], yuz[B]]
        k, par = connected_components(coo_matrix((np.ones(bag.sum()), (A[bag], B[bag])), shape=(len(F),) * 2), directed=False)
        buyuk = np.bincount(par, alan, k) > en_az * alan.sum()
        kucuk = ~buyuk[par]
        if not kucuk.any() or not buyuk.any():
            break
        _, yakin = cKDTree(orta[~kucuk]).query(orta[kucuk], k=5)
        aday = yuz[~kucuk][yakin]
        pk = par[kucuk]
        for p in np.unique(pk):
            yuz[(par == p)] = np.bincount(aday[pk == p].ravel()).argmax()
    return yuz


def kes_ve_ayir(model, F, yuz, uyar):
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(model.data)
    bm.faces.ensure_lookup_table()
    assert len(bm.faces) == len(F)
    kes = [e for e in bm.edges if len(e.link_faces) == 2
           and not uyar[yuz[e.link_faces[0].index], yuz[e.link_faces[1].index]]]
    if kes:
        bmesh.ops.split_edges(bm, edges=kes)
    print("kesilen kenar:", len(kes))
    bm.to_mesh(model.data)
    bm.free()


# ---------------------------------------------------------------- zemin

def kose_z(isk, P, adlar, W, D, H):
    """Köşelerin o karedeki yüksekliği."""
    z = np.zeros(len(P))
    for j, a in enumerate(adlar):
        w = W[:, j]
        z += w * ((P - isk.bas(a)) @ D[a][2] + H[a][2])
    return z


def gerilenleri_sil(model, isk, P, adlar, W, hareketler, pay=0.14, kat=2.4):
    """Değen iki parça arasında kalıp hareketlerde ip gibi uzayan yüzleri atar."""
    import bmesh
    F = np.array([p.vertices[:] for p in model.data.polygons])
    E = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    ilk = np.linalg.norm(P[E[:, 0]] - P[E[:, 1]], axis=1)
    kotu = np.zeros(len(E), bool)
    for kareler in hareketler:
        for D, H in kareler[::4]:
            X = np.zeros_like(P)
            for j, a in enumerate(adlar):
                v = W[:, j] > 0
                X[v] += W[v, j, None] * ((P[v] - isk.bas(a)) @ D[a].T + H[a])
            kotu |= np.linalg.norm(X[E[:, 0]] - X[E[:, 1]], axis=1) > pay + kat * ilk
    sil = kotu.reshape(3, -1).any(0)
    print("gerilen yüz:", sil.sum(), "/", len(F))
    bm = bmesh.new()
    bm.from_mesh(model.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(sil)[0]], context="FACES_ONLY")
    bm.to_mesh(model.data)
    bm.free()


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


def silahi_ayir(model, adlar, W, kemikler):
    """Düşecek silahın yüzlerini elden ayırır: ek yerindeki köşeler ikilenir, eldeyken fark edilmez. Yeni ağırlıkları verir."""
    import bmesh
    s = [adlar.index(a) for a in kemikler]
    pay = W[:, s].sum(1)
    bm = bmesh.new()
    bm.from_mesh(model.data)
    iz = bm.verts.layers.int.new("eski")
    for i, v in enumerate(bm.verts):
        v[iz] = i
    silah = {f for f in bm.faces if sum(pay[v[iz]] for v in f.verts) > 1.5}
    bmesh.ops.split_edges(bm, edges=[e for e in bm.edges if len({f in silah for f in e.link_faces}) == 2])
    silah_yuz = [f in silah for f in bm.faces]
    bm.verts.index_update()
    eski = np.array([v[iz] for v in bm.verts])
    benim = np.array([any(silah_yuz[f.index] for f in v.link_faces) for v in bm.verts])
    bm.verts.layers.int.remove(iz)
    bm.to_mesh(model.data)
    bm.free()
    W = W[eski].copy()
    diger = [j for j in range(len(adlar)) if j not in s]
    el = adlar.index(next(a for a in adlar if a.startswith("el_") and W[benim][:, adlar.index(a)].sum() > 0))
    for m, cikan, yedek in ((benim, diger, s[0]), (~benim, s, el)):
        A = W[m]
        A[:, cikan] = 0
        A[A.sum(1) < 1e-6, yedek] = 1
        W[m] = A / A.sum(1, keepdims=True)
    return W


def birak(isk, kareler, kemikler, t0, yanas=0.0, dus=0.34, kalin=0.1, uzak=0.0):
    """t0 anında kemikleri (ilki silahın gövdesi) elden bırakır: birlikte döne döne yere iner, bir kez seker, yatık kalır.
    yanas: sapın avuç içinde kalan, modelde olmayan boşluğunu kapatmak için öbür parçaların gövdeye yaklaşması.
    uzak: gövdenin ne kadar yanına düşeceği; verilirse silah öne doğru yatar."""
    isk.serbest = tuple(dict.fromkeys((*isk.serbest, *kemikler)))
    a0, i0 = kemikler[0], round(t0 * FPS)
    D0, H0 = kareler[i0]
    D0, H0 = {a: D0[a].copy() for a in kemikler}, {a: H0[a].copy() for a in kemikler}
    eks = D0[a0] @ (isk.uc(a0) - isk.bas(a0))
    m0 = H0[a0] + eks / 2
    duz = np.array([eks[0], eks[1], 0.0])
    if np.linalg.norm(duz) < 0.3 * np.linalg.norm(eks):
        duz = duz + (np.array([0.5, 0.0, 0.0]) if uzak else np.array([0.0, 0.5 * np.sign(m0[1] or 1), 0.0]))
    Y = yay_donme(eks, duz)
    kay = birim(np.array([0.0, m0[1], 0.0])) * (uzak or 0.12)  # ayağın dışına düşer
    for i in range(i0, len(kareler)):
        u = (i - i0) / FPS / dus
        z = m0[2] + (kalin - m0[2]) * min(u * u, 1)
        if 1 < u < 1.7:
            z += 0.28 * (m0[2] - kalin) * (u - 1) * (1.7 - u)
        R = ara_donme(np.eye(3), Y, YUMUSAK(min(u / 1.1, 1)))
        m = np.array([*(m0 + kay * min(u, 1))[:2], z])
        D, H = kareler[i]
        for a in kemikler:
            D[a] = R @ D0[a]
            H[a] = m + R @ (H0[a] - m0 + (birim(eks) * yanas * min(u * 4, 1) if a != a0 else 0))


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
                pb.location = ters @ Vector(H[a] * D["boy"] - isk.bas(a))
                if isk.boylu:
                    pb.scale = (D["boy"],) * 3
                    pb.keyframe_insert("scale", frame=i)
                pb.keyframe_insert("location", frame=i)
            elif a in isk.serbest:
                pb.location = ters @ Vector(D[e].T @ (H[a] - H[e]) - (isk.bas(a) - isk.bas(e)))
                pb.keyframe_insert("location", frame=i)
            if a in isk.olcekli:
                pb.scale = (max(D.get(f"#{a}", 0.0), 1e-4),) * 3
                pb.keyframe_insert("scale", frame=i)
    iz = arm.animation_data.nla_tracks.new()
    iz.name = ad
    iz.strips.new(ad, 0, act)
    iz.mute = True
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.rotation_quaternion, pb.location, pb.scale = Quaternion(), (0, 0, 0), (1, 1, 1)


def disari(model, arm, yol):
    b = next(x for x in model.material_slots[0].material.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    b.inputs["Metallic"].default_value = 0
    b.inputs["Roughness"].default_value = 1
    for iz in arm.animation_data.nla_tracks:
        iz.mute = False
    bpy.ops.export_scene.gltf(filepath=yol, export_animation_mode="NLA_TRACKS", export_image_format="WEBP",
                              export_image_quality=82, export_optimize_animation_size=True, export_tangents=False)
    print("model:", len(model.data.polygons), "üçgen", os.path.getsize(yol) // 1024, "KB")
