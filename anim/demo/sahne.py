# Demo: çapraz savaş alanı, Bozkurt saldırısı + Ak Örtü mucizesi
import math, random, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
W, H = 720, 1280
S = 0.9                     # sprite ölçeği (384 -> 276)
R = 384
ZX, ZY = 192, 237.5          # render içinde zemin noktası
PPU = R / 3.8 * S            # dünya birimi başına piksel (sprite ölçeğinde)
EL = math.radians(35)
def ekran(dx, dy):           # dünya (x,y) -> ekran pikseli farkı
    return dx * PPU, -dy * PPU * math.sin(EL)
cache = {}
KLASOR = {'bozkurt': '/home/user/w', 'semruk': '/home/user/s', 'alkarisi': '/home/user/a'}
import json
META = {(t, y): json.load(open(f'{KLASOR[t]}/iso{y}/meta.json')) for t in KLASOR for y in (72, 252)}
def kare(tur, yon, ad, k):
    key = (tur, yon, ad, k)
    if key not in cache:
        im = Image.open(f'{KLASOR[tur]}/iso{yon}/{ad}/{k:03d}.png').convert('RGBA')
        cache[key] = im.resize((int(R * S), int(R * S)), Image.LANCZOS)
    return cache[key]
N = {'bekleme': 24, 'kosu': 8, 'saldiri': 18, 'darbe': 10, 'olum': 24}
font = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 30)
font2 = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 22)

# arka plan: koyu toprak, merkezde hafif aydınlık elips
yy, xx = np.mgrid[0:H, 0:W]
d = np.sqrt(((xx - W / 2) / (W * 0.75)) ** 2 + ((yy - H * 0.52) / (H * 0.5)) ** 2)
t = np.clip(1 - d, 0, 1)[..., None]
bg = (np.array([28, 20, 16]) * (1 - t) + np.array([78, 72, 44]) * t).astype(np.uint8)
ARKA = Image.fromarray(bg).convert('RGBA')
dr = ImageDraw.Draw(ARKA)
merkez = (W / 2, H * 0.56)
for i in range(-16, 17):     # çapraz zemin çizgileri (izometrik ızgara)
    for sgn in (1, -1):
        a = ekran(i * 0.9 - 8 * sgn * 0, 0)
        p0 = [merkez[0] + c for c in ekran(i * 0.9, -15)]
        p1 = [merkez[0] + c for c in ekran(i * 0.9, 15)]
        q0 = [merkez[0] + c for c in ekran(-15, i * 0.9)]
        q1 = [merkez[0] + c for c in ekran(15, i * 0.9)]
    dr.line([(merkez[0] + ekran(i * 0.9, -15)[0], merkez[1] + ekran(i * 0.9, -15)[1]),
             (merkez[0] + ekran(i * 0.9, 15)[0], merkez[1] + ekran(i * 0.9, 15)[1])], fill=(95, 74, 52, 90), width=1)
    dr.line([(merkez[0] + ekran(-15, i * 0.9)[0], merkez[1] + ekran(-15, i * 0.9)[1]),
             (merkez[0] + ekran(15, i * 0.9)[0], merkez[1] + ekran(15, i * 0.9)[1])], fill=(95, 74, 52, 90), width=1)

def dunya_ekran(x, y):
    a, b = ekran(x, y)
    return merkez[0] + a, merkez[1] + b

class Kahraman:
    def __init__(s, ad, x, y, yon, faz, tur='bozkurt'):
        s.tur = tur
        s.ad, s.ev, s.x, s.y, s.yon, s.evyon = ad, (x, y), x, y, yon, yon
        s.hareket, s.k, s.faz, s.olu = 'bekleme', 0, faz, False
    def oynat(s, h):
        s.hareket, s.k = h, 0
    def adim(s):
        n = META[(s.tur, s.yon)]['hareketler'][s.hareket]['kare'] if s.hareket != 'kosu' else 8
        s.k += 1
        if s.k >= n:
            if s.hareket in ('bekleme', 'kosu'):
                s.k = 0
            elif s.hareket == 'olum':
                s.k = n - 1
            else:
                s.hareket, s.k = 'bekleme', 0
    def resim(s):
        k = s.k
        if s.hareket == 'bekleme':
            k = (s.k + s.faz) % 24
        return kare(s.tur, s.yon, s.hareket, k + 1)

