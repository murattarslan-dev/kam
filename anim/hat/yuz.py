"""TRELLIS'in yanlış çıkardığı yüzü onaylı görselden modele geri işler (Tepegöz'ün tek gözü iki göze dönmüştü).

  python3 yuz.py SADE_KLASORU KAYNAK_KLASORU tepegoz_1 ...

Yüz bölgesine önden görselin kendisi izdüşürülür. Tek gözlüde göz çukurları düzlenir, gözün yeri hafifçe kabartılır.
"""
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

# yatay: (modelde y, görselde x) ; dikey: (modelde z, görselde y), önden görünüşte. ort: y değerlerinin sayıldığı orta (yoksa modelin ortası)
# arka: ((uç, uç, yarıçap)..., dokunulmayacak kutu, renk): modelin arkasındaki boyalı gölge açılır.
# cevre: görselde yüzün sınırı (çokgen). ten, sac: modelde rengi düzeltilecek yerler.
# derin: ağız içi gibi yüzün gerisinde kalan yerler için izdüşüm derinliği. tum: bütün dokunun renk çarpanı ya da 3x3 renk karışımı; doygun, zit: renk doygunluğu ve koyuluk. kor: gövdenin önünde parlak yarıkların işleneceği yükseklik aralığı.
# tekgoz: görselde gözün yeri. kazanc: verilmezse görselin rengi modelinkine yaklaştırılır.
def orten(yon, merkez, orta, olcek, r, ayna=-1, **ek):
    """Görselin bir parçasını modelin bir noktasına düz oturtan yama. olcek: görselin kaç pikseli bir metre, ayna=1: soldan sağa çevrilir."""
    a, b = np.radians(yon)
    sag, yuk = np.array([-np.sin(a), np.cos(a), 0]), np.array([-np.sin(b) * np.cos(a), -np.sin(b) * np.sin(a), np.cos(b)])
    d, m = 0.05, np.array(merkez, float)
    return dict(yon=yon, nokta=[(m, orta), (m + d * sag, (orta[0] - ayna * d * olcek, orta[1])), (m + d * yuk, (orta[0], orta[1] - d * olcek))], orta=orta, r=r, **ek)


def cift(taraf, eksen, noktalar, **ek):
    """Başın görselde görünen yanını kendisine, aynadaki eşini öbür yanına işleyen iki yama.
    taraf: (sola derece, yukarı) bakış; eksen: başın ortasından geçen (nokta, yön), yerde."""
    o, d = (np.array(q, float) for q in eksen)
    d /= np.linalg.norm(d)
    n = np.array([-d[1], d[0]])
    yan = 1 if np.array([np.cos(np.radians(taraf[0])), np.sin(np.radians(taraf[0]))]) @ n > 0 else -1

    def ay(p):
        p = np.array(p, float)
        p[:2] -= 2 * ((p[:2] - o) @ n) * n
        return tuple(p)
    y2 = 2 * np.degrees(np.arctan2(d[1], d[0])) - taraf[0]
    return [dict(yon=(a, taraf[1]), nokta=[(f(p), q) for p, q in noktalar], yari=((*o, 0), (*(s * yan * n), 0)), **ek)
            for a, f, s in ((taraf[0], tuple, 1), (y2, ay, -1))]


