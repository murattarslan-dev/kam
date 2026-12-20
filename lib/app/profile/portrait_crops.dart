/// Kahraman profil resimleri (Murat 20 Ara): portreler kare (320×320) ve
/// kaynak görselden baş ortada, çevresinde her yandan %10 boşlukla
/// kesilir; yani dairede kırpım gerekmez, portrenin tamamı gösterilir.
/// Portreleri üreten betik ve baş kutuları: tool/portraits/make_portraits.py.
library;

/// Portrenin yükseklik / genişlik oranı.
const portraitAspect = 1.0;

/// Dairede gösterilecek kare (merkez x, merkez y, kenar / genişlik).
const defaultPortraitCrop = (0.5, 0.5, 1.0);