U = (math.cos(math.radians(72)), math.sin(math.radians(72)))
V = (-U[1], U[0])
def yer(a, b):
    return a * U[0] + b * V[0], a * U[1] + b * V[1]
biz = [Kahraman('B1', *yer(-2.7, 0), 72, 0), Kahraman('B2', *yer(-5.0, -1.5), 72, 8, 'semruk'),
       Kahraman('B3', *yer(-4.6, 1.5), 72, 16, 'alkarisi')]
onlar = [Kahraman('R1', *yer(2.7, 0), 252, 4), Kahraman('R2', *yer(5.0, 1.5), 252, 12, 'semruk'),
         Kahraman('R3', *yer(4.6, -1.5), 252, 20, 'alkarisi')]
herkes = biz + onlar
olaylar = []      # (kare, fonksiyon)
yazi = {'metin': '', 'alt': ''}
sis = {'g': 0.0, 'hedef': 0.0}
sarsinti = {'n': 0}

frames = []
ATESLER = []     # [x, y, vx, vy, kalan, hedef]
KIVILCIM = []    # [x, y, vx, vy, omur]
def topu(r, renk):
    yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
    d = np.sqrt(xx ** 2 + yy ** 2) / r
    a = np.clip(1 - d, 0, 1) ** 1.6
    im = np.zeros((2 * r + 1, 2 * r + 1, 4), np.uint8)
    im[..., 0], im[..., 1], im[..., 2] = renk
    im[..., 3] = (a * 255).astype(np.uint8)
    return Image.fromarray(im)
RENK = {'ates': ((255, 110, 20), (255, 235, 150), (255, 180, 60)),
        'lanet': ((200, 20, 60), (255, 170, 190), (230, 60, 110))}
TOPLAR = {k: (topu(50, v[0]), topu(24, v[1]), topu(6, v[2])) for k, v in RENK.items()}
def ates_ciz(img):
    for a in ATESLER:
        TOP_DIS, TOP_IC, _ = TOPLAR[a[6]]
        x, y = a[0], a[1]
        for i in range(5):       # iz
            tx, ty = x - a[2] * i * 0.35, y - a[3] * i * 0.35
            sc = 1 - i * 0.17
            t = TOP_DIS.resize((int(101 * sc), int(101 * sc)))
            img.alpha_composite(t, (int(tx - t.width / 2), int(ty - t.height / 2)))
        img.alpha_composite(TOP_IC, (int(x - 24), int(y - 24)))
    for k in KIVILCIM:
        KIV = TOPLAR[k[5]][2]
        img.alpha_composite(KIV if k[4] > 3 else KIV.resize((8, 8)), (int(k[0] - 6), int(k[1] - 6)))
def ates_adim():
    for a in list(ATESLER):
        a[0] += a[2]; a[1] += a[3]; a[4] -= 1
        if random.random() < 0.6:
            KIVILCIM.append([a[0], a[1], random.uniform(-3, 3), random.uniform(-4, 1), random.randint(4, 8), a[6]])
        if a[4] <= 0:
            ATESLER.remove(a)
            for _ in range(26):
                aci = random.uniform(0, 2 * math.pi); h = random.uniform(3, 11)
                KIVILCIM.append([a[0], a[1], h * math.cos(aci), h * math.sin(aci) * 0.7 - 2, random.randint(6, 12), a[6]])
            if a[5] is not None:
                a[5]()
    for k in list(KIVILCIM):
        k[0] += k[2]; k[1] += k[3]; k[3] += 0.4; k[4] -= 1
        if k[4] <= 0:
            KIVILCIM.remove(k)
def golge(img, x, y):
    sh = Image.new('RGBA', (150, 56), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse((0, 0, 150, 56), fill=(0, 0, 0, 110))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)), (int(x - 75), int(y - 28)))

