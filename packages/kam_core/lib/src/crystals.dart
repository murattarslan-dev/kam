/// Kristal paketleri (Murat 22 Ara: gerçek parayla yalnız kristal satılır).
///
/// [CrystalPack.id] Google Play ve App Store'daki ürün kimliğidir (tüketilebilir, bir
/// kerelik ürün). Fiyat burada durmaz: mağaza oyuncunun para biriminde
/// verir. Kristali sunucu, satın almanın imzasını doğruladıktan sonra ekler
/// (supabase/functions/game/iap.ts → `iap_grant`).
library;

class CrystalPack {
  const CrystalPack(this.id, this.crystals, {this.bonus = 0});

  final String id;

  /// Bonus dahil toplam kristal.
  final int crystals;

  /// Toplamın içindeki bonus.
  final int bonus;
}

const crystalPacks = [
  CrystalPack('kristal_1', 100),
  CrystalPack('kristal_2', 550, bonus: 50),
  CrystalPack('kristal_3', 1200, bonus: 200),
  CrystalPack('kristal_4', 2600, bonus: 600),
];

final Map<String, CrystalPack> crystalPackById = {
  for (final p in crystalPacks) p.id: p,
};
