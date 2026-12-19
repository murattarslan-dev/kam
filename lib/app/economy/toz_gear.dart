/// Kahramanlara ekipman gibi takılan Töz'ler (Murat 19 Ara, onaylı).
///
/// - Yuva: sahip olunan kademe başına 1 (1/2/3).
/// - Tarif araştırmayla açılır; araştırma ağı gelene kadar hepsi açık.
/// - Her kopya akçe + cevherle üretilir; bir kopya tek kahramanda durur,
///   ücretsiz sökülür; aynı tarif bir kahramana bir kez takılır.
/// - Yalnız elementi (element Töz'ü) ya da takımı (takım Töz'ü) uyan
///   kahramana takılır.
/// - Element Töz'leri pasif, takım Töz'leri savaşta bir kez elle kullanılan
///   3. Töz.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'wallet.dart';

class GearRecipe {
  const GearRecipe({
    required this.id,
    this.element,
    this.team,
    required this.akce,
    required this.ore,
    this.attack = 0,
    this.hp = 0,
    this.siraHeal = 0,
    this.damageTaken = 0,
    this.critBonus = 0,
    this.evade = 0,
    this.manual,
  });

  final String id;

  /// Element Töz'ü ise elementi; takım Töz'ü ise null.
  final HeroElement? element;

  /// Takım Töz'ü ise takımı.
  final Team? team;

  final int akce;
  final Map<HeroElement, int> ore;

  /// Kurulumda 1. kademe statlarına işlenen oranlar.
  final double attack;
  final double hp;

  final double siraHeal;
  final double damageTaken;
  final double critBonus;
  final double evade;

  /// Elle kullanılan Töz (takım Töz'leri).
  final TozDef? manual;

  bool get isManual => manual != null;

  bool fits(HeroDef h) =>
      element != null ? h.element == element : h.team == team;
}

Map<HeroElement, int> _allOre(int n) => {
  for (final e in HeroElement.values) e: n,
};

/// Başlangıç kataloğu: 6 element (pasif) + 3 takım (elle) Töz'ü.
final List<GearRecipe> gearRecipes = [
  const GearRecipe(
    id: 'gear_koz_yuregi',
    element: HeroElement.od,
    akce: 1000,
    ore: {HeroElement.od: 20},
    attack: 0.06,
  ),
  const GearRecipe(
    id: 'gear_pinar_gozu',
    element: HeroElement.sub,
    akce: 1000,
    ore: {HeroElement.sub: 20},
    siraHeal: 0.03,
  ),
  const GearRecipe(
    id: 'gear_kaya_sirti',
    element: HeroElement.toprak,
    akce: 1000,
    ore: {HeroElement.toprak: 20},
    damageTaken: 0.06,
  ),
  const GearRecipe(
    id: 'gear_kok_bagi',
    element: HeroElement.agac,
    akce: 1000,
    ore: {HeroElement.agac: 20},
    hp: 0.08,
  ),
  const GearRecipe(
    id: 'gear_bilenmis_demir',
    element: HeroElement.temur,
    akce: 1000,
    ore: {HeroElement.temur: 20},
    critBonus: 0.05,
  ),
  const GearRecipe(
    id: 'gear_esinti',
    element: HeroElement.yel,
    akce: 1000,
    ore: {HeroElement.yel: 20},
    evade: 0.05,
  ),
  GearRecipe(
    id: 'gear_toprak_sesi',
    team: Team.yer,
    akce: 1500,
    ore: _allOre(5),
    manual: const TozDef(
      id: 'gear_toprak_sesi',
      kutCost: 3,
      cooldown: 99,
      target: TozTarget.none,
      effects: [TozTeamAttackBuff(percent: 0.10, sira: 1)],
    ),
  ),
  GearRecipe(
    id: 'gear_gok_oku',
    team: Team.gok,
    akce: 1500,
    ore: _allOre(5),
    manual: const TozDef(
      id: 'gear_gok_oku',
      kutCost: 3,
      cooldown: 99,
      target: TozTarget.enemy,
      effects: [TozDamage(multiplier: 1.3)],
    ),
  ),
  GearRecipe(
    id: 'gear_kara_su',
    team: Team.yeralti,
    akce: 1500,
    ore: _allOre(5),
    manual: const TozDef(
      id: 'gear_kara_su',
      kutCost: 3,
      cooldown: 99,
      target: TozTarget.enemy,
      effects: [TozPoison(percent: 0.04, sira: 2)],
    ),
  ),
];

final Map<String, GearRecipe> gearById = {for (final r in gearRecipes) r.id: r};

/// Üretilen kopyalar ve kahramanlara takılı Töz'ler (telefonda; hesap kaydı
/// gelince sunucuya taşınır).
class TozForge extends ChangeNotifier {
  TozForge._();
  static final TozForge instance = TozForge._();