# sis dokusu: bir kez üretilir, kaydırılır
rng = np.random.default_rng(3)
def gurultu(w, h, olcek):
    z = rng.random((h // olcek + 2, w // olcek + 2))
    return np.array(Image.fromarray((z * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)) / 255.0
SIS = (0.55 * gurultu(W * 2, H, 90) + 0.3 * gurultu(W * 2, H, 40) + 0.15 * gurultu(W * 2, H, 16))

def sis_katmani(f, g):
    cx, cy = dunya_ekran(*yer(-4.0, 0))
    yy, xx = np.mgrid[0:H, 0:W]
    m = np.exp(-(((xx - cx) / 330) ** 2 + ((yy - cy + 80) / 260) ** 2))
    off = int(f * 2) % W
    n = SIS[:, off:off + W]
    a = np.clip((n - 0.25) * 1.6, 0, 1) * m * g * 210
    lay = np.zeros((H, W, 4), np.uint8)
    lay[..., :3] = (236, 252, 245)
    lay[..., 3] = a.astype(np.uint8)
    return Image.fromarray(lay)

def ciz(f):
    img = ARKA.copy()
    for h in sorted(herkes, key=lambda h: -h.y - h.x):   # uzaktakiler önce
        sx, sy = dunya_ekran(h.x, h.y)
        golge(img, sx, sy)
        sp = h.resim()
        if sis['g'] > 0.05 and h in biz:      # sisin içindekiler soluk ve beyazımsı
            arr = np.array(sp).astype(np.float32)
            g = sis['g']
            arr[..., :3] = arr[..., :3] * (1 - 0.35 * g) + 235 * 0.35 * g
            arr[..., 3] *= (1 - 0.35 * g)
            sp = Image.fromarray(arr.astype(np.uint8))
        img.alpha_composite(sp, (int(sx - ZX * S), int(sy - ZY * S)))
    ates_ciz(img)
    if sis['g'] > 0.01:
        img.alpha_composite(sis_katmani(f, sis['g']))
    if sarsinti['n'] > 0:
        dx = random.choice((-6, 6)); sarsinti['n'] -= 1
        img = img.transform(img.size, Image.AFFINE, (1, 0, dx, 0, 1, 0))
    dr = ImageDraw.Draw(img)
    if yazi['metin']:
        dr.text((W / 2, 70), yazi['metin'], font=font, fill=(235, 205, 140), anchor='mm')
        dr.text((W / 2, 110), yazi['alt'], font=font2, fill=(225, 215, 195), anchor='mm')
    return img.convert('RGB')

def kos(h, hedefx, hedefy, nkare, sonra=None):
    sx, sy = h.x, h.y
    def bas():
        h.oynat('kosu')
    def ad(i):
        def f():
            h.x = sx + (hedefx - sx) * i / nkare
            h.y = sy + (hedefy - sy) * i / nkare
        return f
    return bas, [ad(i) for i in range(1, nkare + 1)]

zaman = []      # her kare için yapılacaklar listesi
def ekle(f, fn):
    while len(zaman) <= f:
        zaman.append([])
    zaman[f].append(fn)

def saldiri(bas, A, T, metin, alt, darbe_olum=False, iska=False):
    """A koşar, saldırır; vuruş karesinde T darbe alır; A geri döner. Bitiş karesini döndürür."""
    ax, ay = A.ev
    dx, dy = T.x - ax, T.y - ay
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    dur = 1.75                         # saldırının hamlesiyle birlikte ısırık hedefe değer
    stx, sty = T.x - ux * dur, T.y - uy * dur
    nk = 10
    f = bas
    ekle(f, lambda: yazi.update(metin=metin, alt=alt))
    ekle(f, lambda: (setattr(A, 'yon', A.evyon), A.oynat('kosu')))
    for i in range(1, nk + 1):
        ekle(f + i, (lambda i: lambda: (setattr(A, 'x', ax + (stx - ax) * i / nk), setattr(A, 'y', ay + (sty - ay) * i / nk)))(i))
    f += nk + 1
    ekle(f, lambda: A.oynat('saldiri'))
    vur = f + 9                         # saldırı 10. karesi
    if iska:
        ekle(vur, lambda: yazi.update(alt='Ak Örtü saldırıyı yuttu: ıska!'))
    elif darbe_olum:
        ekle(vur, lambda: (T.oynat('olum'), sarsinti.update(n=4)))
    else:
        ekle(vur, lambda: (T.oynat('darbe'), sarsinti.update(n=3)))
    f += 18
    geri = (A.evyon + 180) % 360
    ekle(f, lambda: (setattr(A, 'yon', geri), A.oynat('kosu')))
    for i in range(1, nk + 1):
        ekle(f + i, (lambda i: lambda: (setattr(A, 'x', stx + (ax - stx) * i / nk), setattr(A, 'y', sty + (ay - sty) * i / nk)))(i))
    f += nk + 1
    ekle(f, lambda: (setattr(A, 'yon', A.evyon), A.oynat('bekleme')))
    return f + 6

def ates(bas, A, T, metin, alt, olum=False, iska=False):
    """A yerinden ateş püskürtür; ateş topları hedefe uçar, ilki değince T darbe alır."""
    f = bas
    ekle(f, lambda: yazi.update(metin=metin, alt=alt))
    ekle(f, lambda: A.oynat('saldiri'))
    m = META[(A.tur, A.yon)]['hareketler']['saldiri']
    vk = m['vurus_karesi']
    ax, ay = m['agiz_noktasi']
    tur = 'lanet' if A.tur == 'alkarisi' else 'ates'
    adet = 2 if A.tur == 'alkarisi' else 4
    for j in range(adet):
        def firlat(j=j):
            sx, sy = dunya_ekran(A.x, A.y)
            x0, y0 = sx - ZX * S + ax * S, sy - ZY * S + ay * S
            tx, ty = dunya_ekran(T.x, T.y)
            ty -= 70
            n = 9
            if iska:
                vurdu = (lambda: yazi.update(alt='Ak Örtü saldırıyı yuttu: ıska!')) if j == 0 else None
            else:
                vurdu = (lambda: (T.oynat('olum' if olum else 'darbe'), sarsinti.update(n=4))) if j == 0 else None
            ATESLER.append([x0, y0, (tx - x0) / n, (ty - y0) / n, n, vurdu, tur])
        ekle(f + vk - 1 + j * 2, firlat)
    return f + 30

f = 14
f = saldiri(f, biz[0], onlar[1], 'Bozkurt saldırıyor', 'koşar, ısırır; rakip vuruş anında sarsılır')
f = ates(f, biz[1], onlar[2], 'Semruk ateş püskürtüyor', 'yerinden saldırır, alev hedefe uçar')
f = ates(f, biz[2], onlar[0], 'Al Karısı lanet fırlatıyor', 'elindeki kızıl ateşi savurur')
f = saldiri(f, onlar[0], biz[2], 'Rakip Bozkurt', 'karşı taraftan aynı saldırı')
f = ates(f, onlar[1], biz[0], 'Rakip Semruk', 'önden görünüşüyle ateş')
ekle(f, lambda: yazi.update(metin='Mucize: Ak Örtü', alt='beyaz sis bizim tarafı örter'))
for i in range(16):
    ekle(f + i, (lambda i: lambda: sis.update(g=(i + 1) / 16))(i))
f += 24
f = ates(f, onlar[2], biz[1], 'Ak Örtü altında', "rakip Al Karısı'nın laneti sise dalar", iska=True)
for i in range(12):
    ekle(f + i, (lambda i: lambda: sis.update(g=1 - (i + 1) / 12))(i))
f += 14
f = ates(f, biz[1], onlar[0], 'Son darbe: Semruk', 'rakip Bozkurt alevler içinde düşer', olum=True)
toplam = f + 18
for fr in range(toplam):
    for fn in (zaman[fr] if fr < len(zaman) else []):
        fn()
    frames.append(ciz(fr))
    for h in herkes:
        h.adim()
    ates_adim()
os.makedirs('/home/user/demo/kare', exist_ok=True)
for i, im in enumerate(frames):
    im.save(f'/home/user/demo/kare/{i:04d}.jpg', quality=88)
print('kare', len(frames))
