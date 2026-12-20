"""Kahraman profil portrelerini üretir (Murat 20 Ara).

Kural: portre kare; başın kutusu (boynuzlar/taç dahil, çok başlılarda tüm
başlar) ortada, çevresinde her yandan %10 boşluk kalır. Kaynak, ortak
klasördeki yüksek çözünürlüklü kesik görsel; yoksa paketteki kademe görseli.

Kullanım: python3 tool/portraits/make_portraits.py [anahtar ...]
Yeni kahraman: HEAD'e baş kutusunu (kademe görseline oranla x0, x1, y0, y1)
ve varsa SOURCE'a kesik görseli ekle, çalıştır, sonucu gözle denetle.
"""
import os
import sys

from PIL import Image

REPO = os.path.join(os.path.dirname(__file__), '..', '..')
ANIM = '/mnt/project-files/anim'
OUT = 320
MARGIN = 0.10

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

# Baş kutusu: (x0, x1, y0, y1), görselin genişlik/yüksekliğine oranla.
HEAD = {
    'yalcuk_1': (0.28, 0.68, 0, 0.165),
    'yalcuk_2': (0.35, 0.57, 0.01, 0.215),
    'yalcuk_3': (0.36, 0.58, 0, 0.21),
    'abra_1': (0.17, 0.45, 0.01, 0.25),
    'abra_2': (0.02, 0.31, 0.27, 0.58),
    'abra_3': (0.45, 0.9, 0, 0.33),
    'alKarisi_1': (0.4, 0.62, 0, 0.15),
    'alKarisi_2': (0.38, 0.62, 0, 0.14),
    'alKarisi_3': (0.4, 0.6, 0, 0.14),
    'arcura_1': (0.32, 0.6, 0, 0.15),
    'arcura_2': (0.33, 0.64, 0.15, 0.35),
    'arcura_3': (0.37, 0.62, 0.14, 0.34),
    'bayanay_1': (0.33, 0.62, 0, 0.19),
    'bayanay_2': (0.36, 0.62, 0, 0.2),
    'bayanay_3': (0.38, 0.6, 0.1, 0.25),
    'dagHani_1': (0.3, 0.68, 0, 0.25),
    'dagHani_2': (0.38, 0.62, 0.01, 0.2),
    'dagHani_3': (0.4, 0.62, 0, 0.22),
    'huma_1': (0.22, 0.4, 0.02, 0.22),
    'huma_2': (0.38, 0.66, 0, 0.18),
    'huma_3': (0.36, 0.62, 0.2, 0.38),
    'itbarak_1': (0.52, 0.88, 0, 0.24),
    'itbarak_2': (0.45, 0.82, 0, 0.25),
    'itbarak_3': (0.4, 0.7, 0, 0.2),
    'kambar_1': (0.37, 0.53, 0.08, 0.2),
    'kambar_2': (0.38, 0.6, 0.07, 0.22),
    'kambar_3': (0.35, 0.58, 0.06, 0.22),
    'merkut_1': (0.32, 0.58, 0, 0.24),
    'merkut_2': (0.5, 0.68, 0.16, 0.36),
    'merkut_3': (0.3, 0.55, 0.25, 0.45),
    'sahmeran_1': (0.36, 0.62, 0.02, 0.17),
    'sahmeran_2': (0.37, 0.62, 0, 0.17),
    'sahmeran_3': (0.35, 0.6, 0, 0.17),
    'semruk_1': (0.42, 0.82, 0.02, 0.26),
    'semruk_2': (0.19, 0.63, 0, 0.25),
    'semruk_3': (0.12, 0.52, 0.24, 0.45),
    'talayHan_1': (0.43, 0.62, 0.03, 0.2),
    'talayHan_2': (0.38, 0.6, 0, 0.22),
    'talayHan_3': (0.33, 0.6, 0.04, 0.24),
    'tepegoz_1': (0.38, 0.62, 0, 0.21),
    'tepegoz_2': (0.35, 0.55, 0.12, 0.3),
    'tepegoz_3': (0.4, 0.6, 0, 0.17),
    'tulpar_1': (0.03, 0.32, 0, 0.33),
    'tulpar_2': (0.23, 0.48, 0.13, 0.42),
    'tulpar_3': (0.58, 0.8, 0.14, 0.33),
    'yelbegen_1': (0.35, 0.7, 0.14, 0.33),
    'yelbegen_2': (0.25, 0.75, 0.03, 0.3),
    'yelbegen_3': (0.4, 0.62, 0, 0.22),
    'yutpa_1': (0.73, 0.96, 0.1, 0.72),
    'yutpa_2': (0.7, 0.97, 0.05, 0.55),
    'yutpa_3': (0.02, 0.3, 0.25, 0.68),
    'bozkurt_1': (0.73, 0.98, 0.12, 0.56),
    'bozkurt_2': (0.05, 0.3, 0, 0.38),
    'bozkurt_3': (0.7, 0.98, 0, 0.38),
}

# Gözle düzeltme: (büyütme, x kayması, y kayması; kare kenarına oranla).
ADJUST = {
    'abra_1': (1.3, 0, -0.05),
    'abra_2': (1.45, -0.03, 0.02),
    'arcura_1': (1.2, 0, 0),
    'arcura_2': (1.15, 0, 0),
    'arcura_3': (1.25, 0, 0),
    'itbarak_1': (1.35, 0, 0),
    'itbarak_2': (1.35, 0, 0),
    'itbarak_3': (1.35, 0, 0),
    'kambar_1': (1.45, 0, -0.02),
    'merkut_1': (1.3, 0, 0),
    'merkut_2': (1.3, 0, 0),
    'merkut_3': (1.3, 0, 0),
    'semruk_2': (1.05, 0, 0),
    'semruk_3': (1.2, -0.04, 0),
    'tulpar_1': (1.3, 0, 0),
    'tulpar_2': (1.3, 0, 0),
    'tulpar_3': (1.3, 0, 0),
    'yelbegen_1': (1.2, -0.03, 0),
    'bozkurt_1': (1.2, 0, 0),
    'bozkurt_3': (1.2, 0, 0),
    'alKarisi_1': (1.1, 0, 0),
    'alKarisi_2': (1.1, 0, 0),
    'alKarisi_3': (1.1, 0, 0),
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
    side *= zoom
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
