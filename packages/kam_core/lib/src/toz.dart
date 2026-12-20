/// Kahramanlara ekipman gibi takılan Töz'ler (Murat 19 Ara, onaylı).
///
/// - Yuva: sahip olunan kademe başına 1 (1/2/3).
/// - Tarif Hayat Ağacı araştırmasıyla açılır (research.dart); hikaye
///   bitmeden Töz yok.
/// - Her kopya akçe + cevherle üretilir; bir kopya tek kahramanda durur,
///   ücretsiz sökülür; aynı tarif bir kahramana bir kez takılır.
/// - Yalnız elementi (element Töz'ü) ya da takımı (takım Töz'ü) uyan
///   kahramana takılır.
/// - Element Töz'leri pasif, takım Töz'leri savaşta bir kez elle kullanılan
///   3. Töz.
library;

import 'package:kam_engine/kam_engine.dart';

class GearRecipe {
  const GearRecipe({
    required this.id,
    this.element,
    this.team,
    required this.akce,
    required this.ore,
    this.attack = 0,
    this.hp = 0,
    this.defense = 0,
    this.siraHeal = 0,
    this.damageTaken = 0,
    this.critBonus = 0,
    this.evade = 0,
    this.manual,
  });

  final String id;

  /// Element Töz'ü ise elementi; takım Töz'ü ya da genel Töz ise null.
  final HeroElement? element;

  /// Takım Töz'ü ise takımı.
  final Team? team;

  final int akce;
  final Map<HeroElement, int> ore;

  /// Kurulumda 1. kademe statlarına işlenen oranlar.
  final double attack;
  final double hp;
  final double defense;

  final double siraHeal;
  final double damageTaken;
  final double critBonus;
  final double evade;

  /// Elle kullanılan Töz (takım Töz'leri).
  final TozDef? manual;

  bool get isManual => manual != null;

  /// Genel Töz (element ve takım yok) her kahramana uyar.
  bool get isUniversal => element == null && team == null;

  bool fits(HeroDef h) =>
      element != null ? h.element == element : team == null || h.team == team;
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
  // Hayat Ağacı gövdesi: Ata Yadigârı, her kahramana uyan genel Töz;
  // 3. kademedeki 3. yuvayı doldurur.
  GearRecipe(
    id: 'gear_ata_yadigari',
    akce: 2000,
    ore: _allOre(5),
    attack: 0.04,
    hp: 0.04,
    defense: 0.04,
  ),
];

final Map<String, GearRecipe> gearById = {for (final r in gearRecipes) r.id: r};

/// Sahip olunan kademeye göre yuva sayısı (1/2/3).
int tozSlotsFor(int ownedTier) => ownedTier.clamp(1, 3);

/// Takılı tariflerin saldırı/can oranlarını 1. kademe statlarına işler.
Stats applyGearStats(Stats s, Iterable<GearRecipe> active) {
  var atk = 0.0, hp = 0.0, def = 0.0;
  for (final r in active) {
    atk += r.attack;
    hp += r.hp;
    def += r.defense;
  }
  if (atk == 0 && hp == 0 && def == 0) return s;
  return Stats(
    hp: (s.hp * (1 + hp)).round(),
    attack: (s.attack * (1 + atk)).round(),
    defense: (s.defense * (1 + def)).round(),
  );
}

/// Takılı tariflerden motorun savaş içi Töz etkileri.
TozGear gearFor(Iterable<GearRecipe> active) {
  double heal = 0, dmg = 0, crit = 0, evade = 0;
  TozDef? manual;
  for (final r in active) {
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
