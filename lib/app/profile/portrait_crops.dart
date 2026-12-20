/// Kahraman profil resimleri (Murat 20 Ara): portreler kare (320×320);
/// avatar dairesinde YÜZ görünen alanın ortadaki %80'inde durur, çerçeveyle
/// arasında her yandan %10 boşluk kalır (taç, boynuz, saç, kanat yüzü
/// küçültmez). Dairede kırpım gerekmez, portrenin tamamı gösterilir.
/// Portreleri üreten betik ve yüz kutuları: tool/portraits/make_portraits.py.
library;

/// Portrenin yükseklik / genişlik oranı.
const portraitAspect = 1.0;

/// Dairede gösterilecek kare (merkez x, merkez y, kenar / genişlik).
const defaultPortraitCrop = (0.5, 0.5, 1.0);