YUZ = {
    "tepegoz_1": dict(dosya="tepegoz/perioglu_kaynak.jpg", tekgoz=(950, 406), yatay=[(-0.147, 778), (0.147, 1065)],
                      dikey=[(2.0, 211), (1.717, 481), (1.637, 545)]),
    "tepegoz_2": dict(dosya="tepegoz/tepegoz_kaynak.jpg", tekgoz=(928, 456), yatay=[(-0.108, 792), (0.111, 1011)],
                      dikey=[(1.788, 313), (1.603, 509), (1.53, 570)]),
    "tepegoz_3": dict(dosya="tepegoz/demirdev_kaynak.jpg", tekgoz=(860, 295), yatay=[(-0.008, 758), (0.188, 962)], ort=0.0,
                      dikey=[(2.0, 154), (1.83, 339), (1.762, 401)]),
    "dagHani_1": dict(dosya="daghani/dagiyesi_kaynak.jpg", kazanc=1.0, yatay=[(-0.11, 693), (0.01, 777), (0.1, 902)],
                      dikey=[(1.885, 258), (1.77, 392), (1.705, 474), (1.66, 508)]),
    "dagHani_2": dict(dosya="daghani/daghani_kaynak.jpg", kazanc=1.0, yatay=[(-0.08, 836), (0.047, 932), (0.16, 1012)],
                      dikey=[(1.79, 307), (1.75, 346), (1.705, 402), (1.655, 449)], ten=[(-0.05, -0.42, 0.86, 0.16), (-0.02, 0.48, 0.86, 0.17)]),
    "dagHani_3": dict(dosya="daghani/uludaghan_kaynak.jpg", kazanc=1.0, yatay=[(-0.085, 818), (0.012, 919), (0.113, 995)],
                      dikey=[(1.815, 268), (1.772, 322), (1.71, 380), (1.66, 423)], ten=[(0.17, 0.58, 0.9, 0.2), (0.04, -0.37, 0.85, 0.14)]),
    "sahmeran_1": dict(dosya="sahmeran/yilankiz_kaynak.jpg", kazanc=1.0, ort=0.0, yatay=[(-0.12, 765), (-0.085, 800), (-0.035, 842), (0.02, 896), (0.058, 940)],
                       dikey=[(1.905, 250), (1.805, 348), (1.748, 425), (1.71, 453), (1.655, 497)],
                       ten=[(0.15, -0.2, 1.2, 0.45), (0.0, 0.0, 1.55, 0.3)], ten_renk=((0.8, 0.6, 0.46), 0.74, 0.55)),
    "sahmeran_2": dict(dosya="sahmeran/sahmeran_kaynak.jpg", kazanc=1.0, ort=0.0, yatay=[(0.02, 820), (0.048, 874), (0.102, 925), (0.15, 958), (0.19, 980)],
                       dikey=[(1.785, 345), (1.737, 415), (1.685, 488), (1.655, 523), (1.605, 577)],
                       ten=[(0.1, -0.35, 1.3, 0.3), (0.15, 0.45, 1.3, 0.35), (0.05, 0.1, 1.5, 0.25)], ten_renk=((0.8, 0.6, 0.44), 0.74, 0.74),
                       cevre=[(815, 330), (990, 330), (982, 480), (950, 512), (932, 556), (900, 574), (830, 520)],
                       sac=[(-0.6, -0.06, 0.95, 1.9), (-0.6, 0.02, 1.3, 1.74)]),
    "sahmeran_3": dict(dosya="sahmeran/ulusahmeran_kaynak.jpg", kazanc=1.0, ort=0.0, yatay=[(-0.09, 777), (-0.045, 815), (0.0, 857), (0.045, 896), (0.09, 938)],
                       dikey=[(1.69, 392), (1.645, 433), (1.59, 503), (1.56, 541)], sac=[(-0.8, 0.0, 0.95, 1.8)]),
    "arcura_1": dict(dosya="arcura/gencarcura_kaynak.jpg", kazanc=1.0, ort=0.0, yatay=[(-0.155, 665), (-0.12, 700), (-0.07, 747), (-0.02, 795), (0.01, 835)],
                     dikey=[(1.905, 250), (1.79, 357), (1.735, 431), (1.703, 458), (1.64, 515)], tum=(1.04, 1.0, 0.92),
                     cevre=[(686, 240), (860, 240), (860, 420), (800, 500), (772, 525), (750, 505), (722, 452), (694, 400), (684, 350)]),
    "arcura_2": dict(dosya="arcura/arcura_kaynak.jpg", kazanc=1.0, ort=0.0, yatay=[(-0.13, 652), (-0.08, 701), (-0.028, 752), (0.025, 804), (0.075, 853)],
                     dikey=[(1.543, 571), (1.437, 675), (1.37, 738), (1.327, 783), (1.225, 885)], tum=(1.28, 1.08, 0.88), kor=(0.75, 1.32)),
    "arcura_3": dict(dosya="arcura/uluarcura_kaynak.jpg", kazanc=1.0, ort=0.0, yatay=[(-0.105, 760), (-0.055, 809), (-0.002, 861), (0.052, 914), (0.1, 961)],
                     dikey=[(1.597, 508), (1.523, 583), (1.475, 628), (1.43, 680), (1.34, 782)], tum=(1.12, 1.04, 0.92), derin=0.9),
    "bayanay_1": dict(dosya="bayanay/gencbayanay_kaynak.jpg", kazanc=1.0, ort=0.0, yatay=[(-0.135, 825), (-0.095, 877), (-0.06, 925), (-0.02, 958), (0.013, 978)],
                      dikey=[(1.87, 287), (1.773, 371), (1.72, 423), (1.68, 455), (1.643, 499)], tum=(1.02, 1.0, 0.92), doygun=1.0, zit=1.1,
                      arka=([((-0.02, -0.22, 1.5), (0.0, -0.32, 1.18), 0.12), ((0.0, -0.32, 1.18), (0.14, -0.33, 0.75), 0.11), ((-0.02, 0.1, 1.5), (-0.02, 0.2, 1.2), 0.12),
                             ((-0.02, 0.2, 1.2), (0.2, 0.33, 1.09), 0.09), ((-0.05, -0.05, 1.55), (-0.02, -0.05, 1.08), 0.2),
                             ((0.0, 0.06, 0.75), (-0.08, 0.1, 0.05), 0.13), ((0.0, -0.17, 0.75), (-0.08, -0.3, 0.05), 0.13)],
                            ((-0.4, -0.31, 0.6), (0.4, 0.24, 1.03)), (0.8, 0.7, 0.61))),
    "bayanay_2": dict(dosya="bayanay/bayanayhatun_kaynak.jpg", kazanc=1.0, ort=0.0, yatay=[(-0.09, 786), (-0.06, 811), (-0.02, 844), (0.025, 890), (0.06, 935)],
                      dikey=[(1.835, 306), (1.775, 390), (1.705, 442), (1.68, 471), (1.645, 512)], tum=(1.2, 1.27, 1.03), doygun=0.92, zit=0.97),
    "bayanay_3": dict(dosya="bayanay/ulubayanay_kaynak.jpg", kazanc=1.0, ort=0.0, yatay=[(-0.078, 840), (-0.04, 883), (0.0, 918), (0.036, 949), (0.08, 974)],
                      dikey=[(1.715, 413), (1.62, 488), (1.562, 533), (1.54, 563), (1.5, 602)], tum=(1.1, 1.06, 0.95), doygun=1.15, zit=1.2, derin=0.9),
    "huma_1": dict(delik=40, dosya="huma/akhuma_kaynak.jpg", tum=(1.0, 1.05, 1.1), zit=1.05, doygun=1.0,
                   yama=cift((55, 5), ((0.65, 0.03), (1, 0.2)), [((0.655, 0.097, 1.872), (582, 497)), ((0.738, 0.063, 1.668), (530, 672)), ((0.735, 0.074, 1.79), (520, 570)), ((0.61, 0.072, 1.775), (612, 537)), ((0.742, 0.064, 1.815), (497, 540)), ((0.65, 0.095, 1.98), (505, 395))],
                             orta=(560, 520), r=(130, 150), derin=0.2, boy=512)),
    "huma_2": dict(delik=40, dosya="huma/huma_kaynak.jpg", tum=(1.07, 1.13, 1.14), doygun=1.0,
                   yama=cift((-55, 5), ((0.72, 0.0), (1, 0)), [((0.662, -0.066, 1.876), (990, 430)), ((0.808, 0.001, 1.772), (1123, 540)), ((0.675, -0.053, 1.816), (983, 475)), ((0.748, -0.021, 1.867), (1071, 440)), ((0.572, -0.09, 1.873), (917, 432)), ((0.687, -0.051, 1.949), (1014, 369))],
                             orta=(1010, 460), r=(150, 150), derin=0.2, boy=512)),
    "huma_3": dict(delik=40, dosya="huma/uluhuma_kaynak.jpg", tum=(1.06, 1.07, 1.07), doygun=1.0,
                   boya=[((-0.42, y, 0.22), (-0.62, y * 1.1, 0.16), 0.16, (1.45, 0.95, 0.7)) for y in (0.36, -0.36)],
                   yama=cift((55, 5), ((0.8, 0.0), (1, 0)), [((0.788, 0.051, 1.505), (778, 767)), ((0.954, 0.003, 1.419), (655, 840)), ((0.818, 0.043, 1.474), (782, 810)), ((0.862, 0.016, 1.532), (716, 747)), ((0.728, 0.105, 1.506), (840, 767)), ((0.8, 0.017, 1.562), (756, 722)), ((0.753, 0.077, 1.417), (812, 834))],
                             orta=(750, 780), r=(130, 120), derin=0.2, boy=512)),
    "yelbegen_1": dict(delik=40, dosya="yelbegen/gencyelbegen_kaynak.jpg",
                      yama=[dict(yon=(0, 0), nokta=[((0.464, 0.053, 1.558), (990, 610)), ((0.455, 0.148, 1.554), (1074, 621)), ((0.504, 0.1, 1.526), (1036, 656)), ((0.461, 0.094, 1.449), (1036, 719)), ((0.447, 0.085, 1.386), (1030, 794))], orta=(1030, 681), r=(102, 125), derin=0.2, boy=400),
                             dict(yon=(0, 0), nokta=[((0.296, -0.161, 1.572), (690, 610)), ((0.308, -0.101, 1.57), (761, 590)), ((0.324, -0.136, 1.547), (726, 626)), ((0.303, -0.126, 1.503), (745, 664)), ((0.289, -0.12, 1.466), (755, 691))], orta=(728, 625), r=(62, 80), derin=0.2, boy=400)]),
    "yelbegen_2": dict(delik=40, dosya="yelbegen/yelbegen_kaynak.jpg", tum=(1.07, 1.03, 0.97),
                      yama=[dict(yon=(0, 0), nokta=[((0.376, -0.037, 1.63), (763, 592)), ((0.371, 0.055, 1.625), (830, 588)), ((0.413, 0.017, 1.597), (793, 625)), ((0.37, 0.025, 1.525), (793, 688)), ((0.382, 0.022, 1.45), (788, 753))], orta=(793, 658), r=(92, 103), derin=0.2, boy=400),
                             dict(yon=(0, 0), nokta=[((0.294, -0.343, 1.838), (457, 423)), ((0.281, -0.23, 1.857), (543, 411)), ((0.32, -0.309, 1.83), (487, 430)), ((0.31, -0.309, 1.768), (487, 477))], orta=(500, 437), r=(77, 50), derin=0.2, boy=400)]),
    "yelbegen_3": dict(delik=40, dosya="yelbegen/yedibasliyelbegen_kaynak.jpg", tum=(1.06, 1.05, 1.0),
                      yama=[dict(yon=(0, 0), nokta=[((0.31, -0.004, 1.692), (885, 420)), ((0.311, 0.08, 1.692), (965, 421)), ((0.334, 0.038, 1.658), (925, 450)), ((0.327, 0.038, 1.62), (925, 496)), ((0.341, 0.038, 1.57), (925, 569))], orta=(925, 481), r=(78, 98), derin=0.2, boy=400),
                             dict(yon=(0, 0), nokta=[((0.345, 0.04, 1.264), (918, 871)), ((0.329, 0.04, 1.089), (918, 1048)), ((0.332, -0.091, 1.351), (773, 816)), ((0.333, 0.171, 1.351), (1063, 816))], orta=(918, 926), r=(215, 170), derin=0.2, anahtar=(0.2, 0.42), boy=512),
                             dict(yon=(0, 0), nokta=[((0.08, -0.425, 1.641), (428, 512)), ((0.033, -0.365, 1.639), (470, 496)), ((0.082, -0.407, 1.605), (451, 537))], orta=(451, 504), r=(39, 24), derin=0.12, boy=256),
                             dict(yon=(0, 0), nokta=[((0.077, -0.321, 1.777), (549, 364)), ((0.103, -0.264, 1.772), (592, 357)), ((0.022, -0.286, 1.694), (578, 420)), ((0.092, -0.284, 1.642), (587, 472))], orta=(573, 401), r=(45, 70), derin=0.12, boy=256),
                             dict(yon=(0, 0), nokta=[((0.261, -0.22, 1.691), (671, 441)), ((0.261, -0.156, 1.697), (728, 432)), ((0.169, -0.185, 1.611), (706, 514)), ((0.244, -0.18, 1.559), (718, 587))], orta=(701, 495), r=(56, 94), derin=0.12, boy=256),
                             dict(yon=(0, 0), nokta=[((0.259, 0.234, 1.678), (1113, 472)), ((0.262, 0.305, 1.678), (1171, 481)), ((0.179, 0.276, 1.6), (1132, 542)), ((0.247, 0.281, 1.548), (1127, 593))], orta=(1139, 518), r=(58, 80), derin=0.12, boy=256),
                             dict(yon=(0, 0), nokta=[((0.117, 0.39, 1.762), (1272, 386)), ((0.087, 0.455, 1.756), (1319, 394)), ((0.037, 0.42, 1.691), (1287, 458)), ((0.103, 0.427, 1.642), (1277, 509))], orta=(1291, 434), r=(47, 75), derin=0.12, boy=256),
                             dict(yon=(0, 0), nokta=[((0.053, 0.484, 1.645), (1387, 526)), ((0.072, 0.547, 1.642), (1430, 540)), ((-0.021, 0.521, 1.585), (1394, 598)), ((0.039, 0.521, 1.533), (1371, 650))], orta=(1404, 579), r=(49, 70), derin=0.12, boy=256)]),
    "semruk_2": dict(delik=40, dosya="semruk/semruk_kaynak.jpg", tum=(1.0, 0.92, 0.95), zit=1.3,
                     yama=[*cift((-12, 0), ((0.75, 0.22), (0.208, 0.978)), [((0.859, 0.33, 1.962), (953, 480)), ((0.802, 0.466, 1.949), (1031, 498)), ((0.81, 0.53, 1.785), (1072, 592)), ((0.863, 0.325, 1.891), (942, 522)), ((0.794, 0.453, 1.984), (1034, 469))], orta=(990, 500), r=(90, 95), derin=0.2, boy=400),
                           *cift((44, 0), ((0.76, -0.2), (0.695, -0.719)), [((0.943, -0.233, 1.867), (512, 612)), ((0.98, -0.344, 1.84), (437, 642)), ((0.967, -0.391, 1.677), (402, 739)), ((0.926, -0.219, 1.791), (531, 652)), ((0.965, -0.35, 1.878), (434, 614))], orta=(480, 640), r=(90, 95), derin=0.2, boy=400)]),
    "semruk_3": dict(delik=40, dosya="semruk/ulusemruk_kaynak.jpg", tum=(1.12, 0.98, 0.92), zit=1.1,
                     yama=[*cift((60, 5), ((0.9, 0.06), (1, 0)), [((0.852, 0.108, 1.562), (740, 722)), ((0.988, 0.067, 1.468), (630, 832)), ((0.9, 0.089, 1.55), (670, 738)), ((0.86, 0.109, 1.51), (755, 766)), ((0.905, 0.08, 1.57), (668, 718)), ((0.84, 0.069, 1.63), (735, 655))],
                                 orta=(735, 740), r=(130, 105), derin=0.1, boy=512),
                           *cift((55, 5), ((1.0, -0.27), (1, -0.15)), [((0.985, -0.232, 1.4), (390, 900)), ((1.068, -0.273, 1.29), (300, 1025)), ((1.025, -0.254, 1.375), (322, 932)), ((0.985, -0.214, 1.34), (415, 938)), ((1.028, -0.272, 1.395), (318, 908)), ((0.97, -0.255, 1.46), (370, 840))],
                                 orta=(380, 915), r=(125, 110), derin=0.1, boy=512)]),
    "yalcuk_1": dict(delik=40, dosya="yalcuk/karaay_kaynak.jpg", tum=(1.0, 1.02, 1.08), cevir=(((0.05, 0.03, 1.5), (0.06, 0.04, 1.68)), ((0.06, 0.05, 1.75), (0.1, 0.07, 1.9)), 0.32, -28, [((0.02, -0.2, 1.42), (0.0, -0.25, 1.2)), ((0.1, 0.24, 1.42), (0.1, 0.28, 1.2))]),
                     yama=[dict(yon=(-28, 0), nokta=[((0.152, -0.001, 1.84), (872, 362)), ((0.147, 0.09, 1.829), (950, 368)), ((0.167, 0.026, 1.777), (914, 414)), ((0.164, 0.023, 1.747), (904, 445)), ((0.14, 0.034, 1.702), (903, 489))], orta=(903, 406), r=(84, 97), derin=0.12, boy=400)]),
    "yalcuk_2": dict(delik=40, dosya="yalcuk/yalcuk_kaynak.jpg",
                     boya=[((0.16, -0.055, 1.72), (0.08, -0.055, 1.52), 0.13, (0.84, 0.95, 1.02)), ((0.1, -0.5, 1.1), (0.14, -0.5, 1.12), 0.09, (0.84, 0.95, 1.02))],
                     yama=[dict(yon=(0, 0), nokta=[((0.197, -0.109, 1.678), (833, 462)), ((0.2, -0.013, 1.678), (909, 462)), ((0.219, -0.065, 1.617), (869, 510)), ((0.196, -0.062, 1.589), (871, 538)), ((0.177, -0.062, 1.553), (871, 581))], orta=(871, 505), r=(83, 97), derin=0.12, boy=400)]),
    "yalcuk_3": dict(delik=40, dosya="yalcuk/dolunayyalcuk_kaynak.jpg",
                     boya=[((0.32, -0.02, 1.6), (0.3, -0.02, 1.4), 0.14, (0.9, 0.95, 1.08)), ((0.33, -0.34, 0.9), (0.35, -0.33, 0.78), 0.09, (0.9, 0.95, 1.08))],
                     yama=[dict(yon=(0, 0), nokta=[((0.38, -0.058, 1.618), (779, 489)), ((0.379, 0.024, 1.618), (845, 487)), ((0.415, -0.018, 1.575), (806, 537)), ((0.393, -0.02, 1.548), (814, 562)), ((0.325, -0.02, 1.513), (814, 603))], orta=(816, 530), r=(73, 83), derin=0.12, boy=400)]),
    "alKarisi_1": dict(delik=40, dosya="alkarisi/alkiz_kaynak.jpg",
                       yama=[dict(yon=(0, 0), nokta=[((0.258, -0.005, 1.827), (785, 331)), ((0.247, 0.088, 1.833), (869, 326)), ((0.282, 0.045, 1.765), (828, 385)), ((0.253, 0.045, 1.705), (836, 448))], orta=(827, 350), r=(72, 100), derin=0.12, boy=400)]),
    "alKarisi_2": dict(delik=40, dosya="alkarisi/alkarisi_kaynak.jpg",
                       yama=[dict(yon=(0, 0), nokta=[((0.264, -0.05, 1.838), (781, 325)), ((0.244, 0.045, 1.843), (855, 318)), ((0.289, 0, 1.77), (812, 385)), ((0.263, 0, 1.727), (830, 440))], orta=(818, 335), r=(66, 106), derin=0.12, boy=400)]),
    "alKarisi_3": dict(delik=40, dosya="alkarisi/ulualbasti_kaynak.jpg",
                       yama=[dict(yon=(0, 0), nokta=[((0.255, -0.025, 1.83), (790, 345)), ((0.26, 0.08, 1.83), (877, 338)), ((0.292, 0.035, 1.76), (835, 400)), ((0.262, 0.043, 1.69), (847, 460))], orta=(838, 362), r=(74, 100), derin=0.12, boy=400)]),
    "itbarak_1": dict(delik=40, dosya="itbarak/itoglan_kaynak.jpg", yama=[]),
    "itbarak_2": dict(delik=40, dosya="itbarak/itbarak_kaynak.jpg", tum=(1.36, 1.32, 1.27), zit=0.95,
                      cevir=(((0.28, 0.08, 1.24), (0.32, 0.05, 1.4)), ((0.36, -0.24, 1.94), (0.47, -0.04, 1.75), (0.57, 0.16, 1.94), (0.47, -0.04, 1.7), (0.7, -0.21, 1.55)), 0.26, 32,
                             [((0.0, -0.22, 1.7), (-0.05, -0.38, 1.3)), ((0.2, 0.42, 1.7), (0.33, 0.58, 1.3)), ((0.0, 0.1, 1.95), (-0.1, 0.1, 1.5))]),
                      yama=cift((-35, 0), ((0.657, 0.04), (0.143, -0.018)), [((0.657, -0.022, 1.703), (1090, 462)), ((0.657, 0.102, 1.703), (1213, 468)), ((0.8, 0.022, 1.637), (1205, 563)), ((0.687, 0.0, 1.563), (1135, 648)), ((0.585, -0.026, 1.618), (1062, 575))],
                                orta=(1130, 465), r=(200, 180), derin=0.22, boy=512)),
    "itbarak_3": dict(delik=40, dosya="itbarak/barakhan_kaynak.jpg", tum=(1.45, 1.38, 1.32), zit=0.95,
                      yama=cift((-35, 0), ((0.2, 0.01), (1, 0)), [((0.295, -0.054, 1.775), (942, 338)), ((0.295, 0.074, 1.777), (1049, 342)), ((0.43, 0.005, 1.695), (1057, 415)), ((0.35, -0.032, 1.607), (992, 500)), ((0.29, -0.06, 1.655), (937, 452))],
                                orta=(960, 370), r=(165, 165), derin=0.2, boy=512)),
    "tulpar_1": dict(delik=40, dosya="tulpar/taytulpar_kaynak.jpg", yama=[dict(yon=(58, 5), nokta=[((0.808, 0.158, 1.675), (481, 531)), ((0.944, 0.114, 1.439), (339, 760)), ((0.702, 0.116, 1.517), (507, 693))], orta=(481, 531), r=(46, 34)),
        dict(yon=(-58, 5), nokta=[((0.854, -0.067, 1.665), (481, 531)), ((0.975, 0.049, 1.443), (339, 760)), ((0.662, -0.025, 1.509), (507, 693))], orta=(481, 531), r=(46, 34))]),
    "tulpar_2": dict(delik=40, dosya="tulpar/tulpar_kaynak.jpg", yama=[dict(yon=(76, 5), nokta=[((0.801, 0.315, 1.443), (549, 653)), ((0.951, 0.307, 1.206), (430, 867)), ((0.653, 0.205, 1.281), (621, 768))], orta=(549, 653), r=(48, 36)),
        dict(yon=(-44, 5), nokta=[((0.868, 0.138, 1.445), (549, 653)), ((0.979, 0.22, 1.219), (430, 867)), ((0.682, 0.138, 1.279), (621, 768))], orta=(549, 653), r=(48, 36))]),
    "tulpar_3": dict(delik=40, dosya="tulpar/goktulpar_kaynak.jpg", yama=[dict(yon=(88, 5), nokta=[((0.501, 0.242, 1.886), (1127, 554)), ((0.711, 0.261, 1.771), (1267, 648)), ((0.399, 0.209, 1.754), (1072, 703))], orta=(1127, 554), r=(62, 48)),
        dict(yon=(-32, 5), nokta=[((0.567, 0.082, 1.886), (1127, 554)), ((0.726, 0.199, 1.773), (1267, 648)), ((0.409, 0.039, 1.753), (1072, 703))], orta=(1127, 554), r=(62, 48))]),
    "merkut_1": dict(delik=40, dosya="merkut/akmerkut_kaynak.jpg", cevir=(((0.45, 0, 1.25), (0.53, 0.02, 1.68)), ((0.54, 0.05, 1.8), (0.64, 0.5, 1.72)), 0.3, -80, [((0.3, 0.27, 1.45), (0.2, 0.62, 1.95), (0.12, 0.92, 1.6)), ((0.35, -0.27, 1.45), (0.52, -0.62, 1.95), (0.6, -0.92, 1.6))]), tum=(1.0, 1.03, 1.1), doygun=0.8, yama=[
        dict(yon=(-60, 0), nokta=[((0.775, -0.133, 1.89), (790, 572)), ((0.743, -0.146, 1.793), (778, 640)), ((0.962, -0.013, 1.692), (950, 740))], orta=(792, 570), r=(62, 44)),
        dict(yon=(60, 0), nokta=[((0.787, 0.084, 1.89), (790, 572)), ((0.733, 0.11, 1.793), (778, 640)), ((0.972, -0.016, 1.706), (950, 740))], orta=(792, 570), r=(62, 44)),
        dict(yon=(0, 0), nokta=[((0.77, 0.03, 1.25), (658, 1113)), ((0.77, 0.13, 1.25), (735, 1113)), ((0.77, 0.03, 1.35), (658, 1036))], orta=(658, 1113), r=(105, 115), derin=0.2, anahtar=True, boy=220)]),
    "merkut_2": dict(delik=40, dosya="merkut/merkut_kaynak.jpg", yama=[
        dict(yon=(-60, 0), nokta=[((0.482, -0.093, 1.554), (971, 867)), ((0.495, -0.075, 1.467), (965, 910)), ((0.681, 0, 1.392), (1071, 973))], orta=(985, 890), r=(115, 95)),
        dict(yon=(60, 0), nokta=[((0.482, 0.093, 1.554), (971, 867)), ((0.493, 0.07, 1.467), (965, 910)), ((0.682, 0.004, 1.392), (1071, 973))], orta=(985, 890), r=(115, 95)),
        dict(yon=(0, 0), nokta=[((0.595, 0, 1.092), (1045, 1233)), ((0.595, 0.1, 1.092), (1122, 1233)), ((0.595, 0, 1.192), (1045, 1156))], orta=(1045, 1233), r=(170, 165), derin=0.2, anahtar=True, zemin=(0.74, 0.7, 0.67), boy=240)]),
    "yutpa_1": dict(delik=40, dosya="yutpa/gencyutpa_kaynak.jpg", tum=((1.5, 0.12, 0), (0.15, 1.12, 0), (0.03, 0, 0.95)),
                    boya=[((-0.98, -0.05, 0.3), (-0.75, 0.0, 0.5), 0.2, (1.1, 0.8, 0.55)), ((-0.75, 0.0, 0.5), (-1.0, 0.09, 0.68), 0.25, (1.1, 0.8, 0.5))],
                    yama=cift((-55, 5), ((0.866, -0.205), (0.24, -0.1)), [((0.866, -0.248, 0.532), (2230, 757)), ((0.926, -0.168, 0.524), (2372, 762)), ((0.81, -0.196, 0.454), (2190, 830)), ((0.789, -0.217, 0.67), (2180, 600))],
                              orta=(2240, 800), r=(250, 270), derin=0.2, boy=512)),
    "yutpa_2": dict(delik=40, dosya="yutpa/yutpa_kaynak.jpg", tum=((1.4, 0, 0), (0.03, 1.25, 0), (0, 0.05, 1.15)),
                    boya=[((-0.9, 0.0, 0.35), (-0.7, 0.06, 0.6), 0.2, (1.1, 0.8, 0.6)), ((-0.7, 0.06, 0.6), (-1.0, 0.15, 0.62), 0.22, (1.15, 0.75, 0.55))],
                    yama=cift((-55, 5), ((0.85, 0.015), (1, 0)), [((0.852, -0.051, 0.742), (2213, 503)), ((0.996, 0.041, 0.687), (2410, 572)), ((0.991, 0.01, 0.627), (2386, 660)), ((0.841, -0.055, 0.705), (2175, 575)), ((0.859, 0.007, 0.514), (2250, 815)), ((0.82, -0.081, 0.832), (2110, 395))],
                              orta=(2220, 580), r=(260, 260), derin=0.2, boy=512)),
    "yutpa_3": dict(delik=40, dosya="yutpa/gunyutanyutpa_kaynak.jpg", tum=(1.1, 1.05, 1.0), doygun=1.0,
                    yama=[*cift((38, 8), ((0.93, 0.0), (1, 0)), [((0.932, 0.043, 0.487), (520, 795)), ((0.963, -0.03, 0.486), (412, 797)), ((0.956, 0.003, 0.344), (440, 1000)), ((0.963, 0.0, 0.524), (468, 741)), ((0.936, 0.067, 0.566), (572, 685))],
                                orta=(490, 790), r=(190, 230), derin=0.2, boy=512),
                          *(orten((a + 180 * t, b * (1 - 2 * t)), p, (1891, 511), 1360, (118, 118), derin=0.05, anahtar=(0.24, 0.4), boy=128)
                            for t in (0, 1) for p, a, b in (((0.016, 0.623, 0.953), -105, 59), ((0.016, -0.623, 0.952), 105, 58), ((-0.172, 0.688, 0.926), -126, 51), ((-0.172, -0.688, 0.926), 125, 50),
                                                            ((-0.134, 0.475, 0.746), -109, 34), ((-0.134, -0.475, 0.746), 109, 34), ((-0.031, 0.325, 0.638), -121, 38), ((-0.031, -0.325, 0.637), 121, 38)))]),
    "talayHan_1": dict(delik=40, dosya="talayhan/talayoglu_kaynak.jpg", cevir=(((-0.02, 0.07, 1.52), (0.0, 0.08, 1.66)), ((0.0, 0.08, 1.72), (0.12, 0.12, 1.75), (0.0, 0.08, 1.85)), 0.24, -30, [((-0.05, -0.14, 1.44), (-0.17, -0.26, 1.18)), ((0.02, 0.27, 1.44), (0.06, 0.38, 1.22))]), tum=(1.2, 1.22, 1.15), doygun=1.05, yama=[dict(yon=(0, 0), nokta=[((0.105, 0.034, 1.702), (862, 428)), ((0.09, 0.14, 1.702), (952, 428)), ((0.141, 0.087, 1.674), (914, 469)), ((0.133, 0.087, 1.618), (910, 511)), ((0.12, 0.09, 1.787), (913, 358))],
        orta=(908, 440), r=(80, 92), derin=0.1, boy=320)]),
    "talayHan_2": dict(delik=40, dosya="talayhan/talayhan_kaynak.jpg", tum=(1.25, 1.22, 1.22), doygun=1.05, yama=[dict(yon=(0, 0), nokta=[((0.173, -0.187, 1.722), (867, 390)), ((0.143, -0.096, 1.722), (965, 390)), ((0.207, -0.142, 1.681), (920, 433)), ((0.196, -0.14, 1.653), (920, 486))],
        orta=(918, 422), r=(88, 80), derin=0.1, boy=320),
        orten((180, 5), (-0.25, -0.14, 1.6), (925, 680), 690, (62, 112), derin=0.2, boy=260)]),
    "talayHan_3": dict(delik=40, dosya="talayhan/ulutalayhan_kaynak.jpg", tum=(1.15, 1.15, 1.15), doygun=1.0, yama=[dict(yon=(0, 0), nokta=[((0.29, -0.161, 1.647), (817, 442)), ((0.296, -0.07, 1.647), (909, 442)), ((0.338, -0.117, 1.603), (861, 473)), ((0.31, -0.114, 1.575), (861, 512))],
        orta=(862, 474), r=(82, 60), derin=0.12, boy=320)]),
    "abra_1": dict(delik=40, dosya="abra/golabrasi_kaynak.jpg", cevir=(((0.5, -0.36, 1.35), (0.56, -0.38, 1.75)), ((0.6, -0.27, 1.98), (0.78, 0.3, 1.76)), 0.32, -70, [((0.3, 0.1, 0.9), (0.2, 0.1, 0.6)), ((0.25, -0.6, 0.9), (0.15, -0.6, 0.65))]), tum=(0.95, 1.05, 1.08), doygun=1.1, yama=[]),
    "abra_2": dict(delik=40, dosya="abra/abra_kaynak.jpg", tum=(0.82, 1.06, 1.12), doygun=1.2, yama=[]),
    "abra_3": dict(delik=40, dosya="abra/uluabra_kaynak.jpg", tum=(0.92, 1.08, 1.14), doygun=1.2, yama=[
        *(orten((y * 50, 5), m, (1120, 705), 650, (36, 27), y) for y, m in ((-1, (0.899, -0.22, 1.658)), (1, (0.868, -0.057, 1.654)))),
        orten((0, 30), (0.88, -0.12, 1.745), (1202, 656), 800, (62, 68), derin=0.2, anahtar=(0.07, 0.25))]),
    "merkut_3": dict(delik=40, dosya="merkut/gokmerkut_kaynak.jpg", cevir=(((0.6, 0, 1.12), (0.67, 0.02, 1.36)), ((0.66, 0.04, 1.5), (0.75, 0.26, 1.34), (0.62, 0, 1.64)), 0.25, -62,
                                                                      [((0.47, 0.2, 1.14), (0.5, 0.33, 1.56), (0.5, 0.5, 1.84)), ((0.47, -0.2, 1.14), (0.5, -0.33, 1.56), (0.5, -0.5, 1.84))]), tum=(1.1, 1.06, 1.0), doygun=1.15, yama=[
        dict(yon=(0, 0), nokta=[((0.83, 0, 0.93), (671, 1346)), ((0.83, 0.1, 0.93), (771, 1346)), ((0.83, 0, 1.03), (671, 1246))], orta=(671, 1346), r=(185, 185), derin=0.2, anahtar=True, boy=240)]),
}


