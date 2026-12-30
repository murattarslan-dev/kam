import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Kritik zamanlama halkası (Murat 30 Ara): kritik yine şansla gelir, çarpanı
/// 1,5-2,5 arasında oyuncunun zamanlaması belirler.
void main() {
  setUpAll(() => statScale = 100);
  tearDownAll(() => statScale = 1);

  const hit = Attack(Side.a, attackerId: 'a0', targetId: 'b0');
  DamageDealt dealt(Battle b, BattleAction a) =>
      b.must(a).events.whereType<DamageDealt>().first;

  int seedWhere(bool crit) {
    for (var seed = 1; ; seed++) {
      final d = dealt(battle(seed: seed), hit);
      if (d.crit == crit && !d.miss) return seed;
    }
  }

  test('çarpan tutturulan orandır, dokunulmazsa 1,5', () {
    final seed = seedWhere(true);
    final plain = battle(seed: seed);
    final base = plain.damageOf(
      plain.state.unitById('a0')!,
      plain.state.unitById('b0')!,
    );
    int at(int? p) => dealt(
      battle(seed: seed),
      p == null ? hit : withCritPercent(hit, p),
    ).amount;
    expect(at(null), closeTo(base * 1.5, 2));
    expect(at(150), at(null));
    expect(at(200), closeTo(base * 2, 2));
    expect(at(250), closeTo(base * 2.5, 2));
    // Motor sınırın dışına çıkmaz.
    expect(at(900), at(250));
  });

  test('kritik değilse çarpan hiçbir şeyi değiştirmez', () {
    final seed = seedWhere(false);
    final a = battle(seed: seed), b = battle(seed: seed);
    expect(a.critTargetOf(hit), isNull);
    a.must(hit);
    b.must(withCritPercent(hit, 250));
    expect(b.state.hash, a.state.hash);
  });

  test('halka yalnız kritik gelecekse açılır ve savaşı değiştirmez', () {
    var crits = 0;
    for (var seed = 1; seed <= 1000; seed++) {
      final b = battle(seed: seed);
      final before = b.state.hash;
      final target = b.critTargetOf(hit);
      expect(b.state.hash, before);
      final d = dealt(b, hit);
      expect(target, d.crit ? 'b0' : isNull, reason: 'tohum $seed');
      if (d.crit) crits++;
    }
    expect(crits, inInclusiveRange(10, 60));
  });

  test('insan rakipte iki uygulama da bilmiyorsa halka kapalı', () {
    final seed = seedWhere(true);
    BattleSetup setup(bool a, bool b) {
      SideSetup side(String p, bool ring) => SideSetup(
        field: [for (var i = 0; i < 3; i++) unit(hero('$p$i'))],
        critRing: ring,
      );
      return BattleSetup(
        mode: BattleMode.friendly,
        seed: seed,
        firstSide: Side.a,
        a: side('a', a),
        b: side('b', b),
      );
    }

    final timed = withCritPercent(hit, 250);
    final old = Battle.start(setup(true, false));
    expect(old.critTargetOf(hit), isNull);
    final open = Battle.start(setup(true, true));
    expect(open.critTargetOf(hit), 'b0');
    final low = dealt(old, timed), high = dealt(open, timed);
    expect(low.critPercent, isNull);
    expect(high.critPercent, 250);
    expect(high.amount, greaterThan(low.amount));
    // Kurulum kabloda da korunur; eski paketin tarafı alanı yazmaz.
    expect(encodeSide(setup(true, true).a)['ring'], isTrue);
    expect(encodeSide(setup(true, false).b).containsKey('ring'), isFalse);
  });

  test('hamle kabloda çarpanı taşır, sınır dışını reddeder', () {
    final j = encodeAction(withCritPercent(hit, 230));
    expect(j['c'], 230);
    expect((decodeAction(j) as Attack).critPercent, 230);
    expect(encodeAction(hit).containsKey('c'), isFalse);
    for (final bad in [149, 251, 200.5, '200']) {
      expect(
        () => decodeAction({...j, 'c': bad}),
        throwsA(isA<WireFormatException>()),
      );
    }
    final toz = encodeAction(
      withCritPercent(const UseToz(Side.a, unitId: 'a0', index: 1), 180),
    );
    expect((decodeAction(toz) as UseToz).critPercent, 180);
  });
}