  static const _copiesKey = 'toz_copies';
  static const _equipKey = 'toz_equipped';

  final Map<String, int> _copies = {};

  /// Kahraman → takılı tarifler (yuva sırasıyla, en fazla 3).
  final Map<String, List<String>> _equipped = {};
  bool _loaded = false;

  int copiesOf(String recipe) => _copies[recipe] ?? 0;

  int equippedCount(String recipe) =>
      _equipped.values.where((l) => l.contains(recipe)).length;

  /// Takılı olmayan kopya.
  int freeOf(String recipe) => copiesOf(recipe) - equippedCount(recipe);

  List<GearRecipe> equippedOn(String heroId) => [
    for (final id in _equipped[heroId] ?? const <String>[])
      if (gearById[id] case final r?) r,
  ];

  /// Yuva sayısı: sahip olunan kademe kadar.
  static int slotsFor(int ownedTier) => ownedTier.clamp(1, 3);

  bool canCraft(GearRecipe r) =>
      Wallet.instance.canAfford(akce: r.akce, ore: r.ore);

  Future<bool> craft(GearRecipe r) async {
    if (!await Wallet.instance.spend(akce: r.akce, ore: r.ore)) return false;
    _copies[r.id] = copiesOf(r.id) + 1;
    notifyListeners();
    await _save();
    return true;
  }

  /// [hero]'ya takılabilir mi (uyum, boş yuva, boşta kopya, aynı tarif yok).
  bool canEquip(HeroDef hero, GearRecipe r, {required int ownedTier}) {
    final on = _equipped[hero.id] ?? const <String>[];
    return r.fits(hero) &&
        on.length < slotsFor(ownedTier) &&
        !on.contains(r.id) &&
        freeOf(r.id) > 0;
  }

  Future<bool> equip(
    HeroDef hero,
    GearRecipe r, {
    required int ownedTier,
  }) async {
    if (!canEquip(hero, r, ownedTier: ownedTier)) return false;
    (_equipped[hero.id] ??= []).add(r.id);
    notifyListeners();
    await _save();
    return true;
  }

  Future<void> unequip(String heroId, String recipe) async {
    final on = _equipped[heroId];
    if (on == null || !on.remove(recipe)) return;
    if (on.isEmpty) _equipped.remove(heroId);
    notifyListeners();
    await _save();
  }

  /// Savaşta işleyen etkiler: yuva sayısını aşan (kademe düşmüş) Töz'ler
  /// sayılmaz.
  List<GearRecipe> activeOn(String heroId, int ownedTier) =>
      equippedOn(heroId).take(slotsFor(ownedTier)).toList();

  /// 1. kademe statlarına işlenen saldırı/can artışı.
  Stats applyStats(Stats s, String heroId, int ownedTier) {
    var atk = 0.0, hp = 0.0;
    for (final r in activeOn(heroId, ownedTier)) {
      atk += r.attack;
      hp += r.hp;
    }
    if (atk == 0 && hp == 0) return s;
    return Stats(
      hp: (s.hp * (1 + hp)).round(),
      attack: (s.attack * (1 + atk)).round(),
      defense: s.defense,
    );
  }

  TozGear gearOf(String heroId, int ownedTier) {
    double heal = 0, dmg = 0, crit = 0, evade = 0;
    TozDef? manual;
    for (final r in activeOn(heroId, ownedTier)) {
      heal += r.siraHeal;
      dmg += r.damageTaken;
      crit += r.critBonus;
      evade += r.evade;
      manual ??= r.manual;
    }
    return TozGear(
      siraHeal: heal,
      damageTaken: dmg,
      critBonus: crit,
      evade: evade,
      manual: manual,
    );
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final e in prefs.getStringList(_copiesKey) ?? const <String>[]) {
        final i = e.lastIndexOf('=');
        final n = i > 0 ? int.tryParse(e.substring(i + 1)) : null;
        if (n != null) _copies[e.substring(0, i)] = n;
      }
      for (final e in prefs.getStringList(_equipKey) ?? const <String>[]) {
        final i = e.indexOf('=');
        if (i <= 0) continue;
        _equipped[e.substring(0, i)] = e
            .substring(i + 1)
            .split(',')
            .where(gearById.containsKey)
            .toList();
      }
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_copiesKey, [
        for (final e in _copies.entries) '${e.key}=${e.value}',
      ]);
      await prefs.setStringList(_equipKey, [
        for (final e in _equipped.entries) '${e.key}=${e.value.join(',')}',
      ]);
    } catch (_) {
      // Kayıt yapılamazsa yalnız bu oturumda geçerli kalır.
    }
  }

  @visibleForTesting
  void debugReset() {
    _copies.clear();
    _equipped.clear();
    _loaded = false;
    notifyListeners();
  }
}