def adim(a, b, x):
    u = np.clip((x - a) / (b - a), 0, 1)
    return u * u * (3 - 2 * u)


def tekgoz(me, P, N, gy, gz, genis, burun):
    # göz çukurları: burun ile kaş arasındaki şerit yumuşatılır
    on = P[:, 0] > np.percentile(P[(abs(P[:, 1] - gy) < genis * 0.2) & (abs(P[:, 2] - gz) < 0.05), 0], 90) - genis * 0.75
    serit = on & (N[:, 0] > -0.2) & (abs(P[:, 1] - gy) < genis * 0.47) & (P[:, 2] > burun + 0.015) & (P[:, 2] < gz + genis * 0.27)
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
    return X


def UV_(me, w, h):
    return np.array([d.uv for d in me.uv_layers.active.data]) * (w, h)


def sac_rengi(me, P, UV, T, kutular):
    """Modelde ağarmış saçı görseldeki koyuluğa çeker: (x0, x1, z0, z1) kutularındaki soluk benekler; ak teller kalır."""
    from PIL import Image, ImageDraw
    m = Image.new("L", (T.shape[1], T.shape[0]))
    ciz = ImageDraw.Draw(m)
    for f in me.polygons:
        x, _, z = P[list(f.vertices)].mean(0)
        if any(a < x < b and c < z < d for a, b, c, d in kutular):
            ciz.polygon([tuple(q) for q in UV[list(f.loop_indices)]], fill=255, outline=255)
    ust, alt = T[..., :3].max(2), T[..., :3].min(2)
    soluk = (np.array(m) > 0) * np.clip((0.55 - (ust - alt) / np.maximum(ust, 1e-3)) / 0.15, 0, 1)
    koyu = (np.clip(ust, 0, 1) ** 2.2 * 0.75 + 0.05)[..., None] * (1.0, 0.96, 0.95)
    T[..., :3] += (koyu - T[..., :3]) * soluk[..., None]


