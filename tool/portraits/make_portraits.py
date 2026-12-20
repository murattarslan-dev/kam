"""Kahraman profil portrelerini üretir (Murat 20 Ara).

Kural: portre kare; YÜZ ortada, çevresinde her yandan %10 boşluk kalır.
Taç, boynuz, saç ve kanat yüzü küçültmez, kadraj dışına taşabilir. Kaynak, ortak
klasördeki yüksek çözünürlüklü kesik görsel; yoksa paketteki kademe görseli.

Kullanım: python3 tool/portraits/make_portraits.py [anahtar ...]
Yeni kahraman: HEAD'e yüz kutusunu (kademe görseline oranla x0, x1, y0, y1)
ve varsa SOURCE'a kesik görseli ekle, çalıştır, sonucu gözle denetle.
"""
import os
import sys

from PIL import Image

REPO = os.path.join(os.path.dirname(__file__), '..', '..')
ANIM = '/mnt/project-files/anim'
OUT = 320
MARGIN = 0.10
# Elle işaretlenen yüz kutuları dar kaldığı için hepsine ortak pay.
GLOBAL_ZOOM = 1.15

# Kademe görseliyle aynı kadrajlı yüksek çözünürlüklü kesikler.
SOURCE = {
    'yalcuk_1': 'yalcuk/karaay_kesik.png',
    'yalcuk_2': 'yalcuk/yalcuk_kesik.png',
    'yalcuk_3': 'yalcuk/dolunayyalcuk_kesik.png',
    'abra_1': 'abra/golabrasi_kesik.png',
    'abra_2': 'abra/abra_kesik.png',
    'abra_3': 'abra/uluabra_kesik.png',
    'alKarisi_1': 'alkarisi/alkiz_kesik.png',
    'alKarisi_2': 'alkarisi/alkarisi_kesik.png',
    'alKarisi_3': 'alkarisi/ulualbasti_kesik.png',
    'arcura_1': 'arcura/gencarcura_kesik.png',
    'arcura_2': 'arcura/arcura_kesik.png',
    'arcura_3': 'arcura/uluarcura_kesik.png',
    'bayanay_1': 'bayanay/gencbayanay_kesik.png',
    'bayanay_2': 'bayanay/bayanayhatun_kesik.png',
    'bayanay_3': 'bayanay/ulubayanay_kesik.png',
    'dagHani_1': 'daghani/dagiyesi_kesik.png',
    'dagHani_2': 'daghani/daghani_kesik.png',
    'dagHani_3': 'daghani/uludaghan_kesik.png',
    'huma_1': 'huma/akhuma_kesik.png',
    'huma_2': 'huma/huma_kesik.png',
    'huma_3': 'huma/uluhuma_kesik.png',
    'itbarak_1': 'itbarak/itoglan_kesik.png',
    'itbarak_2': 'itbarak/itbarak_kesik.png',
    'itbarak_3': 'itbarak/barakhan_kesik.png',
    'kambar_1': 'kambar/karatay_kesik.png',
    'kambar_2': 'kambar/kambar_kesik.png',
    'kambar_3': 'kambar/kambarata_kesik.png',
    'merkut_1': 'merkut/akmerkut_kesik.png',
    'merkut_2': 'merkut/merkut_kesik.png',
    'merkut_3': 'merkut/gokmerkut_kesik.png',
    'sahmeran_1': 'sahmeran/yilankiz_kesik.png',
    'sahmeran_2': 'sahmeran/sahmeran_kesik.png',
    'sahmeran_3': 'sahmeran/ulusahmeran_kesik.png',
    'semruk_1': 'semruk/kulsemruk_kesik.png',
    'semruk_2': 'semruk/semruk_kesik.png',
    'semruk_3': 'semruk/ulusemruk_kesik.png',
    'talayHan_1': 'talayhan/talayoglu_kesik.png',
    'talayHan_2': 'talayhan/talayhan_kesik.png',
    'talayHan_3': 'talayhan/ulutalayhan_kesik.png',
    'tepegoz_1': 'tepegoz/perioglu_kesik.png',
    'tepegoz_2': 'tepegoz/tepegoz_kesik.png',
    'tepegoz_3': 'tepegoz/demirdev_kesik.png',
    'tulpar_1': 'tulpar/taytulpar_kesik.png',
    'tulpar_2': 'tulpar/tulpar_kesik.png',
    'tulpar_3': 'tulpar/goktulpar_kesik.png',
    'yelbegen_1': 'yelbegen/gencyelbegen_kesik.png',
    'yelbegen_2': 'yelbegen/yelbegen_kesik.png',
    'yelbegen_3': 'yelbegen/yedibasliyelbegen_kesik.png',
    'yutpa_1': 'yutpa/gencyutpa_kesik.png',
    'yutpa_2': 'yutpa/yutpa_kesik.png',
    'yutpa_3': 'yutpa/gunyutanyutpa_kesik.png',
}

