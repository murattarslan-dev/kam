import 'package:kam_engine/kam_engine.dart';

/// Test kahramanlarının can/saldırı çarpanı. Roster kahramanları ×100
/// ölçekte (Murat 18 Ara); onlarla dövüşen grup testleri setUp'ta 100 yapar.
int statScale = 1;

HeroDef hero(
  String id, {
  Team team = Team.gok,
  HeroElement element = HeroElement.yel,
  int hp = 1000,
  int atk = 100,
  int def = 30,
  PassiveDef? passive,
  TozDef? toz1,
  TozDef? toz2,
}) => HeroDef(
  id: id,
  team: team,
  element: element,
  role: Role.vurucu,
  baseStats: Stats(hp: hp * statScale, attack: atk * statScale, defense: def),
  passive: passive,
  toz1: toz1,
  toz2: toz2,
);

UnitSetup unit(HeroDef def, {int ownedTier = 1, double hpRatio = 1}) =>
    UnitSetup(def: def, ownedTier: ownedTier, hpRatio: hpRatio);

/// İki tarafı da üçer nötr kahramanla kurar; istenen yerler değiştirilebilir.
Battle battle({
  List<UnitSetup>? aField,
  List<UnitSetup> aBench = const [],
  List<UnitSetup>? bField,
  List<UnitSetup> bBench = const [],
  Set<MiracleId> aMiracles = const {},
  Set<MiracleId> bMiracles = const {},
  Side first = Side.a,
  int seed = 42,
  BattleMode mode = BattleMode.story,
  List<ScenarioEvent> scenario = const [],
  Side? gentleman,
  bool miracleRoundLock = false,
  bool kutBonuses = false,
  Side? toreExempt,
}) {
  List<UnitSetup> neutral(String p) => [
    for (var i = 0; i < 3; i++) unit(hero('$p$i')),
  ];
  return Battle.start(
    BattleSetup(
      mode: mode,
      seed: seed,
      firstSide: first,
      gentleman: gentleman,
      miracleRoundLock: miracleRoundLock,
      kutBonuses: kutBonuses,
      toreExempt: toreExempt,
      a: SideSetup(
        field: aField ?? neutral('ha'),
        bench: aBench,
        miracles: aMiracles,
      ),
      b: SideSetup(
        field: bField ?? neutral('hb'),
        bench: bBench,
        miracles: bMiracles,
      ),
      scenario: scenario,
    ),
  );
}

extension BattleTestX on Battle {
  Unit u(String id) => state.unitById(id)!;

  ActionResult must(BattleAction a) {
    final r = apply(a);
    if (!r.accepted) throw StateError('Reddedildi: ${r.rejection}');
    return r;
  }

  void setKut(Side s, int kut) => state.sideOf(s).kut = kut;
}

/// Dostlara saldırı aurası veren örnek pasif (önder kahramanlar için).
const auraPassive = PassiveDef(
  id: 'aura',
  kind: PassiveKind.allyAttackAura,
  threshold: 0.30,
  valuesByTier: [
    [0.10, 0.25],
    [0.15, 0.30],
    [0.20, 0.40],
  ],
);