def ten_rengi(me, P, UV, T, kureler, renk=(0.72, 0.47, 0.34), sinir=0.62, isik_en_az=0.0):
    """Modelde kızarmış elleri ten rengine çeker: kürelerin içindeki kızıl benekler, kendi açık koyusuyla yeniden boyanır."""
    from PIL import Image, ImageDraw
    m = Image.new("L", (T.shape[1], T.shape[0]))
    ciz = ImageDraw.Draw(m)
    for f in me.polygons:
        o = P[list(f.vertices)].mean(0)
        if any(np.linalg.norm(o - c[:3]) < c[3] for c in kureler):
            ciz.polygon([tuple(q) for q in UV[list(f.loop_indices)]], fill=255, outline=255)
    R, G, B = (T[..., i] for i in range(3))
    ust = np.maximum(R, 1e-3)
    kizil = np.clip(((R - B) / ust - 0.3) / 0.2, 0, 1) * np.clip((sinir - G / ust) / 0.1, 0, 1) * (np.array(m) > 0) * (R >= isik_en_az)
    isik = (R / max(np.percentile(R[kizil > 0.5], 60), 1e-3)) ** 0.5
    yeni = np.clip(isik[..., None] * renk, 0, 1)
    T[..., :3] += (yeni - T[..., :3]) * kizil[..., None]


