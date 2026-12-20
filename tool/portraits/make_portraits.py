"""Kahraman profil portrelerini üretir (Murat 20 Ara).

KURAL: avatar dairesinde YÜZ, görünen alanın ortadaki %80'inde durur; yani
yüz ile çerçeve arasında her yandan %10 boşluk kalır. Taç, boynuz, saç,
kanat ve boyun yüzü küçültmez, gerekirse kenara taşar.

Oyunda portre (320×320) KamAvatar'da çerçevenin %70'i çapında daireye
basılır; çerçevenin (avatar_frame.png) iç deliği portrenin ~%94'ünü gösterir.
Yüzün en uzun kenarı portrenin FILL (%64) kadarı olunca, yüz deliğin
ortadaki %80'lik dairesine sığar (gözle denetlendi). Hayvan başlarında
gaga/burun dairenin köşesine uzadığı için ADJUST ile biraz daha küçültülür.

Kullanım: python3 tool/portraits/make_portraits.py [anahtar ...]
Yeni kahraman: FACE'e yüz kutusunu (kaynak görsele oranla x0, x1, y0, y1;
alından çeneye, yanaktan yanağa) ve varsa SOURCE'a kesik görseli ekle,
çalıştır, çerçeveli hâlini gözle denetle.
"""
import os
import sys

from PIL import Image

REPO = os.path.join(os.path.dirname(__file__), '..', '..')
ANIM = '/mnt/project-files/anim'
OUT = 320
FILL = 0.64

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

# Yüz kutusu (x0, x1, y0, y1), kaynak görselin genişlik/yüksekliğine oranla.
FACE = {
    'yalcuk_1': (0.3957, 0.5743, 0.0626, 0.1603),
    'yalcuk_2': (0.44, 0.52, 0.1449, 0.2271),
    'yalcuk_3': (0.3438, 0.436, 0.1546, 0.2317),
    'abra_1': (0.2135, 0.4665, 0.1197, 0.2746),
    'abra_2': (0.0376, 0.3024, 0.3931, 0.5979),
    'abra_3': (0.5948, 0.9052, 0.1408, 0.2998),
    'alKarisi_1': (0.4399, 0.5601, 0.0541, 0.1547),
    'alKarisi_2': (0.4064, 0.516, 0.0534, 0.149),
    'alKarisi_3': (0.4469, 0.5331, 0.0548, 0.1533),
    'arcura_1': (0.3526, 0.5335, 0.0364, 0.1769),
    'arcura_2': (0.3814, 0.5586, 0.2182, 0.3563),
    'arcura_3': (0.4171, 0.5729, 0.1896, 0.3391),
    'bayanay_1': (0.3762, 0.5638, 0.0876, 0.1983),
    'bayanay_2': (0.4184, 0.5668, 0.1055, 0.1918),
    'bayanay_3': (0.4427, 0.5694, 0.1677, 0.2582),
    'dagHani_1': (0.4022, 0.6178, 0.0596, 0.1803),
    'dagHani_2': (0.5498, 0.6927, 0.0984, 0.1666),
    'dagHani_3': (0.505, 0.6172, 0.067, 0.133),
    'huma_1': (0.1906, 0.3606, 0.0939, 0.2484),
    'huma_2': (0.4895, 0.7033, 0.1, 0.2245),
    'huma_3': (0.3379, 0.4825, 0.2672, 0.3729),
    'itbarak_1': (0.5805, 0.8608, 0.068, 0.2759),
    'itbarak_2': (0.5133, 0.8367, 0.1009, 0.2924),
    'itbarak_3': (0.4243, 0.7357, 0.0703, 0.232),
    'kambar_1': (0.3718, 0.4982, 0.0921, 0.2053),
    'kambar_2': (0.3899, 0.509, 0.1086, 0.1942),
    'kambar_3': (0.3723, 0.4977, 0.1262, 0.2103),
    'merkut_1': (0.3593, 0.5695, 0.0676, 0.2424),
    'merkut_2': (0.5141, 0.6392, 0.2481, 0.3707),
    'merkut_3': (0.3744, 0.5426, 0.3202, 0.4298),
    'sahmeran_1': (0.4259, 0.5541, 0.0596, 0.1754),
    'sahmeran_2': (0.4539, 0.5661, 0.1149, 0.2026),
    'sahmeran_3': (0.4339, 0.5461, 0.1232, 0.2289),
    'semruk_1': (0.5586, 0.8302, 0.082, 0.2781),
    'semruk_2': (0.4495, 0.6255, 0.0409, 0.1791),
    'semruk_3': (0.3295, 0.4755, 0.2668, 0.3632),
    'talayHan_1': (0.4798, 0.6431, 0.1112, 0.2018),
    'talayHan_2': (0.4295, 0.5805, 0.1052, 0.2022),
    'talayHan_3': (0.4296, 0.5604, 0.1315, 0.234),
    'tepegoz_1': (0.3952, 0.6148, -0.0079, 0.2242),
    'tepegoz_2': (0.4109, 0.5881, 0.1094, 0.2704),
    'tepegoz_3': (0.4243, 0.5757, -0.0098, 0.1454),
    'tulpar_1': (-0.0379, 0.3229, 0.0993, 0.3466),
    'tulpar_2': (0.1818, 0.4409, 0.195, 0.425),
    'tulpar_3': (0.572, 0.8282, 0.1595, 0.3255),
    'yelbegen_1': (0.5099, 0.6701, 0.1796, 0.3348),
    'yelbegen_2': (0.3804, 0.5046, 0.1196, 0.2634),
    'yelbegen_3': (0.4846, 0.6054, 0.1026, 0.2212),
    'yutpa_1': (0.7664, 0.9688, 0.3105, 0.7344),
    'yutpa_2': (0.7701, 1.0041, 0.1926, 0.5513),
    'yutpa_3': (0.0203, 0.1791, 0.3992, 0.6753),
    'bozkurt_1': (0.6931, 1.0069, 0.2171, 0.5898),
    'bozkurt_2': (0.0219, 0.2749, 0.0883, 0.3767),
    'bozkurt_3': (0.7439, 1.0011, 0.0801, 0.3849),
}

