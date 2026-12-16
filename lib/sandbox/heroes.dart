/// Motor test ekranı için 18 kahraman.
///
/// Takım ve element kararları kesin. Rol, stat ve Töz'ler (Bozkurt'un pasifi
/// dışında) GEÇİCİDİR: kahramanlar tasarlandıkça engine Roster'a taşınır ve
/// buradaki yer tutucular silinir.
library;

import 'package:kam_engine/kam_engine.dart';

class SandboxHero {
  const SandboxHero(this.name, this.def, {this.placeholder = true});

  final String name;
  final HeroDef def;

  /// Rol/stat/Töz geçici mi?
  final bool placeholder;
}

const _statsByRole = {
  Role.onder: Stats(hp: 1050, attack: 105, defense: 32),
  Role.vurucu: Stats(hp: 900, attack: 140, defense: 25),
  Role.kalkan: Stats(hp: 1400, attack: 80, defense: 40),
  Role.yardimci: Stats(hp: 950, attack: 95, defense: 30),
};

const _tozByRole = {
  Role.onder: (
    TozDef(
      id: 'gecici_cagri',
      kutCost: 3,
      cooldown: 3,
      target: TozTarget.none,
      effects: [TozTeamAttackBuff(percent: 0.20, sira: 2)],
    ),
    TozDef(
      id: 'gecici_onderDarbesi',
      kutCost: 4,
      cooldown: 4,
      target: TozTarget.enemy,
      effects: [TozDamage(multiplier: 1.8, ignoreDefense: true)],
    ),
  ),
  Role.vurucu: (
    TozDef(
      id: 'gecici_agirVurus',
      kutCost: 3,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: [TozDamage(multiplier: 1.6)],
    ),
    TozDef(
      id: 'gecici_yokEden',
      kutCost: 5,
      cooldown: 4,
      target: TozTarget.enemy,
      effects: [TozDamage(multiplier: 2.2, ignoreDefense: true)],
    ),
  ),
  Role.kalkan: (
    TozDef(
      id: 'gecici_siper',
      kutCost: 3,
      cooldown: 3,
      target: TozTarget.none,
      effects: [TozTeamHeal(percent: 0.10)],
    ),
    TozDef(
      id: 'gecici_karsiVurus',
      kutCost: 4,
      cooldown: 4,
      target: TozTarget.enemy,
      effects: [TozDamage(multiplier: 1.5)],
    ),
  ),
  Role.yardimci: (
    TozDef(
      id: 'gecici_sifa',
      kutCost: 3,
      cooldown: 3,
      target: TozTarget.none,
      effects: [TozTeamHeal(percent: 0.15)],
    ),
    TozDef(
      id: 'gecici_cosku',
      kutCost: 4,
      cooldown: 4,
      target: TozTarget.none,
      effects: [TozTeamAttackBuff(percent: 0.25, sira: 2)],
    ),
  ),
};

HeroDef _hero(String id, Team team, HeroElement element, Role role) {
  final toz = _tozByRole[role]!;
  return HeroDef(
    id: id,
    team: team,
    element: element,
    role: role,
    baseStats: _statsByRole[role]!,
    toz1: toz.$1,
    toz2: toz.$2,
  );
}

/// Bozkurt: stat ve pasif kesin, Töz'leri henüz yok (geçici Önder Töz'leri).
final _bozkurt = HeroDef(
  id: Roster.bozkurt.id,
  team: Roster.bozkurt.team,
  element: Roster.bozkurt.element,
  role: Roster.bozkurt.role,
  baseStats: Roster.bozkurt.baseStats,
  passive: Roster.bozkurt.passive,
  toz1: _tozByRole[Role.onder]!.$1,
  toz2: _tozByRole[Role.onder]!.$2,
);

final List<SandboxHero> sandboxHeroes = [
  // Yer
  SandboxHero('Bozkurt', _bozkurt, placeholder: false),
  SandboxHero('Tepegöz', _hero('tepegoz', Team.yer, HeroElement.temur, Role.kalkan)),
  SandboxHero('Dağ Hanı', _hero('dagHani', Team.yer, HeroElement.toprak, Role.kalkan)),
  SandboxHero('Şahmeran', _hero('sahmeran', Team.yer, HeroElement.sub, Role.yardimci)),
  SandboxHero('Arçura', _hero('arcura', Team.yer, HeroElement.agac, Role.vurucu)),
  SandboxHero('Bayanay', _hero('bayanay', Team.yer, HeroElement.agac, Role.vurucu)),
  // Gök
  SandboxHero('Merküt', _hero('merkut', Team.gok, HeroElement.yel, Role.onder)),
  SandboxHero('Tulpar', _hero('tulpar', Team.gok, HeroElement.yel, Role.vurucu)),
  SandboxHero('Hüma', _hero('huma', Team.gok, HeroElement.od, Role.yardimci)),
  SandboxHero('Abra', _hero('abra', Team.gok, HeroElement.sub, Role.kalkan)),
  SandboxHero('Talay Han', _hero('talayHan', Team.gok, HeroElement.sub, Role.kalkan)),
  SandboxHero('Yutpa', _hero('yutpa', Team.gok, HeroElement.od, Role.vurucu)),
  // Yeraltı
  SandboxHero('Yelbegen', _hero('yelbegen', Team.yeralti, HeroElement.yel, Role.onder)),
  SandboxHero('Semruk', _hero('semruk', Team.yeralti, HeroElement.od, Role.vurucu)),
  SandboxHero('Yalçuk', _hero('yalcuk', Team.yeralti, HeroElement.toprak, Role.kalkan)),
  SandboxHero('Al Karısı', _hero('alKarisi', Team.yeralti, HeroElement.sub, Role.yardimci)),
  SandboxHero('Itbarak', _hero('itbarak', Team.yeralti, HeroElement.temur, Role.vurucu)),
  SandboxHero('Kambar', _hero('kambar', Team.yeralti, HeroElement.agac, Role.kalkan)),
];

final Map<String, SandboxHero> heroById = {
  for (final h in sandboxHeroes) h.def.id: h,
};

/// Test ekranında düzenlenen şablonlar (yalnız uygulama açıkken saklanır).
final Map<String, HeroDef> heroDefOverrides = {};

/// Kahramanın şu anki şablonu: düzenlendiyse düzenlenmiş hali.
HeroDef currentDef(String id) => heroDefOverrides[id] ?? heroById[id]!.def;