def arka_ac(me, P, UV, T, kapsuller, giysi, renk):
    """Modelin arkasına boyanmış gölgeyi açar: kapsüllerin (uç, uç, yarıçap) içinde arkaya bakan koyu ten, ön yüzün rengine çekilir.
    giysi: dokunulmayacak kutu (en az köşe, en çok köşe)."""
    from PIL import Image, ImageDraw, ImageFilter
    m = Image.new("L", (T.shape[1], T.shape[0]))
    ciz = ImageDraw.Draw(m)
    for f in me.polygons:
        o = P[list(f.vertices)].mean(0)
        if (o > giysi[0]).all() and (o < giysi[1]).all():
            continue
        for a, b, r in kapsuller:
            a, b = np.array(a), np.array(b)
            if np.linalg.norm(o - a - np.clip((o - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1) * (b - a)) < r:
                k = int(255 * np.clip((0.75 - f.normal.x) / 0.5, 0, 1))
                ciz.polygon([tuple(q) for q in UV[list(f.loop_indices)]], fill=k, outline=k)
                break
    m = np.array(m.filter(ImageFilter.GaussianBlur(1.2))) / 255
    R, G = T[..., 0], T[..., 1]
    isik = T[..., :3].mean(-1)
    koyu = m * np.clip((0.55 - isik) / 0.15, 0, 1) * np.clip((0.93 - G / np.maximum(R, 1e-3)) / 0.08, 0, 1)
    ton = 0.78 + 0.35 * np.clip((isik - 0.1) / 0.35, 0, 1)
    T[..., :3] += (np.clip(ton[..., None] * renk, 0, 1) - T[..., :3]) * koyu[..., None]


def boya(me, P, UV, T, kapsuller):
    """Kapsüllerin (uç, uç, yarıçap, renk çarpanı) çevresindeki rengi değiştirir: görselde silikleşen kuyruk ucu gibi."""
    from PIL import Image, ImageDraw, ImageFilter
    for a, b, r, carpan in kapsuller:
        a, b = np.array(a, float), np.array(b, float)
        m = Image.new("L", (T.shape[1], T.shape[0]))
        ciz = ImageDraw.Draw(m)
        for f in me.polygons:
            o = P[list(f.vertices)].mean(0)
            d = np.linalg.norm(o - a - np.clip((o - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1) * (b - a))
            k = int(255 * (1 - adim(0.6 * r, r, d)))
            if k:
                ciz.polygon([tuple(q) for q in UV[list(f.loop_indices)]], fill=k, outline=k)
        k = np.array(m.filter(ImageFilter.GaussianBlur(1.5)))[..., None] / 255
        T[..., :3] = np.clip(T[..., :3] * (1 + (np.array(carpan) - 1) * k), 0, 1)


def kor_isle(me, P, N, UV, T, G, px, py, z0, z1):
    """Görselde kabuğun yarıklarından sızan koru gövdenin önüne işler; yalnız parlak kısımlar taşınır."""
    h, w = T.shape[:2]
    for f in me.polygons:
        v = list(f.vertices)
        if f.normal.x < 0.1 or not z0 < P[v, 2].mean() < z1 or abs(P[v, 1].mean()) > 0.3:
            continue
        q3 = UV[list(f.loop_indices)]
        x0, y0 = np.maximum(np.floor(q3.min(0) - 1).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(q3.max(0) + 1).astype(int), (w - 1, h - 1))
        X_, Y_ = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        q = np.c_[X_.ravel(), Y_.ravel()]
        M = np.array([q3[1] - q3[0], q3[2] - q3[0]]).T
        if abs(np.linalg.det(M)) < 1e-6:
            continue
        s = np.linalg.solve(M, (q + 0.5 - q3[0]).T).T
        B = np.c_[1 - s.sum(1), s]
        ic = (B >= -0.1).all(1)
        q, p = q[ic], np.clip(B[ic], 0, 1) @ P[v]
        r = G[np.clip(py(p[:, 2]), 0, len(G) - 1).astype(int), np.clip(px(p[:, 1]), 0, G.shape[1] - 1).astype(int)]
        a = adim(0.22, 0.42, r[:, 0] - r[:, 2])[:, None] * adim(0.5, 0.7, r[:, 0])[:, None]
        T[q[:, 1], q[:, 0], :3] = T[q[:, 1], q[:, 0], :3] * (1 - a) + r * a


def cevir(P, boyun, bas, r, aci, kanat):
    """Yana bakan başı öne çevirir. boyun: (alt, üst) noktalar, baş çizgisi: bas; r: bu çizgilere uzaklık sınırı.
    kanat: kanat çizgileri; bunlara daha yakın olan yerler dönmez.
    Dönüş boyun boyunca azalarak yayılır, böylece tüyler yırtılmadan burulur."""
    l = [np.array(q, float) for q in (*boyun, *bas)]

    def uzak(l):
        d = np.full(len(P), 9.0)
        for a, b in zip(l, l[1:]):
            t = np.clip((P - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
            d = np.minimum(d, np.linalg.norm(P - a - t[:, None] * (b - a), axis=1))
        return d
    d = uzak(l)
    dk = np.minimum.reduce([uzak([np.array(q, float) for q in x]) for x in kanat])
    k = np.clip((P[:, 2] - l[0][2]) / (l[1][2] - l[0][2]), 0, 1)
    w = k * k * (3 - 2 * k) * (1 - adim(r, r * 1.2, d)) * (1 - adim(0.0, 0.05, d - dk))
    t = np.radians(aci) * w
    e = l[0][:2] + (l[1][:2] - l[0][:2]) * k[:, None]
    q = P[:, :2] - e
    R = P.copy()
    R[:, 0] = e[:, 0] + np.cos(t) * q[:, 0] - np.sin(t) * q[:, 1]
    R[:, 1] = e[:, 1] + np.sin(t) * q[:, 0] + np.cos(t) * q[:, 1]
    return R


def delik_kapat(me, kenar=8):
    """Seyreltmeden kalan küçük delikleri çevresinin rengiyle kapatır."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    uv = bm.loops.layers.uv.active
    yeni = bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=kenar)["faces"]
    for f in yeni:
        for e in f.edges:
            k = [g for g in e.link_faces if g not in yeni]
            if k:
                r = sum((l[uv].uv for l in k[0].loops), k[0].loops[0][uv].uv * 0) / 3
                f.smooth, f.material_index = True, k[0].material_index
                for l in f.loops:
                    l[uv].uv = r
                break
    n = len(yeni)
    bmesh.ops.triangulate(bm, faces=yeni)
    bm.to_mesh(me)
    bm.free()
    return n


def yamala(me, im, T, G, yamalar, parlat=1.0):
    """Görselden seçilen parçaları (göz, gaga, göğüsteki tamga) modele işler; her biri dokunun altına eklenen kendi şeridinde.

    yama: yon (bakılan yön, derece: sola, yukarı), nokta [((x, y, z), (görselde x, y))...] üç eşleşme, orta (görselde), r (görselde
    yarıçap x, y), derin (metre: orta noktadan geriye), yari (nokta, yön: yalnız düzlemin bu yanı), anahtar (yalnız kızıl parlayan pikseller; ikili verilirse eşikleri), zemin (altındaki eski lekenin yerine geçecek renk), boy (şeridin pikseli)."""
    from scipy.ndimage import maximum_filter, minimum_filter
    w, h = im.size
    uv = me.uv_layers.active.data
    UV = np.array([d.uv for d in uv]) * (w, h)
    zemin = maximum_filter(minimum_filter((G.min(-1) > 0.93).astype(np.uint8), 7), 23) > 0  # beyaz arka plan ve kenarının solgun çizgisi
    seritler, alt, yer = [T], h, 0
    dolu = set()
    for y in yamalar:
        S = y.get("boy", 200)
        P = np.array([v.co for v in me.vertices])
        N = np.array([v.normal for v in me.vertices])
        a, b = np.radians(y["yon"])
        c = np.array([np.cos(b) * np.cos(a), np.cos(b) * np.sin(a), np.sin(b)])
        sag = np.array([-np.sin(a), np.cos(a), 0])
        yuk = np.cross(c, sag)
        iz = lambda p: np.c_[p @ sag, p @ yuk]  # noqa: E731
        A = np.c_[iz(np.array([n[0] for n in y["nokta"]], float)), np.ones(len(y["nokta"]))]
        K = np.linalg.lstsq(A, np.array([n[1] for n in y["nokta"]], float), rcond=None)[0]  # model -> görsel
        gor = lambda p: np.c_[iz(p), np.ones(len(p))] @ K  # noqa: E731
        o, r = np.array(y["orta"], float), np.array(y["r"], float) * np.ones(2)
        on = np.array([n[0] for n in y["nokta"]], float) @ c
        q = (gor(P) - o) / r
        ic = (abs(q) < 1.12).all(1) & (P @ c > on.min() - y.get("derin", 0.08)) & (P @ c < on.max() + y.get("derin", 0.08))
        sec = [f for f in me.polygons if all(ic[v] for v in f.vertices) and np.array(f.normal) @ c > 0.12 and f.index not in dolu]
        if "yari" in y:
            a0, n0 = (np.array(q, float) for q in y["yari"])
            sec = [f for f in sec if (P[list(f.vertices)].mean(0) - a0) @ n0 > 0]
        sec.sort(key=lambda f: (P[list(f.vertices)] @ c).mean())
        dolu |= {f.index for f in sec}
        Y = np.zeros((S, w, 4), np.float32)
        Y[..., 3] = 1
        if yer and len(seritler[-1]) == S and yer + S <= w:  # aynı boydaki yamalar yan yana dizilir
            Y, alt = seritler.pop(), alt - S
        else:
            yer = 0
        kay = yer
        dol = lambda p: ((gor(p) - o) / r / 1.12 * (1, -1) * 0.5 + 0.5) * (S - 6) + 3  # noqa: E731
        gir = np.zeros((S, S), bool)
        ag = np.zeros((S, S), np.float32)
        for f in sec:
            v, l = list(f.vertices), list(f.loop_indices)
            q3 = dol(P[v])
            x0, y0 = np.maximum(np.floor(q3.min(0) - 1.5).astype(int), 0)
            x1, y1 = np.minimum(np.ceil(q3.max(0) + 1.5).astype(int), (S - 1, S - 1))
            X_, Y_ = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
            q = np.stack([X_.ravel(), Y_.ravel()], 1)
            M = np.array([q3[1] - q3[0], q3[2] - q3[0]]).T
            if abs(np.linalg.det(M)) < 1e-6 or not len(q):
                continue
            s = np.linalg.solve(M, (q + 0.5 - q3[0]).T).T
            B = np.c_[1 - s.sum(1), s]
            tam = (B >= -1e-6).all(1)
            C = np.clip(B, 0, 1)
            C /= C.sum(1, keepdims=True)
            al = tam | ((np.linalg.norm(C @ q3 - q - 0.5, axis=1) < 2) & ~gir[q[:, 1], q[:, 0]])
            C, qa = C[al], q[al]
            t = np.floor(C @ UV[l]).astype(int)
            Y[qa[:, 1], qa[:, 0] + kay] = T[np.clip(t[:, 1], 0, h - 1), np.clip(t[:, 0], 0, w - 1)]
            ag[qa[:, 1], qa[:, 0]] = adim(0.15, 0.4, (C @ N[v]) @ c)
            gir[q[tam, 1], q[tam, 0]] = True
        yy, xx = np.mgrid[0:S, 0:S]
        e = np.stack([(xx + 0.5 - 3) / (S - 6) * 2 - 1, 1 - (yy + 0.5 - 3) / (S - 6) * 2], -1) * 1.12
        g = np.clip(e * r + o, 0, (G.shape[1] - 1, G.shape[0] - 1)).astype(int)
        renk = G[g[..., 1], g[..., 0]]
        k = ag * (1 - adim(0.72, 1.0, np.linalg.norm(e, axis=-1)))
        k = k * (~zemin[g[..., 1], g[..., 0]] if "yari" in y else renk.min(-1) <= 0.97)
        if y.get("anahtar"):
            sil = Y[:, kay:kay + S, :3]
            gri = np.array(y.get("zemin", np.median(sil[(np.linalg.norm(e, axis=-1) > 0.9) & gir], 0)))  # eski bulanık lekenin yerine çevre rengi
            sil += (gri * (0.75 + 0.5 * sil.mean(-1, keepdims=True)) - sil) * (ag * (1 - adim(0.8, 1.05, np.linalg.norm(e, axis=-1))))[..., None] * 0.85
            k = k * adim(*(y["anahtar"] if isinstance(y["anahtar"], tuple) else (0.2, 0.42)), renk[..., 0] - renk[..., 2])
        Y[:, kay:kay + S, :3] += (renk - Y[:, kay:kay + S, :3]) * k[..., None]
        for f in sec:
            UV[list(f.loop_indices)] = dol(P[list(f.vertices)]) + (kay, alt)
        seritler.append(Y)
        alt, yer = alt + S, yer + S
    for d, t in zip(uv, UV / (w, alt)):
        d.uv = t
    im.scale(w, alt)
    im.pixels = np.concatenate(seritler).ravel().tolist()
    im.pack()


def genel_renk(T, k):
    """Modelin genel rengi görsele göre soğuk ya da soluk kalmışsa düzeltir."""
    c = np.array(k["tum"], float)
    r = np.clip(T[..., :3], 0, 1) ** k.get("zit", 1.0) @ (np.diag(c) if c.ndim == 1 else c.T)
    gri = r.mean(2, keepdims=True)
    T[..., :3] = np.clip(gri + (r - gri) * k.get("doygun", 1.0), 0, 1)


def bitir(ad, yol, sade, *bilgi):
    bpy.ops.wm.save_as_mainfile(filepath=yol)
    for son in ("_ince.blend", "_bagli.blend", ".npz"):
        if os.path.exists(f"{sade}/{ad}{son}"):
            os.remove(f"{sade}/{ad}{son}")
    print("YÜZ", ad, *bilgi)


def yamali(ad, k, me, kaynak, yol, sade):
    im = next(n.image for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE")
    w, h = im.size
    T = np.array(im.pixels[:], np.float32).reshape(h, w, 4)
    if "tum" in k:
        genel_renk(T, k)
    if "boya" in k:
        boya(me, np.array([v.co for v in me.vertices]), UV_(me, w, h), T, k["boya"])
    if "arka" in k:
        arka_ac(me, np.array([v.co for v in me.vertices]), UV_(me, w, h), T, *k["arka"])
    kay = bpy.data.images.load(f"{kaynak}/{k['dosya']}")
    gw, gh = kay.size
    G = np.array(kay.pixels[:], np.float32).reshape(gh, gw, 4)[::-1, :, :3]
    yamala(me, im, T, G, k["yama"])
    bpy.data.images.remove(kay)
    bitir(ad, yol, sade, len(k["yama"]), "yama")


def isle(ad, sade, kaynak):
    k = YUZ[ad]
    yedek, yol = os.path.abspath(f"{sade}/{ad}_yuzsuz.blend"), os.path.abspath(f"{sade}/{ad}.blend")
    if not os.path.exists(yedek):
        bpy.ops.wm.open_mainfile(filepath=yol)
        bpy.ops.wm.save_as_mainfile(filepath=yedek)
    bpy.ops.wm.open_mainfile(filepath=yedek)
    o = bpy.data.objects["sade"]
    me = o.data
    P = np.array([v.co for v in me.vertices])
    if "delik" in k:
        print("kapanan delik:", delik_kapat(me, k["delik"]))
        P = np.array([v.co for v in me.vertices])
    if "cevir" in k:
        me.vertices.foreach_set("co", cevir(P, *k["cevir"]).ravel())
        me.update()
        P = np.array([v.co for v in me.vertices])
    if "yama" in k:
        yamali(ad, k, me, kaynak, yol, sade)
        return
    ort = k["ort"] if "ort" in k else (P[:, 1].min() + P[:, 1].max()) / 2
    yy_, xx_ = map(np.array, zip(*k["yatay"]))
    zz_, dd_ = map(np.array, zip(*k["dikey"][::-1]))
    c = max(0, len(zz_) - 4)  # beşinci nokta çenedir
    agiz, burun, tepe = zz_[c], zz_[c + 1], zz_[-1]
    genis = yy_[-1] - yy_[0]

    def uzat(v, a, b):
        """Aralıklı eşleme; uçların dışında aynı eğimle sürer."""
        v = np.asarray(v, float)
        o = np.interp(v, a, b)
        o = np.where(v < a[0], b[0] + (v - a[0]) * (b[1] - b[0]) / (a[1] - a[0]), o)
        return np.where(v > a[-1], b[-1] + (v - a[-1]) * (b[-1] - b[-2]) / (a[-1] - a[-2]), o)
    px = lambda y: uzat(y - ort, yy_, xx_)  # noqa: E731
    py = lambda z: uzat(z, zz_, dd_)  # noqa: E731
    if "tekgoz" in k:
        gy, gz = ort + uzat(k["tekgoz"][0], xx_, yy_), uzat(-k["tekgoz"][1], -dd_, zz_)
    else:
        gy, gz = ort + (yy_[0] + yy_[-1]) / 2, zz_[-2]
    N = np.array([v.normal for v in me.vertices])
    if "tekgoz" in k:
        P = tekgoz(me, P, N, gy, gz, genis, burun)
        N = np.array([v.normal for v in me.vertices])

    im = next(n.image for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE")
    w, h = im.size
    T = np.array(im.pixels[:]).reshape(h, w, 4)
    if "boya" in k:
        boya(me, np.array([v.co for v in me.vertices]), UV_(me, w, h), T, k["boya"])
    if "arka" in k:
        arka_ac(me, P, UV_(me, w, h), T, *k["arka"])
    if "ten" in k:
        ten_rengi(me, P, UV_(me, w, h), T, k["ten"], *k.get("ten_renk", ()))
    if "sac" in k:
        sac_rengi(me, P, UV_(me, w, h), T, k["sac"])
    kay = bpy.data.images.load(f"{kaynak}/{k['dosya']}")
    gw, gh = kay.size
    G = np.array(kay.pixels[:]).reshape(gh, gw, 4)[::-1, :, :3]
    if "tum" in k:
        genel_renk(T, k)
    if "kor" in k:
        kor_isle(me, P, N, UV_(me, w, h), T, G, px, py, *k["kor"])
    # yüz, dokunun üstüne eklenen şeride önden izdüşümüyle taşınır; kenarlarda eski renge karışır
    SERIT = 256
    UV = np.array([d.uv for d in me.uv_layers.active.data]) * (w, h)
    alt, ust = agiz - genis * 0.45, tepe + (0 if "tekgoz" in k else genis * 0.25)
    olc = (SERIT - 8) / (ust - alt)
    orta = ort + (yy_[0] + yy_[-1]) / 2
    dol = lambda p: np.c_[(p[:, 1] - orta + genis * 0.65) * olc + 4, (p[:, 2] - alt) * olc + 4]  # noqa: E731
    yakin = (abs(P[:, 1] - gy) < genis * 0.35) & (P[:, 2] > burun) & (P[:, 2] < gz + 0.03) & (N[:, 0] > 0.2)
    xon = np.percentile(P[yakin, 0], 20)
    sec = [f for f in me.polygons if P[f.vertices[:], 2].min() > alt and P[f.vertices[:], 2].max() <= ust + 1e-6 and abs(P[f.vertices[:], 1] - orta).max() < genis * 0.62
           and P[f.vertices[:], 0].min() > xon - genis * k.get("derin", 0.35) and f.normal.x > 0.2]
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
        t = B @ UV[l] - 0.5
        t0 = np.floor(t).astype(int)
        t = t - t0
        ornek = sum(((ax * t[:, 0] + (1 - ax) * (1 - t[:, 0])) * (ay * t[:, 1] + (1 - ay) * (1 - t[:, 1])))[:, None]
                    * T[np.clip(t0[:, 1] + ay, 0, h - 1), np.clip(t0[:, 0] + ax, 0, w - 1)] for ax in (0, 1) for ay in (0, 1))
        e = np.sqrt(((p[:, 1] - gy) / (genis * (0.5 if "tekgoz" in k else 0.6))) ** 2 + (np.where(p[:, 2] > gz, (p[:, 2] - gz) / (ust - gz), (gz - p[:, 2]) / (gz - alt))) ** 2)
        Y[qa[:, 1], qa[:, 0]] = ornek
        agir[qa[:, 1], qa[:, 0]] = adim(*((0.2, 0.5) if "tekgoz" in k else (0.05, 0.3)), n[:, 0]) * (1 - adim(0.75, 0.98, e))
        maske[q[ic, 1], q[ic, 0]] = True
    yy, xx = np.mgrid[0:SERIT, 0:w]
    renk = G[np.clip(py((yy + 0.5 - 4) / olc + alt), 0, gh - 1).astype(int), np.clip(px((xx + 0.5 - 4) / olc + orta - genis * 0.65), 0, gw - 1).astype(int)]
    if "cevre" in k:  # görselde yüzün dışında kalan küpe, saç modele basılmaz
        from PIL import Image, ImageDraw, ImageFilter
        c = Image.new("L", (gw, gh))
        ImageDraw.Draw(c).polygon(k["cevre"], fill=255)
        c = np.array(c.filter(ImageFilter.GaussianBlur(8)), np.float32) / 255
        agir *= c[np.clip(py((yy + 0.5 - 4) / olc + alt), 0, gh - 1).astype(int), np.clip(px((xx + 0.5 - 4) / olc + orta - genis * 0.65), 0, gw - 1).astype(int)]
    k_ = agir > 0.6
    kazanc = k["kazanc"] if "kazanc" in k else np.clip(np.median(Y[k_][:, :3], 0) / np.median(renk[k_], 0), 0.8, 1.35)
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
    bitir(ad, yol, sade, len(sec), "yüz, kazanç", np.round(kazanc, 2))


if __name__ == "__main__":
    for ad in sys.argv[3:]:
        isle(ad, sys.argv[1], sys.argv[2])