# YÜZ kutusu (alından çeneye, yanaktan yanağa; taç, boynuz, saç, kulak, ibik
# ve kanat sayılmaz; çok başlıda öndeki baş): (x0, x1, y0, y1), görsele oranla.
HEAD = {
    'yalcuk_1': (0.37, 0.6, 0.06, 0.16),
    'yalcuk_2': (0.425, 0.535, 0.15, 0.215),
    'yalcuk_3': (0.405, 0.515, 0.155, 0.22),
    'abra_1': (0.23, 0.45, 0.1, 0.25),
    'abra_2': (0.07, 0.27, 0.38, 0.57),
    'abra_3': (0.63, 0.87, 0.15, 0.28),
    'alKarisi_1': (0.44, 0.56, 0.04, 0.14),
    'alKarisi_2': (0.44, 0.57, 0.04, 0.135),
    'alKarisi_3': (0.43, 0.55, 0.045, 0.135),
    'arcura_1': (0.37, 0.53, 0.045, 0.16),
    'arcura_2': (0.4, 0.54, 0.21, 0.33),
    'arcura_3': (0.42, 0.57, 0.19, 0.32),
    'bayanay_1': (0.37, 0.57, 0.08, 0.19),
    'bayanay_2': (0.42, 0.56, 0.1, 0.18),
    'bayanay_3': (0.43, 0.575, 0.155, 0.245),
    'dagHani_1': (0.4, 0.62, 0.06, 0.2),
    'dagHani_2': (0.465, 0.625, 0.085, 0.18),
    'dagHani_3': (0.455, 0.585, 0.055, 0.145),
    'huma_1': (0.23, 0.36, 0.1, 0.215),
    'huma_2': (0.49, 0.665, 0.11, 0.205),
    'huma_3': (0.355, 0.475, 0.26, 0.365),
    'itbarak_1': (0.6, 0.86, 0.09, 0.24),
    'itbarak_2': (0.55, 0.8, 0.1, 0.255),
    'itbarak_3': (0.46, 0.7, 0.06, 0.21),
    'kambar_1': (0.385, 0.485, 0.1, 0.205),
    'kambar_2': (0.42, 0.53, 0.115, 0.2),
    'kambar_3': (0.38, 0.49, 0.12, 0.21),
    'merkut_1': (0.36, 0.585, 0.09, 0.22),
    'merkut_2': (0.525, 0.67, 0.26, 0.37),
    'merkut_3': (0.375, 0.555, 0.315, 0.425),
    'sahmeran_1': (0.42, 0.56, 0.06, 0.175),
    'sahmeran_2': (0.445, 0.575, 0.11, 0.195),
    'sahmeran_3': (0.425, 0.555, 0.135, 0.21),
    'semruk_1': (0.54, 0.81, 0.1, 0.245),
    'semruk_2': (0.45, 0.625, 0.05, 0.17),
    'semruk_3': (0.33, 0.475, 0.26, 0.37),
    'talayHan_1': (0.45, 0.6, 0.105, 0.195),
    'talayHan_2': (0.43, 0.58, 0.1, 0.185),
    'talayHan_3': (0.43, 0.56, 0.13, 0.215),
    'tepegoz_1': (0.39, 0.62, 0.02, 0.21),
    'tepegoz_2': (0.38, 0.56, 0.13, 0.27),
    'tepegoz_3': (0.43, 0.57, 0.01, 0.145),
    'tulpar_1': (0.04, 0.245, 0.1, 0.315),
    'tulpar_2': (0.24, 0.4, 0.21, 0.41),
    'tulpar_3': (0.6, 0.755, 0.16, 0.325),
    'yelbegen_1': (0.515, 0.665, 0.18, 0.315),
    'yelbegen_2': (0.38, 0.505, 0.12, 0.245),
    'yelbegen_3': (0.485, 0.605, 0.095, 0.205),
    'yutpa_1': (0.78, 0.94, 0.36, 0.66),
    'yutpa_2': (0.78, 0.965, 0.24, 0.48),
    'yutpa_3': (0.04, 0.17, 0.4, 0.64),
    'bozkurt_1': (0.745, 0.955, 0.24, 0.545),
    'bozkurt_2': (0.07, 0.29, 0.11, 0.355),
    'bozkurt_3': (0.775, 0.97, 0.1, 0.365),
}

