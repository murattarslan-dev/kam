/// Kahramanlara ekipman gibi takılan Töz'ler (Murat 19 Ara, onaylı).
///
/// - Yuva: sahip olunan kademe başına 1 (1/2/3).
/// - Tarif Hayat Ağacı araştırmasıyla açılır; hikaye bitmeden Töz yok.
/// - Her kopya akçe + cevherle üretilir; bir kopya tek kahramanda durur,
///   ücretsiz sökülür; aynı tarif bir kahramana bir kez takılır.
/// - Yalnız elementi (element Töz'ü) ya da takımı (takım Töz'ü) uyan
///   kahramana takılır.
/// - Element Töz'leri pasif, takım Töz'leri savaşta bir kez elle kullanılan
///   3. Töz.
///
/// Tarifler ve kurallar ortak pakette (packages/kam_core), kopyalar ve
/// takılanlar sunucuda; üretme/takma/sökme sunucu eylemidir.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';

import '../server/game_server.dart';

export 'package:kam_core/kam_core.dart'
    show GearRecipe, gearRecipes, gearById, tozSlotsFor;

/// Oyuncunun Töz kopyaları ve kahramanlara takılı olanlar (okuma yüzü).
class TozForge extends ChangeNotifier {
  TozForge._() {
    GameServer.instance.addListener(notifyListeners);
  }

  static final TozForge instance = TozForge._();

  static GameServer get _s => GameServer.instance;

  int copiesOf(String recipe) => _s.data.tozCopiesOf(recipe);

  int equippedCount(String recipe) => _s.data.tozEquippedCount(recipe);

  /// Takılı olmayan kopya.
  int freeOf(String recipe) => _s.data.tozFreeOf(recipe);

  List<GearRecipe> equippedOn(String heroId) => _s.data.tozOn(heroId);

  static int slotsFor(int ownedTier) => tozSlotsFor(ownedTier);

  /// Tarif Hayat Ağacı'nda açıldı mı.
  bool isOpen(GearRecipe r) => _s.data.recipeOpen(r.id);

  /// Hikaye bitti mi (Töz ve araştırma bununla açılır).
  bool get treeOpen => _s.data.storyComplete;

  bool canCraft(GearRecipe r) =>
      isOpen(r) && _s.data.canAfford(akce: r.akce, ore: r.ore);

  Future<bool> craft(GearRecipe r) async =>
      (await _s.call('toz_craft', {'recipe': r.id})).ok;

  bool canEquip(HeroDef hero, GearRecipe r, {required int ownedTier}) =>
      _s.data.canEquipToz(hero, r);

  Future<bool> equip(
    HeroDef hero,
    GearRecipe r, {
    required int ownedTier,
  }) async =>
      (await _s.call('toz_equip', {'hero': hero.id, 'recipe': r.id})).ok;

  Future<void> unequip(String heroId, String recipe) =>
      _s.call('toz_unequip', {'hero': heroId, 'recipe': recipe});

  List<GearRecipe> activeOn(String heroId, int ownedTier) =>
      _s.data.tozActiveOn(heroId, ownedTier);

  /// Takılı Töz'ler ve Hayat Ağacı saldırı/savunması.
  Stats applyStats(Stats s, String heroId, int ownedTier) {
    final g = applyGearStats(s, activeOn(heroId, ownedTier));
    final def = coreHeroById[heroId];
    return def == null ? g : _s.data.researchFx.apply(def, g);
  }

  TozGear gearOf(String heroId, int ownedTier) =>
      gearFor(activeOn(heroId, ownedTier));

  Future<void> load() async {}
}
