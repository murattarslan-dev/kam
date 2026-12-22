import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

import 'bot_test.dart' show duel;

Battle _battle(
  List<HeroDef> a,
  List<HeroDef> b, {
  int tier = 1,
  List<HeroDef> bench = const [],
}) {
  SideSetup side(List<HeroDef> f, [List<HeroDef> r = const []]) => SideSetup(
    field: [for (final d in f) UnitSetup(def: d, ownedTier: tier)],
    bench: [for (final d in r) UnitSetup(def: d, ownedTier: tier)],
    miracles: const {},
  );
  return Battle.start(
    BattleSetup(
      mode: BattleMode.practice,
      seed: 3,
      firstSide: Side.a,
      a: side(a, bench),
      b: side(b),
    ),
  );
}

Iterable<RuleTriggered> _rules(List<BattleEvent> e, BattleRule r) =>
    e.whereType<RuleTriggered>().where((x) => x.rule == r);

/// Vuruş ıskalamayana dek sırayı döndürüp [from] ile [to]'ya vurur.
List<BattleEvent> _land(Battle b, String from, String to) {
  for (var i = 0; i < 20; i++) {
    final events = b
        .apply(Attack(Side.a, attackerId: from, targetId: to))
        .events;
    if (events.whereType<DamageDealt>().any((d) => !d.miss)) return events;
    b.apply(const Pass(Side.a));
    b.apply(const Pass(Side.b));
  }
  fail('vuruş inmedi');
}

void main() {
  test('Ağaç Boyu: eşik altına inince bir kez söylenir, rozeti değişir', () {
    final b = _battle([Roster.tulpar], [Roster.arcura]);
    expect(_rules(b.openingEvents, BattleRule.treeTall), hasLength(1));
    final x = b.state.unitById('b0')!;
    x.hp = (x.maxHp * 0.52).round();
    final cue = _rules(_land(b, 'a0', 'b0'), BattleRule.barkSkin).single;
    expect(cue.unitId, 'b0');
    expect(cue.value, 0.15);
    expect(
      b.activeRulesOf(x).map((r) => r.rule),
      containsAll([BattleRule.barkSkin, BattleRule.tevazu]),
    );
    b.apply(const Pass(Side.a));
    b.apply(const Pass(Side.b));
    x.hp = (x.maxHp * 0.4).round();
    expect(_rules(_land(b, 'a0', 'b0'), BattleRule.barkSkin), isEmpty);
  });

  test('Dişine Kan Değen: öldürünce yeniden saldırabileceği söylenir', () {
    final b = _battle([Roster.bozkurt], [Roster.arcura, Roster.arcura]);
    b.state.unitById('b0')!.hp = 1;
    final events = _land(b, 'a0', 'b0');
    expect(_rules(events, BattleRule.bloodFang).single.unitId, 'a0');
    expect(b.canAttackVisible('a0'), isTrue);
  });

  test('hale veren düşünce dostlarının artışının bittiği söylenir', () {
    final b = _battle([Roster.tulpar], [Roster.merkut, Roster.arcura]);
    expect(_rules(b.openingEvents, BattleRule.attackAura), hasLength(1));
    b.state.unitById('b0')!.hp = 1;
    final end = _rules(_land(b, 'a0', 'b0'), BattleRule.attackAura).single;
    expect(end.ended, isTrue);
  });

  test('Kut gücü eşikleri yükselirken birer kez söylenir', () {
    final b = _battle([Roster.tulpar], [Roster.arcura]);
    final said = [..._rules(b.openingEvents, BattleRule.kutPower)];
    for (var i = 0; i < 24; i++) {
      said.addAll(
        _rules(b.apply(Pass(b.state.current)).events, BattleRule.kutPower),
      );
    }
    for (final side in Side.values) {
      expect(
        said.where((e) => e.side == side).length,
        Rules.kutPowerCues.length,
      );
    }
  });

  test('hasar dökümünün çarpımı hesaplanan hasarı verir', () {
    var checked = 0;
    for (var seed = 0; seed < 12; seed++) {
      duel(
        const BotPersonality(),
        const BotPersonality(),
        seed: seed,
        onTurn: (b) {
          for (final x in b.state.active.field) {
            for (final y in b.state.sideOf(x.side.other).field) {
              final t = <DamageFactor>[];
              final dmg = b.damageOf(x, y, trace: t);
              expect(dmg, b.damageOf(x, y));
              var base = 0.0, bonus = 1.0, factor = 1.0;
              for (final f in t) {
                switch (f.kind) {
                  case DamageFactorKind.attack:
                    base = f.amount;
                  case DamageFactorKind.attackBonus:
                    bonus += f.value;
                  case DamageFactorKind.defenseNote:
                    break;
                  default:
                    factor *= f.value;
                }
              }
              expect(dmg, closeTo(base * bonus * factor, 1.01));
              checked++;
            }
          }
        },
      );
    }
    expect(checked, greaterThan(500));
  });
}