# Gözle düzeltme: (büyütme, x kayması, y kayması; kare kenarına oranla).
ADJUST = {
    'tepegoz_2': (1, 0.1, 0),
    'talayHan_1': (1, 0.12, 0),
    'kambar_2': (1, -0.15, 0),
    'yalcuk_1': (1, 0, 0.05),
    'yalcuk_2': (1.15, 0, 0.06),
    'yalcuk_3': (1.1, -0.38, 0.08),
    'alKarisi_2': (1, -0.2, 0),
    'huma_1': (1.1, -0.08, 0),
    'yutpa_1': (1.1, 0.08, 0),
    'yutpa_2': (1.1, 0.1, 0),
    'tulpar_1': (1, 0, 0.05),
    'semruk_3': (1, -0.05, 0),
    'bozkurt_2': (1, -0.1, 0),
    'huma_2': (1, 0.05, 0),
    'merkut_1': (1, 0.05, 0),
    'merkut_3': (1, 0.05, 0),
    'semruk_1': (1, 0.05, 0),
    'tulpar_3': (1, 0.05, 0),
    'dagHani_2': (1, 0.27, 0),
    'dagHani_3': (1, 0.22, 0),
}


def make(key):
    src = SOURCE.get(key)
    path = (os.path.join(ANIM, src) if src else
            os.path.join(REPO, f'assets/ui/heroes/hero_{key}.webp'))
    im = Image.open(path).convert('RGBA')
    w, h = im.size
    x0, x1, y0, y1 = HEAD[key]
    side = max((x1 - x0) * w, (y1 - y0) * h) / (1 - 2 * MARGIN)
    zoom, dx, dy = ADJUST.get(key, (1, 0, 0))
    side *= zoom * GLOBAL_ZOOM
    cx = (x0 + x1) / 2 * w + dx * side
    cy = (y0 + y1) / 2 * h + dy * side
    box = tuple(round(v) for v in
                (cx - side / 2, cy - side / 2, cx + side / 2, cy + side / 2))
    # Görselin dışına taşan kısım şeffaf kalır (arkada takım zemini görünür).
    out = im.crop(box).resize((OUT, OUT), Image.LANCZOS)
    out.save(os.path.join(REPO, f'assets/ui/heroes/portrait_{key}.webp'),
             quality=88, method=6)


if __name__ == '__main__':
    for k in sys.argv[1:] or HEAD:
        make(k)
