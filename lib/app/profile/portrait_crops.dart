/// Profil resmi kırpımları (Murat 19 Ara): her kahraman portresinde
/// yüzün dairede ortalanacağı kare. Değerler portreye göre oran:
/// (merkez x, merkez y, kare kenarı / genişlik). Portreler 360×532.
/// Otomatik hesaplanıp (başın üstü) gözle düzeltildi; yeni portrede
/// kayıt yoksa [defaultPortraitCrop] kullanılır.
library;

const portraitAspect = 532 / 360;

const defaultPortraitCrop = (0.5, 0.36, 0.86);

const portraitCrops = <String, (double, double, double)>{
  'abra_1': (0.501, 0.424, 0.858),
  'abra_2': (0.501, 0.29, 0.858),
  'abra_3': (0.501, 0.313, 0.858),
  'alKarisi_1': (0.501, 0.525, 0.858),
  'alKarisi_2': (0.501, 0.467, 0.858),
  'alKarisi_3': (0.501, 0.336, 0.858),
  'arcura_1': (0.501, 0.548, 0.858),
  'arcura_2': (0.319, 0.607, 0.639),
  'arcura_3': (0.501, 0.29, 0.858),
  'bayanay_1': (0.639, 0.677, 0.722),
  'bayanay_2': (0.501, 0.413, 0.858),
  'bayanay_3': (0.583, 0.784, 0.639),
  'bozkurt_1': (0.501, 0.418, 0.858),
  'bozkurt_2': (0.501, 0.422, 0.858),
  'bozkurt_3': (0.501, 0.475, 0.858),
  'dagHani_1': (0.501, 0.497, 0.858),
  'dagHani_2': (0.501, 0.409, 0.858),
  'dagHani_3': (0.501, 0.537, 0.858),
  'huma_1': (0.501, 0.505, 0.858),
  'huma_2': (0.501, 0.493, 0.858),
  'huma_3': (0.501, 0.405, 0.858),
  'itbarak_1': (0.501, 0.493, 0.858),
  'itbarak_2': (0.501, 0.495, 0.858),
  'itbarak_3': (0.501, 0.422, 0.858),
  'kambar_1': (0.501, 0.507, 0.858),
  'kambar_2': (0.501, 0.473, 0.858),
  'kambar_3': (0.501, 0.467, 0.858),
  'merkut_1': (0.501, 0.569, 0.858),
  'merkut_2': (0.501, 0.546, 0.858),
  'merkut_3': (0.472, 0.489, 0.778),
  'sahmeran_1': (0.501, 0.443, 0.858),
  'sahmeran_2': (0.501, 0.441, 0.858),
  'sahmeran_3': (0.5, 0.564, 0.889),
  'semruk_1': (0.501, 0.539, 0.858),
  'semruk_2': (0.501, 0.633, 0.858),
  'semruk_3': (0.444, 0.564, 0.833),
  'talayHan_1': (0.501, 0.612, 0.858),
  'talayHan_2': (0.501, 0.454, 0.858),
  'talayHan_3': (0.501, 0.563, 0.858),
  'tepegoz_1': (0.501, 0.565, 0.858),
  'tepegoz_2': (0.583, 0.526, 0.833),
  'tepegoz_3': (0.501, 0.55, 0.858),
  'tulpar_1': (0.501, 0.439, 0.858),
  'tulpar_2': (0.501, 0.493, 0.858),
  'tulpar_3': (0.501, 0.475, 0.858),
  'yalcuk_1': (0.501, 0.403, 0.858),
  'yalcuk_2': (0.458, 0.62, 0.833),
  'yalcuk_3': (0.306, 0.714, 0.611),
  'yelbegen_1': (0.583, 0.508, 0.833),
  'yelbegen_2': (0.501, 0.672, 0.858),
  'yelbegen_3': (0.501, 0.638, 0.858),
  'yutpa_1': (0.5, 0.602, 1.0),
  'yutpa_2': (0.501, 0.413, 0.858),
  'yutpa_3': (0.5, 0.583, 1.0),
};