# Düzeltme: (FILL çarpanı, x kayması, y kayması; kare kenarına oranla).
ADJUST = {
    'merkut_1': (0.82, 0.03, 0),
    'merkut_2': (0.82, 0.03, 0),
    'merkut_3': (0.82, 0.03, 0),
    'huma_2': (0.86, 0, 0),
    'huma_3': (0.86, 0, 0),
    'semruk_1': (0.86, 0, 0),
    'semruk_2': (0.86, 0, 0),
    'semruk_3': (0.86, 0, 0),
    'tulpar_1': (0.86, 0, 0),
    'tulpar_2': (0.86, 0, 0),
    'tulpar_3': (0.86, 0, 0),
    'bozkurt_1': (0.86, 0.02, 0),
    'bozkurt_2': (0.86, 0, 0),
    'bozkurt_3': (0.86, 0, 0),
    'itbarak_1': (0.86, 0.02, 0),
    'itbarak_2': (0.86, 0, 0),
    'itbarak_3': (0.86, 0, 0),
    'abra_1': (0.86, 0, 0),
    'abra_2': (0.86, 0, 0),
    'abra_3': (0.86, 0, 0),
    'yutpa_1': (0.86, -0.03, 0),
    'yutpa_2': (0.86, 0, 0),
    'yutpa_3': (0.86, 0, 0),
    'huma_1': (0.8, -0.04, 0),
}


def make(key):
    src = SOURCE.get(key)
    path = (os.path.join(ANIM, src) if src else
            os.path.join(REPO, f'assets/ui/heroes/hero_{key}.webp'))
    im = Image.open(path).convert('RGBA')
    w, h = im.size
    x0, x1, y0, y1 = FACE[key]
    fill, dx, dy = ADJUST.get(key, (1, 0, 0))
    side = max((x1 - x0) * w, (y1 - y0) * h) / (FILL * fill)
    cx = (x0 + x1) / 2 * w + dx * side
    cy = (y0 + y1) / 2 * h + dy * side
    box = tuple(round(v) for v in
                (cx - side / 2, cy - side / 2, cx + side / 2, cy + side / 2))
    # Görselin dışına taşan kısım şeffaf kalır (arkada takım zemini görünür).
    out = im.crop(box).resize((OUT, OUT), Image.LANCZOS)
    out.save(os.path.join(REPO, f'assets/ui/heroes/portrait_{key}.webp'),
             quality=88, method=6)


if __name__ == '__main__':
    for k in sys.argv[1:] or FACE:
        make(k)
