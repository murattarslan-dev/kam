import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

/// Hikaye savaşlarının ortak hamleleri ve ağır darbe (Murat 24 Ara).
Battle _battle({
  bool tactics = true,
  Side? heavySide = Side.b,
  int seed = 5,
  List<UnitSetup> bench = const [],
  int foeHp = 400000,
}) => Battle.start(
  BattleSetup(
    mode: BattleMode.practice,
    seed: seed,
    firstSide: Side.a,
    a: SideSetup(
      field: const [
        UnitSetup(def: Roster.dagHani),
        UnitSetup(def: Roster.tulpar),
        UnitSetup(def: Roster.arcura),
      ],
      bench: bench,
    ),
    b: SideSetup(
      field: [
        UnitSetup(
          def: Roster.kambar,
          baseStats: Stats(hp: foeHp, attack: 10000, defense: 40),
        ),
      ],
    ),
    tactics: tactics,
    heavySide: heavySide,
  ),
);

/// Ağır darbenin hazırlandığı 2. tura gelir.
Battle _round2({int seed = 5, List<UnitSetup> bench = const []}) {
  final b = _battle(seed: seed, bench: bench);
  b.apply(const Pass(Side.a));
  b.apply(const Pass(Side.b));
  expect(b.state.round, 2);
  return b;
}

DamageDealt? _heavyHit(ActionResult r) => r.events
    .whereType<DamageDealt>()
    .where((e) => e.cause == Battle.heavyCause)
    .firstOrNull;

void main() {
  test('güçlü vuruş 2 Kut harcar ve 1,8 kat vurur', () {
    final b = _battle();
    final u = b.state.unitById('a1')!, t = b.state.unitById('b0')!;
    // Kut harcanınca Kut gücü de düşer: beklenen, harcandıktan sonraki hasar.
    final kut = b.state.sideOf(Side.a).kut;
    final r = b.apply(
      const Attack(Side.a, attackerId: 'a1', targetId: 'b0', power: true),
    );
    expect(b.state.sideOf(Side.a).kut, kut - Rules.powerStrikeCost);
    final d = r.events.whereType<DamageDealt>().first;
    expect(d.cause, Battle.powerStrikeCause);
    expect(d.crit || d.miss, isFalse);
    expect(d.amount, b.damageOf(u, t, multiplier: 1.8));
  });

  test('siper saldırı hakkını yer, rakibin sırasında hasarı %60 azaltır', () {
    final b = _battle(heavySide: null);
    final u = b.state.unitById('a0')!, foe = b.state.unitById('b0')!;
    final kut = b.state.sideOf(Side.a).kut;
    expect(b.apply(const Guard(Side.a, unitId: 'a0')).accepted, isTrue);
    expect(b.canAttackVisible('a0'), isFalse);
    expect(b.state.sideOf(Side.a).kut, kut - Rules.guardCost);
    final guarded = b.damageOf(foe, u);
    expect(
      guarded,
      closeTo(b.damageOf(foe, u, applyReduction: false) * 0.4, 2),
    );
    b.apply(const Pass(Side.a));
    expect(u.statusOf(StatusKind.damageReduction), isNotNull);
    b.apply(const Pass(Side.b));
    expect(u.statusOf(StatusKind.damageReduction), isNull);
  });

  test('kapalıyken ve Kut yetmeyince reddedilir', () {
    final off = _battle(tactics: false);
    const power = Attack(Side.a, attackerId: 'a1', targetId: 'b0', power: true);
    const guard = Guard(Side.a, unitId: 'a0');
    expect(off.apply(power).rejection!.code, RejectionCode.tacticsOff);
    expect(off.apply(guard).rejection!.code, RejectionCode.tacticsOff);
    final poor = _battle()..state.sideOf(Side.a).kut = 1;
    expect(poor.apply(power).rejection!.code, RejectionCode.notEnoughKut);
    expect(poor.apply(guard).rejection!.code, RejectionCode.notEnoughKut);
    expect(poor.canAttackVisible('a0'), isTrue);
  });

  test('ağır darbe 2, 5, 8. turda hazırlanır, hedefe rakip sırasında iner', () {
    final b = _battle();
    final due = <int>[];
    while (b.state.round < 9) {
      if (b.state.heavy != null) due.add(b.state.round);
      for (final u in b.state.sideOf(Side.a).units) {
        u.hp = u.maxHp;
      }
      b.apply(const Pass(Side.a));
      expect(b.state.heavy, isNull);
      expect(b.canAttackVisible('b0'), !due.contains(b.state.round));
      b.apply(const Pass(Side.b));
    }
    expect(due, [2, 5, 8]);
  });

  test('takasla hedefin yerine geçen darbeyi alır', () {
    final b = _round2(bench: const [UnitSetup(def: Roster.abra)]);
    final slot = b.state.heavy!.slot;
    final aimed = b.state.sideOf(Side.a).atSlot(slot)!;
    expect(
      b.apply(Swap(Side.a, fieldUnitId: aimed.id, benchUnitId: 'a3')).accepted,
      isTrue,
    );
    expect(_heavyHit(b.apply(const Pass(Side.a)))!.targetId, 'a3');
  });

  test('yeterli hasar darbeyi bozar, hazırlayan saldıramaz', () {
    final b = _round2();
    final h = b.state.heavy!;
    b.state.unitById('b0')!.hp -= h.need - 1;
    final r = b.apply(
      const Attack(Side.a, attackerId: 'a1', targetId: 'b0', power: true),
    );
    expect(r.events.whereType<HeavyBroken>(), hasLength(1));
    expect(_heavyHit(b.apply(const Pass(Side.a))), isNull);
    expect(b.canAttackVisible('b0'), isFalse);
  });

  test('bozma eşiği düz saldırılarla aşılmaz, güçlü vuruşlarla aşılır', () {
    var plain = 0;
    var power = 0;
    for (final p in [false, true]) {
      final b = _round2();
      final u = b.state.unitById('b0')!;
      final before = u.hp;
      for (final id in ['a0', 'a1', 'a2']) {
        b.apply(Attack(Side.a, attackerId: id, targetId: 'b0', power: p));
      }
      if (p) {
        power = before - u.hp;
        expect(b.state.heavy!.broken, isTrue);
      } else {
        plain = before - u.hp;
        expect(b.state.heavy!.broken, isFalse);
      }
    }
    expect(power, greaterThan(plain));
  });

  test('kopya, özet ve hamle biçimi yeni alanları taşır', () {
    final b = _round2();
    final copy = b.state.copy();
    expect(copy.hash, b.state.hash);
    copy.heavy!.broken = true;
    expect(copy.hash, isNot(b.state.hash));
    final a =
        decodeAction(
              encodeAction(
                const Attack(
                  Side.a,
                  attackerId: 'a0',
                  targetId: 'b0',
                  power: true,
                ),
              ),
            )
            as Attack;
    expect(a.power, isTrue);
    final g = decodeAction(encodeAction(const Guard(Side.a, unitId: 'a2')));
    expect((g as Guard).unitId, 'a2');
  });
}
