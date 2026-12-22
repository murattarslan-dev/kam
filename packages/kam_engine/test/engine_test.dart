import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  group('Kut', () {
    test('savaş 8 Kut ile başlar, sıra başında +1, ikinci başlayan +1', () {
      final b = battle();
      expect(b.state.sideOf(Side.a).kut, Rules.startingKut + 1);
      b.must(const Pass(Side.a));
      expect(b.state.sideOf(Side.b).kut, Rules.startingKut + 2);
    });

    test('tavan', () {
      final b = battle();
      b.setKut(Side.a, Rules.kutCap);
      b.must(const Pass(Side.a));
      b.must(const Pass(Side.b));
      expect(b.state.sideOf(Side.a).kut, Rules.kutCap);
    });

    test('faiz: sıra başında elinde eşik kadar Kut olan +1 ek alır', () {
      final b = battle(kutBonuses: true);
      // Başlangıç Kut'u eşiğe eşit: ilk sırada faiz işler.
      expect(Rules.startingKut, Rules.kutInterestThreshold);
      expect(
        b.state.sideOf(Side.a).kut,
        Rules.startingKut + Rules.kutPerSira + Rules.kutInterest,
      );
      b.must(const Pass(Side.a));
      b.setKut(Side.a, Rules.kutInterestThreshold - 1);
      b.must(const Pass(Side.b));
      expect(
        b.state.sideOf(Side.a).kut,
        Rules.kutInterestThreshold - 1 + Rules.kutPerSira,
      );
    });

    test('elde tutulan Kut verilen hasarı artırır, alınanı azaltır', () {
      final b = battle(kutBonuses: true);
      final x = b.u('a0'), y = b.u('b0');
      b.setKut(Side.a, 0);
      b.setKut(Side.b, 0);
      expect(b.damageOf(x, y), (100 * 100 / 130).floor());
      b.setKut(Side.a, 10);
      expect(
        b.damageOf(x, y),
        (100 * 100 / 130 * (1 + 10 * Rules.kutPowerPerKut)).floor(),
      );
      expect(
        b.damageOf(y, x),
        (100 * 100 / 130 * (1 - 10 * Rules.kutPowerPerKut)).floor(),
      );
    });

    test('öldürme +2 Kut, kenara çekmek rakibe Kut vermez', () {
      final b = battle(
        bField: [unit(hero('hb0'), hpRatio: 0.01), unit(hero('hb1'))],
        bBench: [unit(hero('hb2'))],
        seed: 8,
      );
      final before = b.state.sideOf(Side.a).kut;
      b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      expect(b.u('b0').isAlive, isFalse);
      expect(b.state.sideOf(Side.a).kut, before + Rules.kutPerKill);

      b.must(const Pass(Side.a));
      final aKut = b.state.sideOf(Side.a).kut;
      b.must(const Swap(Side.b, fieldUnitId: 'b1', benchUnitId: 'b2'));
      expect(b.state.sideOf(Side.a).kut, aKut);
    });
  });

  group('Hasar', () {
    test('formül: saldırı × 100/(100+savunma) × element', () {
      final b = battle(
        aField: [unit(hero('x', element: HeroElement.sub))],
        bField: [unit(hero('y', element: HeroElement.od))],
      );
      final x = b.u('a0');
      final y = b.u('b0');
      expect(b.damageOf(x, y), (100 * 100 / 130 * 1.5).floor());
      expect(b.damageOf(y, x), (100 * 100 / 130 * 0.5).floor());
    });

    test('üstünlük döngüsü tam ve her element bir kez yener', () {
      expect(elementBeats.keys.toSet(), HeroElement.values.toSet());
      expect(elementBeats.values.toSet(), HeroElement.values.toSet());
    });

    test('Yer tevazu: alınan hasar %15 az', () {
      final b = battle(
        aField: [unit(hero('x'))],
        bField: [unit(hero('y', team: Team.yer))],
      );
      expect(
        b.damageOf(b.u('a0'), b.u('b0')),
        (100 * 100 / 130 * 0.85).floor(),
      );
    });

    test('Gök kibir: canı düşük saldırgana karşı savunma %25 düşer', () {
      final b = battle(
        aField: [unit(hero('x', team: Team.yeralti), hpRatio: 0.6)],
        bField: [unit(hero('y', team: Team.gok))],
      );
      // Yeraltı canı %50 üstünde, gözü kara yok.
      expect(
        b.damageOf(b.u('a0'), b.u('b0')),
        (100 * 100 / (100 + 30 * 0.75)).floor(),
      );
    });

    test('Yeraltı gözü kara: canı yarının altında saldırı +%25', () {
      final b = battle(
        aField: [unit(hero('x', team: Team.yeralti), hpRatio: 0.4)],
        bField: [unit(hero('y', team: Team.yeralti), hpRatio: 0.4)],
      );
      expect(b.effectiveAttack(b.u('a0')), 125);
    });

    test('besleme: Yel dostu sahadayken Od +%20', () {
      final b = battle(
        aField: [
          unit(hero('x', element: HeroElement.od)),
          unit(hero('w', element: HeroElement.yel)),
        ],
      );
      expect(b.effectiveAttack(b.u('a0')), closeTo(120, 1e-9));
      expect(b.effectiveAttack(b.u('a1')), 100);
    });

    test('besleme yedekten de gelir; ölü ve dinlenen yedek beslemez', () {
      final b = battle(
        aField: [
          unit(hero('x', element: HeroElement.od)),
          unit(hero('z', element: HeroElement.sub)),
        ],
        aBench: [unit(hero('w', element: HeroElement.yel))],
      );
      expect(b.effectiveAttack(b.u('a0')), closeTo(120, 1e-9));
      final w = b.u('a2');
      w.location = UnitLocation.withdrawn;
      w.restedSira = 0;
      expect(b.effectiveAttack(b.u('a0')), 100);
      w.restedSira = Rules.restSiraToReturn;
      expect(b.effectiveAttack(b.u('a0')), closeTo(120, 1e-9));
      w.location = UnitLocation.dead;
      expect(b.effectiveAttack(b.u('a0')), 100);
    });

    test('önder aurası: dostlar +%10, canı %30 altı +%25', () {
      final b = battle(
        aField: [
          unit(hero('onder', passive: auraPassive)),
          unit(hero('x', element: HeroElement.sub)),
          unit(hero('y', element: HeroElement.sub), hpRatio: 0.2),
        ],
      );
      expect(b.effectiveAttack(b.u('a1')), closeTo(110, 1e-9));
      expect(b.effectiveAttack(b.u('a2')), closeTo(125, 1e-9));
      // Aura sahibine işlemez.
      expect(b.effectiveAttack(b.u('a0')), 100);
    });
  });

  group('Bozkurt', () {
    Battle wolf({int ownedTier = 1, int seed = 8}) => battle(
      aField: [unit(Roster.bozkurt, ownedTier: ownedTier)],
      bField: [
        unit(hero('y0'), hpRatio: 0.01),
        unit(hero('y1'), hpRatio: 0.01),
        unit(hero('y2'), hpRatio: 0.01),
      ],
      seed: seed,
    );

    test('Dişine Kan Değen: öldürünce sırada bir kez daha saldırır', () {
      final b = wolf();
      b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      expect(b.u('b0').isAlive, isFalse);
      expect(b.state.current, Side.a);
      b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b1'));
      expect(b.u('b1').isAlive, isFalse);
      // 1. kademede zincir yok: üçüncü saldırı yok.
      final r = b.apply(const Attack(Side.a, attackerId: 'a0', targetId: 'b2'));
      expect(r.rejection?.code, RejectionCode.alreadyActed);
    });

    test('3. kademede her öldürmede yeniden saldırır', () {
      final b = wolf(ownedTier: 3, seed: 8);
      b.setKut(Side.a, 15);
      b.must(const Evolve(Side.a, unitId: 'a0'));
      b.must(const Evolve(Side.a, unitId: 'a0'));
      for (final t in ['b0', 'b1', 'b2']) {
        if (b.state.isOver) break;
        b.must(Attack(Side.a, attackerId: 'a0', targetId: t));
      }
      expect(b.state.outcome?.winner, Side.a);
    });

    test('2. kademede ek saldırı %20 sert vurur', () {
      final b = battle(
        aField: [unit(Roster.bozkurt, ownedTier: 2)],
        bField: [unit(hero('y0'), hpRatio: 0.01), unit(hero('y1', hp: 100000))],
        seed: 8,
      );
      b.must(const Evolve(Side.a, unitId: 'a0'));
      b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      final r = b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b1'));
      final hit = r.events.whereType<DamageDealt>().single;
      final plain = b.damageOf(b.u('a0'), b.u('b1'));
      final expected = b.damageOf(
        b.u('a0'),
        b.u('b1'),
        multiplier: 1.2,
        crit: hit.crit,
      );
      expect(hit.amount, expected);
      expect(hit.amount, greaterThan(plain));
    });

    test('Uluma: dostlar 2 sıra +%20, Bozkurt %20 iyileşir', () {
      final b = battle(
        aField: [
          unit(Roster.bozkurt, ownedTier: 2, hpRatio: 0.2),
          unit(hero('x', element: HeroElement.sub)),
          unit(hero('y', element: HeroElement.sub), hpRatio: 0.2),
        ],
      );
      b.must(const Evolve(Side.a, unitId: 'a0'));
      final before = b.u('a0').hp;
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1));
      expect(b.u('a0').hp - before, (b.u('a0').maxHp * 0.2).round());
      expect(b.u('a2').hp, b.u('a2').maxHp * 0.2);
      expect(b.effectiveAttack(b.u('a1')), closeTo(120, 1e-9));
      expect(b.effectiveAttack(b.u('a2')), closeTo(120, 1e-9));
      b.must(const Pass(Side.a));
      b.must(const Pass(Side.b));
      expect(b.effectiveAttack(b.u('a1')), closeTo(120, 1e-9));
      b.must(const Pass(Side.a));
      expect(b.effectiveAttack(b.u('a1')), 100);
    });
  });

  group('Katkı (savaş raporu)', () {
    test('Uluma ile güçlenen dostun vuruşunda Bozkurt destek puanı alır', () {
      final b = battle(
        aField: [
          unit(Roster.bozkurt, ownedTier: 2),
          unit(hero('x', element: HeroElement.sub)),
          unit(hero('y', element: HeroElement.sub)),
        ],
        bField: [
          unit(hero('e0', element: HeroElement.sub, hp: 100000)),
          unit(hero('e1', element: HeroElement.sub)),
          unit(hero('e2', element: HeroElement.sub)),
        ],
      );
      b.must(const Evolve(Side.a, unitId: 'a0'));
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1));
      final r = b.must(const Attack(Side.a, attackerId: 'a1', targetId: 'b0'));
      final hit = r.events.whereType<DamageDealt>().single;
      final c = r.events.whereType<ContributionEarned>().single;
      expect(c.unitId, 'a0');
      expect(c.kind, ContributionKind.support);
      expect(c.forUnitId, 'a1');
      expect(c.amount, (hit.amount * 20 / 120).floor());
    });

    test('besleyen element dostu destek puanı alır', () {
      final b = battle(
        aField: [
          unit(hero('od', element: HeroElement.od)),
          unit(hero('yel', element: HeroElement.yel)),
          unit(hero('z', element: HeroElement.sub)),
        ],
        bField: [
          unit(hero('e0', element: HeroElement.yel, hp: 100000)),
          unit(hero('e1')),
          unit(hero('e2')),
        ],
      );
      final r = b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      final c = r.events.whereType<ContributionEarned>().single;
      expect(c.unitId, 'a1');
      expect(c.cause, 'besleme');
    });

    test('yedekteki besleyen de destek puanı alır', () {
      final b = battle(
        aField: [
          unit(hero('od', element: HeroElement.od)),
          unit(hero('z', element: HeroElement.sub)),
        ],
        aBench: [unit(hero('yel', element: HeroElement.yel))],
        bField: [
          unit(hero('e0', element: HeroElement.yel, hp: 100000)),
          unit(hero('e1')),
        ],
      );
      final r = b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      final c = r.events.whereType<ContributionEarned>().single;
      expect(c.unitId, 'a2');
      expect(c.cause, 'besleme');
    });
  });

  group('Börü Yüreği', () {
    Battle guarded() {
      final b = battle(
        aField: [
          unit(Roster.bozkurt, ownedTier: 3),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: 5,
      );
      b.setKut(Side.a, 15);
      b.must(const Evolve(Side.a, unitId: 'a0'));
      b.must(const Evolve(Side.a, unitId: 'a0'));
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2));
      b.must(const Pass(Side.a));
      return b;
    }

    test('düşmanlar yalnız Bozkurt\'a saldırabilir', () {
      final b = guarded();
      final r = b.apply(const Attack(Side.b, attackerId: 'b0', targetId: 'a1'));
      expect(r.rejection?.code, RejectionCode.mustTargetTaunt);
      expect(
        b
            .apply(const Attack(Side.b, attackerId: 'b0', targetId: 'a0'))
            .accepted,
        isTrue,
      );
    });

    test('hasar yarıya iner, yarısı vurana yansır', () {
      final b = guarded();
      final bozkurt = b.u('a0');
      final plain = b.damageOf(b.u('b0'), bozkurt);
      final r = b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a0'));
      final hits = r.events.whereType<DamageDealt>().toList();
      final dealt = hits.firstWhere((h) => h.targetId == 'a0');
      expect(dealt.miss, isFalse);
      if (!dealt.crit) expect(dealt.amount, plain);
      final back = hits.firstWhere((h) => h.targetId == 'b0');
      expect(back.cause, 'yansima');
      expect(back.amount, (dealt.amount * 0.5).floor());
      expect(b.u('b0').hp, b.u('b0').maxHp - back.amount);
    });

    test('rakibin 2 sırasından sonra biter', () {
      final b = guarded();
      b.must(const Pass(Side.b));
      b.must(const Pass(Side.a));
      b.must(const Pass(Side.b));
      b.must(const Pass(Side.a));
      expect(b.u('a0').statuses, isEmpty);
      expect(
        b
            .apply(const Attack(Side.b, attackerId: 'b0', targetId: 'a1'))
            .accepted,
        isTrue,
      );
    });
  });

  group('Centilmenlik', () {
    bool critOn(int seed, {Side? gentleman}) {
      final b = battle(seed: seed, gentleman: gentleman);
      b.must(const Pass(Side.a));
      final r = b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a0'));
      return r.events.whereType<DamageDealt>().first.crit;
    }

    test('sırayı veren tarafın kritik şansı %5 (aynı tohumda üst küme)', () {
      var base = 0, gent = 0;
      for (var seed = 1; seed <= 2000; seed++) {
        final c0 = critOn(seed);
        final c1 = critOn(seed, gentleman: Side.b);
        if (c0) expect(c1, isTrue, reason: 'tohum $seed');
        base += c0 ? 1 : 0;
        gent += c1 ? 1 : 0;
      }
      expect(gent, greaterThan(base));
      expect(gent / 2000, closeTo(0.05 * 0.97, 0.015));
    });

    test('rakibin şansı değişmez, sırayı veren ilk başlayamaz', () {
      for (var seed = 1; seed <= 200; seed++) {
        final b0 = battle(seed: seed);
        final b1 = battle(seed: seed, gentleman: Side.b);
        final r0 = b0.must(
          const Attack(Side.a, attackerId: 'a0', targetId: 'b0'),
        );
        final r1 = b1.must(
          const Attack(Side.a, attackerId: 'a0', targetId: 'b0'),
        );
        expect(
          r1.events.whereType<DamageDealt>().first.crit,
          r0.events.whereType<DamageDealt>().first.crit,
        );
      }
      expect(() => battle(gentleman: Side.a), throwsArgumentError);
    });
  });

  group('Çekilme', () {
    test('hikayede çekilen hemen kaybeder', () {
      final b = battle();
      b.must(const Retreat(Side.a));
      expect(b.state.outcome?.winner, Side.b);
      expect(b.state.outcome?.reason, OutcomeReason.retreated);
    });

    test('PvP: rakip izin verirse çekilen kaybeder', () {
      final b = battle(mode: BattleMode.pvp);
      b.must(const Retreat(Side.a));
      expect(b.state.isOver, isFalse);
      // Cevap beklenirken başka hamle yok.
      expect(
        b.apply(const Pass(Side.a)).rejection?.code,
        RejectionCode.retreatPending,
      );
      expect(
        b.apply(const RetreatAnswer(Side.a, allow: true)).rejection?.code,
        RejectionCode.retreatPending,
      );
      b.must(const RetreatAnswer(Side.b, allow: true));
      expect(b.state.outcome?.winner, Side.b);
      expect(b.state.outcome?.reason, OutcomeReason.retreated);
    });

    Battle denyBattle(int seed) => battle(
      mode: BattleMode.pvp,
      seed: seed,
      bField: [
        unit(hero('hb0'), hpRatio: 0.5),
        unit(hero('hb1'), hpRatio: 0.9),
        unit(hero('hb2'), hpRatio: 0.7),
      ],
      bBench: [unit(hero('yb'))],
    );

    /// Cezanın çıktığı / çıkmadığı ilk tohum (olasılık %35, tohumdan).
    int seedWhere(bool punished) {
      for (var seed = 1; seed < 500; seed++) {
        final b = denyBattle(seed);
        b.must(const Retreat(Side.a));
        final r = b.must(const RetreatAnswer(Side.b, allow: false));
        if (r.events.whereType<RetreatDenied>().single.punished == punished) {
          return seed;
        }
      }
      throw StateError('tohum bulunamadı');
    }

    test('PvP: izin vermeyip ceza çıkmazsa savaş olduğu gibi sürer', () {
      final b = denyBattle(seedWhere(false));
      b.must(const Retreat(Side.a));
      final r = b.must(const RetreatAnswer(Side.b, allow: false));
      expect(r.events.whereType<RetreatDenied>().single.keptUnitId, isNull);
      for (final id in ['b0', 'b1', 'b2']) {
        expect(b.u(id).onField, isTrue);
      }
      expect(b.u('b1').hp, (b.u('b1').maxHp * 0.9).round());
      expect(b.state.isOver, isFalse);
      expect(b.state.current, Side.a);
    });

    test('ceza olasılığı yaklaşık %35 ve tohumla belirlenir', () {
      var punished = 0;
      for (var seed = 1; seed <= 400; seed++) {
        final b = denyBattle(seed);
        b.must(const Retreat(Side.a));
        final r = b.must(const RetreatAnswer(Side.b, allow: false));
        if (r.events.whereType<RetreatDenied>().single.punished) punished++;
        // Aynı tohum iki cihazda aynı sonucu verir.
        final twin = denyBattle(seed);
        twin.must(const Retreat(Side.a));
        final r2 = twin.must(const RetreatAnswer(Side.b, allow: false));
        expect(
          r2.events.whereType<RetreatDenied>().single.punished,
          r.events.whereType<RetreatDenied>().single.punished,
        );
      }
      expect(punished / 400, closeTo(0.35, 0.08));
    });

    test('PvP: izin vermeyen cezalanırsa tek kahraman ve %3 canla kalır', () {
      final b = battle(
        seed: seedWhere(true),
        mode: BattleMode.pvp,
        bField: [
          unit(hero('hb0'), hpRatio: 0.5),
          unit(hero('hb1'), hpRatio: 0.9),
          unit(hero('hb2'), hpRatio: 0.7),
        ],
        bBench: [unit(hero('yb'))],
      );
      b.must(const Retreat(Side.a));
      final r = b.must(const RetreatAnswer(Side.b, allow: false));
      expect(r.events.whereType<RetreatDenied>().single.keptUnitId, 'b1');
      final kept = b.u('b1');
      expect(kept.onField, isTrue);
      expect(kept.hp, (kept.maxHp * 0.03).round());
      for (final id in ['b0', 'b2', 'b3']) {
        expect(b.u(id).onField, isFalse);
        expect(b.u(id).deployable, isFalse);
      }
      // Diğerleri canlarıyla savaştan çıkar.
      expect(b.u('b0').hp, 500);
      // Savaş sürer, sıra hâlâ çekilmek isteyende.
      expect(b.state.isOver, isFalse);
      expect(b.state.current, Side.a);
      b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b1'));
    });

    test('töre muafı (24 saat içinde bağışlayan) hiç cezalanmaz', () {
      final seed = seedWhere(true);
      final b = battle(
        seed: seed,
        mode: BattleMode.pvp,
        toreExempt: Side.b,
        bField: [
          unit(hero('hb0'), hpRatio: 0.5),
          unit(hero('hb1'), hpRatio: 0.9),
          unit(hero('hb2'), hpRatio: 0.7),
        ],
        bBench: [unit(hero('yb'))],
      );
      b.must(const Retreat(Side.a));
      final r = b.must(const RetreatAnswer(Side.b, allow: false));
      final denied = r.events.whereType<RetreatDenied>().single;
      expect(denied.exempt, isTrue);
      expect(denied.punished, isFalse);
      for (final id in ['b0', 'b1', 'b2']) {
        expect(b.u(id).onField, isTrue);
      }
      expect(b.state.isOver, isFalse);
      expect(b.state.current, Side.a);
    });

    test('roller tersine dönünce muafiyet işlemez', () {
      // B muaf; ama çekilmek isteyen B, izin vermeyen A ise zar atılır.
      var punished = 0;
      for (var seed = 1; seed <= 200; seed++) {
        final b = battle(
          seed: seed,
          mode: BattleMode.pvp,
          first: Side.b,
          toreExempt: Side.b,
        );
        b.must(const Retreat(Side.b));
        final r = b.must(const RetreatAnswer(Side.a, allow: false));
        final denied = r.events.whereType<RetreatDenied>().single;
        expect(denied.exempt, isFalse);
        if (denied.punished) punished++;
      }
      expect(punished, greaterThan(0));
    });

    test('cevaplanacak istek yoksa cevap reddedilir', () {
      final b = battle(mode: BattleMode.pvp);
      expect(
        b.apply(const RetreatAnswer(Side.b, allow: true)).rejection?.code,
        RejectionCode.noRetreatToAnswer,
      );
    });
  });

  group('Sıra', () {
    test('her kahraman sırada bir kez saldırır', () {
      final b = battle(seed: 3);
      b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      final r = b.apply(const Attack(Side.a, attackerId: 'a0', targetId: 'b1'));
      expect(r.rejection?.code, RejectionCode.alreadyActed);
    });

    test('saldırılar bitse de sıra SIRAYI BİTİR\'e dek sürer', () {
      // Murat 18 Ara: sıra kendiliğinden bitmez.
      final b = battle(seed: 3);
      for (final id in ['a0', 'a1', 'a2']) {
        b.must(Attack(Side.a, attackerId: id, targetId: 'b0'));
      }
      expect(b.state.current, Side.a);
      b.must(const Pass(Side.a));
      expect(b.state.current, Side.b);
    });

    test('takas sıra harcamaz, giren hemen saldırır, çekilen dinlenir', () {
      final b = battle(
        aField: [
          unit(hero('ha0'), hpRatio: 0.5),
          unit(hero('ha1')),
          unit(hero('ha2')),
        ],
        aBench: [unit(hero('ya')), unit(hero('yb'))],
        seed: 5,
      );
      b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      b.must(const Swap(Side.a, fieldUnitId: 'a0', benchUnitId: 'a3'));
      b.must(const Attack(Side.a, attackerId: 'a3', targetId: 'b0'));
      expect(b.u('a0').location, UnitLocation.withdrawn);
      expect(b.u('a0').hp, 500);
      final r = b.apply(const Deploy(Side.a, benchUnitId: 'a0', slot: 0));
      expect(r.rejection?.code, RejectionCode.resting);
      // Bir sırada yalnız bir kenara çekme.
      final w = b.apply(const Withdraw(Side.a, unitId: 'a1'));
      expect(w.rejection?.code, RejectionCode.withdrawLimit);
      b.must(const Pass(Side.a));
      b.must(const Pass(Side.b));
      // 1. dinlenme: %5 can, henüz dönemez.
      expect(b.u('a0').hp, 500 + (1000 * Rules.restHealPercent).round());
      expect(
        b
            .apply(const Swap(Side.a, fieldUnitId: 'a1', benchUnitId: 'a0'))
            .rejection
            ?.code,
        RejectionCode.resting,
      );
      b.must(const Pass(Side.a));
      b.must(const Pass(Side.b));
      // 2. dinlenme bitti: geri döner.
      expect(b.u('a0').hp, 500 + 2 * (1000 * Rules.restHealPercent).round());
      b.must(const Swap(Side.a, fieldUnitId: 'a1', benchUnitId: 'a0'));
      expect(b.u('a0').onField, isTrue);
      expect(b.u('a1').location, UnitLocation.withdrawn);
    });

    test('dinlenmeye çekilenin Töz ve mucize etkileri silinir', () {
      final b = battle(
        aField: [
          unit(Roster.bozkurt, ownedTier: 2),
          unit(hero('x')),
          unit(hero('y')),
        ],
      );
      b.must(const Evolve(Side.a, unitId: 'a0'));
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1));
      expect(b.u('a1').statuses, isNotEmpty);
      b.must(const Withdraw(Side.a, unitId: 'a1'));
      expect(b.u('a1').statuses, isEmpty);
    });

    test('Yer Ağırkanlı: sahaya sürüldüğü sıra saldıramaz', () {
      final b = battle(aBench: [unit(hero('ya', team: Team.yer))]);
      b.must(const Swap(Side.a, fieldUnitId: 'a0', benchUnitId: 'a3'));
      final r = b.apply(const Attack(Side.a, attackerId: 'a3', targetId: 'b0'));
      expect(r.rejection?.code, RejectionCode.justDeployed);
      b.must(const Pass(Side.a));
      b.must(const Pass(Side.b));
      b.must(const Attack(Side.a, attackerId: 'a3', targetId: 'b0'));
    });

    test('sahada canlı kalmayan kaybeder, yedekte kahraman olsa bile', () {
      final b = battle(
        bField: [unit(hero('hb0'), hpRatio: 0.01)],
        bBench: [unit(hero('hb1'))],
        seed: 11,
      );
      b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      expect(b.state.outcome?.winner, Side.a);
      expect(b.state.outcome?.reason, OutcomeReason.fieldCleared);
    });

    test('ölen kahraman yerine biri sürülene dek sahada düşmüş kalır', () {
      final b = battle(
        bField: [
          unit(hero('hb0'), hpRatio: 0.01),
          unit(hero('hb1')),
          unit(hero('hb2')),
        ],
        bBench: [unit(hero('hb3'))],
        seed: 11,
      );
      b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      final side = b.state.sideOf(Side.b);
      expect(b.u('b0').isAlive, isFalse);
      expect(b.u('b0').slot, 0);
      expect(side.atSlot(0), isNull);
      expect(side.fallen.map((u) => u.id), ['b0']);
      expect(side.fieldWithFallen.length, 3);
      b.must(const Pass(Side.a));
      b.must(const Deploy(Side.b, benchUnitId: 'b3', slot: 0));
      expect(b.u('b0').slot, isNull);
      expect(side.fallen, isEmpty);
      expect(side.fieldWithFallen.map((u) => u.id), containsAll(['b1', 'b3']));
    });

    test('tur sonu can yüzdesinde sahada düşmüş 0 canla sayılır', () {
      final b = battle(
        bField: [
          unit(hero('hb0'), hpRatio: 0.01),
          unit(hero('hb1')),
          unit(hero('hb2')),
        ],
        seed: 11,
      );
      b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      while (!b.state.isOver) {
        b.must(Pass(b.state.current));
      }
      // Düşmüş sayılmasaydı B %100 ile berabere kalırdı.
      expect(b.state.outcome!.winner, Side.a);
      expect(b.state.outcome!.reason, OutcomeReason.roundLimit);
    });

    test('25 tur sonunda can yüzdesi farkı 5 puandan azsa berabere', () {
      final b = battle();
      for (var i = 0; i < Rules.maxRounds; i++) {
        b.must(const Pass(Side.a));
        if (b.state.isOver) break;
        b.must(const Pass(Side.b));
      }
      expect(b.state.isOver, isTrue);
      expect(b.state.outcome!.isDraw, isTrue);
      expect(b.state.round, Rules.maxRounds);
    });

    test('25 tur sonunda yüksek can yüzdesi kazanır', () {
      final b = battle(bField: [unit(hero('hb0'), hpRatio: 0.5)]);
      while (!b.state.isOver) {
        b.must(Pass(b.state.current));
      }
      expect(b.state.outcome!.winner, Side.a);
      expect(b.state.outcome!.reason, OutcomeReason.roundLimit);
    });

    test('üst üste iki sıra kaçıran çekilmiş sayılır', () {
      final b = battle();
      b.must(const SiraTimeout(Side.a));
      b.must(const Pass(Side.b));
      b.must(const SiraTimeout(Side.a));
      expect(b.state.outcome?.winner, Side.b);
      expect(b.state.outcome?.reason, OutcomeReason.timeout);
    });
  });

  group('Evrim ve Töz', () {
    final strike = TozDef(
      id: 'vurus',
      kutCost: 3,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: const [TozDamage(multiplier: 2)],
    );

    test(
      'evrim Kut harcar, can oranını korur, sahip olunan kademeyi aşmaz',
      () {
        final b = battle(aField: [unit(hero('x'), ownedTier: 2, hpRatio: 0.6)]);
        b.must(const Evolve(Side.a, unitId: 'a0'));
        final x = b.u('a0');
        expect(x.tier, 2);
        expect(x.maxHp, (1000 * Rules.tierStatFactor(2)).round());
        expect(x.hp, (x.maxHp * 0.6).round());
        expect(b.state.sideOf(Side.a).kut, Rules.startingKut + 1 - 3);
        expect(
          b.apply(const Evolve(Side.a, unitId: 'a0')).rejection?.code,
          RejectionCode.maxTier,
        );
      },
    );

    test(
      'sahip kademenin üstündeki yıldızlar yalnız sahip kademede sayılır',
      () {
        final b = battle(
          aField: [
            UnitSetup(def: hero('x'), ownedTier: 1, bonusStars: 3),
            UnitSetup(def: hero('y'), ownedTier: 2, bonusStars: 2),
          ],
        );
        expect(b.u('a0').maxHp, (1000 * 1.12).round());
        // 2. kademedeki kahraman 1. kademede yıldızsız, evrimle +%28.
        expect(b.u('a1').maxHp, 1000);
        b.must(const Evolve(Side.a, unitId: 'a1'));
        expect(b.u('a1').maxHp, (1000 * 1.28).round());
      },
    );

    test('tozBlocker: açılmamış, Kut yetmeyen ve bekleyen Töz pasif', () {
      final b = battle(
        aField: [
          unit(hero('x', team: Team.yeralti, toz1: strike), ownedTier: 1),
          unit(hero('w', team: Team.yeralti, toz1: strike), ownedTier: 2),
        ],
        bField: [unit(hero('y', hp: 5000)), unit(hero('z'))],
      );
      // Sahip olunan kademe 1: Töz 1 kapalı. Kademe 2: evrimsiz açık.
      expect(b.tozBlocker(b.u('a0'), 1)?.code, RejectionCode.tozNotUnlocked);
      expect(b.tozBlocker(b.u('a1'), 1), isNull);
      b.must(const Evolve(Side.a, unitId: 'a1'));
      expect(b.tozBlocker(b.u('a1'), 1), isNull);
      expect(b.tozCost(b.u('a0'), 1), strike.kutCost);
      b.state.sideOf(Side.a).kut = strike.kutCost - 1;
      expect(b.tozBlocker(b.u('a1'), 1)?.code, RejectionCode.notEnoughKut);
      b.state.sideOf(Side.a).kut = 15;
      b.must(const UseToz(Side.a, unitId: 'a1', index: 1, targetId: 'b0'));
      expect(b.tozBlocker(b.u('a1'), 1)?.code, RejectionCode.onCooldown);
    });

    test('Töz 1 sahip olunan 2. kademeyle evrimsiz açılır, bekleme işler', () {
      final b = battle(
        aField: [
          unit(hero('x', team: Team.yeralti, toz1: strike), ownedTier: 2),
        ],
        bField: [unit(hero('y', hp: 5000)), unit(hero('z'))],
      );
      expect(b.u('a0').tier, 1);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'));
      // Töz saldırı hakkını harcamaz: aynı sırada saldırabilir.
      b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      // Sıra kendiliğinden bitmez; oyuncu bitirir.
      expect(b.state.current, Side.a);
      b.must(const Pass(Side.a));
      expect(b.state.current, Side.b);
      b.must(const Pass(Side.b));
      for (var i = 0; i < 2; i++) {
        b.setKut(Side.a, 10);
        expect(
          b
              .apply(
                const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'),
              )
              .rejection
              ?.code,
          RejectionCode.onCooldown,
        );
        b.must(const Pass(Side.a));
        b.must(const Pass(Side.b));
      }
      b.setKut(Side.a, 10);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'));
    });

    test('Gök bilgelik: Töz 1 Kut ucuz', () {
      final b = battle(
        aField: [unit(hero('x', team: Team.gok, toz1: strike), ownedTier: 2)],
        bField: [unit(hero('y', hp: 5000)), unit(hero('z'))],
      );
      b.setKut(Side.a, 10);
      b.must(const Evolve(Side.a, unitId: 'a0'));
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'));
      expect(b.state.sideOf(Side.a).kut, 10 - 3 - 2);
    });
  });

  group('Belirlenimcilik', () {
    test('aynı tohum ve hamleler aynı hâli verir', () {
      List<BattleAction> moves() => const [
        Attack(Side.a, attackerId: 'a0', targetId: 'b0'),
        Attack(Side.a, attackerId: 'a1', targetId: 'b0'),
        Pass(Side.a),
        Attack(Side.b, attackerId: 'b1', targetId: 'a2'),
        Pass(Side.b),
      ];
      BattleSetup setup() => BattleSetup(
        mode: BattleMode.pvp,
        seed: 1234,
        firstSide: Side.a,
        a: SideSetup(field: [for (var i = 0; i < 3; i++) unit(hero('a$i'))]),
        b: SideSetup(field: [for (var i = 0; i < 3; i++) unit(hero('b$i'))]),
      );
      final x = Battle.replay(setup(), moves());
      final y = Battle.replay(setup(), moves());
      expect(x.state.hash, y.state.hash);
      expect(x.state.canonical(), y.state.canonical());
    });

    test('kopya aynı özeti verir', () {
      final b = battle();
      b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      expect(b.state.copy().hash, b.state.hash);
    });

    test('özet telefonda ve sunucuda (JS) aynı yazılır', () {
      // Telefon 1.0, JS 1 yazar: tam sayı değerli etki özeti ayırmamalı.
      Status st(double v, {double? low, double at = 0.5}) => Status(
        kind: StatusKind.attackBuff,
        value: v,
        ticksLeft: 2,
        tickOn: Side.a,
        source: 'x',
        sourceSide: Side.a,
        lowHpValue: low,
        lowHpThreshold: at,
      );
      expect(st(1, low: 2, at: 0).canonical(), isNot(contains('.0')));
      expect(st(0.25).canonical(), contains(':0.25:'));
    });

    test('rng bilinen diziyi üretir', () {
      final r1 = BattleRng(1);
      final r2 = BattleRng(1);
      final x = List.generate(50, (_) => r1.nextInt(1000));
      final y = List.generate(50, (_) => r2.nextInt(1000));
      expect(x, y);
      expect(x.toSet().length, greaterThan(30));
    });
  });

  group('Senaryo', () {
    test('dostun canı eşiğin altına düşünce kahraman iner', () {
      final b = battle(
        aField: [unit(hero('huma', hp: 2000), hpRatio: 0.35)],
        bField: [unit(hero('it', atk: 400))],
        first: Side.b,
        seed: 9,
        scenario: [
          ScenarioEvent(
            id: 'kurtYetisir',
            when: const UnitHpBelow('a0', 0.30),
            then: [
              SpawnUnit(
                Side.a,
                UnitSetup(def: Roster.bozkurt, id: 'borü'),
                slot: 1,
              ),
              const ShowDialogue('kokboru_geliyor'),
            ],
          ),
        ],
      );
      final r = b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a0'));
      expect(b.u('borü').onField, isTrue);
      expect(
        r.events.whereType<ScenarioFired>().single.dialogue,
        'kokboru_geliyor',
      );
    });

    test('senaryo savaşı bitirebilir (kazanılamaz savaş)', () {
      final b = battle(
        scenario: [
          const ScenarioEvent(
            id: 'kacis',
            when: RoundReached(3),
            then: [EndBattle(winner: Side.b)],
          ),
        ],
      );
      while (!b.state.isOver) {
        b.must(Pass(b.state.current));
      }
      expect(b.state.outcome!.reason, OutcomeReason.scenario);
      expect(b.state.round, 3);
    });
  });

  group('Şarj', () {
    test('Kargaşa 40 tur: kullanıldıktan 3 tur sonra biterse 37 kalır', () {
      final after = chargeAfterBattle(
        mode: BattleMode.story,
        before: const {MiracleId.akSu: 10},
        used: const {MiracleId.kargasa: 5},
        roundsPlayed: 8,
      );
      expect(after[MiracleId.kargasa], 37);
      expect(after[MiracleId.akSu], 2);
    });

    test('dostluk maçında şarj değişmez', () {
      final after = chargeAfterBattle(
        mode: BattleMode.friendly,
        before: const {MiracleId.akSu: 10},
        used: const {MiracleId.kargasa: 5},
        roundsPlayed: 8,
      );
      expect(after, {MiracleId.akSu: 10});
    });
  });

  group('Uyum', () {
    test('söz dinlemeyen kahramanın saldırı hakkı yanar, hasar olmaz', () {
      final b = battle(
        aField: [
          UnitSetup(def: hero('x'), disobeyChance: 1),
          unit(hero('w')),
        ],
      );
      final hp = b.u('b0').hp;
      final res = b.must(
        const Attack(Side.a, attackerId: 'a0', targetId: 'b0'),
      );
      expect(res.events.whereType<UnitDisobeyed>().single.unitId, 'a0');
      expect(b.u('b0').hp, hp);
      expect(b.u('a0').attackedThisSira, isTrue);
      // Uyumlu dost normal vurur.
      b.must(const Attack(Side.a, attackerId: 'a1', targetId: 'b0'));
      expect(b.u('b0').hp, lessThan(hp));
    });

    test('olasılık 0 iken hiç dinlememezlik olmaz', () {
      final b = battle();
      final res = b.must(
        const Attack(Side.a, attackerId: 'a0', targetId: 'b0'),
      );
      expect(res.events.whereType<UnitDisobeyed>(), isEmpty);
    });
  });

  group('Tepegöz', () {
    test('Peri Yüzüğü rakip sırasında ilk vuruşu azaltır, sonra işlemez', () {
      final b = battle(
        bField: [unit(Roster.tepegoz), unit(hero('x')), unit(hero('y'))],
      );
      final tepegoz = b.u('b0');
      expect(b.firstHitReductionOf(b.u('a0'), tepegoz), 0.40);
      expect(b.firstHitReductionOf(b.u('a0'), tepegoz, crit: true), 0);
      var seen = false;
      for (final id in ['a0', 'a1', 'a2']) {
        final r = b.must(Attack(Side.a, attackerId: id, targetId: 'b0'));
        final hit = r.events.whereType<DamageDealt>().first;
        if (!hit.miss) {
          seen = true;
          break;
        }
      }
      expect(seen, isTrue);
      expect(b.firstHitReductionOf(b.u('a0'), tepegoz), 0);
    });

    Battle tepegozAt(int tier) {
      final b = battle(
        aField: [
          unit(Roster.tepegoz, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: 5,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Haraç rakipten 2 Kut alır', () {
      final b = tepegozAt(2);
      b.setKut(Side.a, 5);
      b.setKut(Side.b, 4);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'));
      expect(b.state.sideOf(Side.b).kut, 2);
      expect(b.state.sideOf(Side.a).kut, 5 - 2 + 2);
    });

    test('Haraç: rakipte Kut yoksa vurur', () {
      final b = tepegozAt(2);
      b.setKut(Side.b, 0);
      final r = b.must(
        const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'),
      );
      final hit = r.events.whereType<DamageDealt>().single;
      expect(hit.targetId, 'b0');
      expect(hit.cause, 'harac');
    });

    test('Mağara Ağzı dostlara gelen hasarın yarısını üstlenir', () {
      final b = tepegozAt(3);
      final def = b.effectiveDefense(b.u('a0'), b.u('b0'));
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2));
      expect(
        b.effectiveDefense(b.u('a0'), b.u('b0')),
        closeTo(def * 1.5, 1e-9),
      );
      b.must(const Pass(Side.a));
      final r = b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a1'));
      final hits = r.events.whereType<DamageDealt>().toList();
      if (hits.first.miss) return;
      final onAlly = hits.firstWhere((h) => h.targetId == 'a1');
      final onTepe = hits.firstWhere((h) => h.targetId == 'a0');
      expect(onTepe.cause, 'magaraAgzi');
      final total = onAlly.amount + onTepe.amount;
      expect(onTepe.amount, (total * 0.5).floor());
      expect(b.u('a0').hp, b.u('a0').maxHp - onTepe.amount);
    });
  });

  group('Dağ Hanı', () {
    Battle withDagHani(int tier) {
      final b = battle(
        aField: [
          unit(Roster.dagHani, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: 7,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Yolcu Taşı dostların savunmasını artırır', () {
      final b = withDagHani(1);
      final ally = b.u('a1');
      expect(
        b.effectiveDefense(ally, b.u('b0')),
        closeTo(ally.stats.defense * 1.10, 1e-9),
      );
    });

    test('Çığ tüm düşmanlara vurur', () {
      final b = withDagHani(2);
      final r = b.must(const UseToz(Side.a, unitId: 'a0', index: 1));
      final hits = r.events.whereType<DamageDealt>().toList();
      expect(hits.map((h) => h.targetId).toSet(), {'b0', 'b1', 'b2'});
      expect(hits.every((h) => h.cause == 'cig'), isTrue);
    });

    test('Dağın Sığınağı dostlara hasar azaltma verir ve iyileştirir', () {
      final b = withDagHani(3);
      b.u('a0').hp = 500;
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2));
      for (final id in ['a0', 'a1', 'a2']) {
        expect(b.u(id).statusOf(StatusKind.damageReduction)?.value, 0.3);
      }
      expect(b.u('a0').hp, 500 + (b.u('a0').maxHp * 0.15).round());
    });
  });

  group('Şahmeran', () {
    Battle withSahmeran(int tier) {
      final b = battle(
        aField: [
          unit(Roster.sahmeran, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: 9,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Otların Dili sıra başında en yaralı dostu iyileştirir', () {
      final b = withSahmeran(1);
      b.u('a1').hp = 400;
      b.u('a2').hp = 900;
      b.must(const Pass(Side.a));
      b.must(const Pass(Side.b));
      expect(b.u('a1').hp, 400 + (b.u('a1').maxHp * 0.05).round());
      expect(b.u('a2').hp, 900);
    });

    test('İlk Su 3 sıra zehir hasarı verir', () {
      final b = withSahmeran(2);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'));
      final enemy = b.u('b0');
      final tick = (enemy.maxHp * 0.06).round();
      for (var i = 1; i <= 3; i++) {
        b.must(Pass(i == 1 ? Side.a : Side.a));
        expect(enemy.hp, enemy.maxHp - tick * i);
        b.must(const Pass(Side.b));
      }
      b.must(const Pass(Side.a));
      expect(enemy.hp, enemy.maxHp - tick * 3);
    });

    test('İkinci Su seçilen dostu iyileştirir ve korur', () {
      final b = withSahmeran(3);
      b.u('a1').hp = 200;
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2, targetId: 'a1'));
      expect(b.u('a1').hp, 200 + (b.u('a1').maxHp * 0.4).round());
      expect(b.u('a1').statusOf(StatusKind.damageReduction)?.value, 0.2);
    });
  });

  group('Arçura', () {
    setUp(() => statScale = 100);
    tearDown(() => statScale = 1);
    Battle withArcura(int tier) {
      final b = battle(
        aField: [
          unit(Roster.arcura, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: 11,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Ağaç Boyu: canı yüksekken saldırı artar, düşükken hasar azalır', () {
      final b = withArcura(1);
      final arcura = b.u('a0');
      expect(
        b.effectiveAttack(arcura),
        closeTo(arcura.stats.attack * 1.15, 1e-9),
      );
      final full = b.damageOf(b.u('b0'), arcura);
      arcura.hp = (arcura.maxHp * 0.4).round();
      expect(
        b.effectiveAttack(arcura),
        closeTo(arcura.stats.attack * 1.0, 1e-9),
      );
      expect(b.damageOf(b.u('b0'), arcura), lessThan(full));
    });

    test('Yol Şaşırtma: düşmanın ilk saldırısı kendi dostuna gider', () {
      final b = withArcura(2);
      final r = b.must(
        const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'),
      );
      expect(r.events.whereType<DamageDealt>(), isEmpty);
      b.must(const Pass(Side.a));
      final first = b.must(
        const Attack(Side.b, attackerId: 'b0', targetId: 'a1'),
      );
      final hit = first.events.whereType<DamageDealt>().first;
      expect(hit.redirected, isTrue);
      expect(['b1', 'b2'], contains(hit.targetId));
      expect(b.u('b0').statusOf(StatusKind.confused), isNull);
      final second = b.must(
        const Attack(Side.b, attackerId: 'b1', targetId: 'a1'),
      );
      expect(second.events.whereType<DamageDealt>().first.targetId, 'a1');
    });

    test('Gıdıklama art arda 3 kez vurur', () {
      final b = withArcura(3);
      final r = b.must(
        const UseToz(Side.a, unitId: 'a0', index: 2, targetId: 'b0'),
      );
      final hits = r.events
          .whereType<DamageDealt>()
          .where((h) => h.cause == 'gidiklama')
          .toList();
      expect(hits, hasLength(3));
    });
  });

  group('Bayanay', () {
    Battle withBayanay(int tier) {
      final b = battle(
        aField: [
          unit(Roster.bayanay, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: 13,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Avın Payı öldürmede ek Kut ve şifa verir', () {
      final b = withBayanay(2);
      b.setKut(Side.a, 0);
      b.u('a0').hp = 300;
      b.u('b0').hp = 1;
      final r = b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      if (r.events.whereType<DamageDealt>().first.miss) return;
      expect(b.state.sideOf(Side.a).kut, Rules.kutPerKill + 1);
      expect(b.u('a0').hp, 300 + (b.u('a0').maxHp * 0.10).round());
    });

    test('Av İzi dostların o düşmana hasarını artırır', () {
      final b = withBayanay(2);
      final before = b.damageOf(b.u('a1'), b.u('b0'));
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'));
      final after = b.damageOf(b.u('a1'), b.u('b0'));
      expect(after, (before * 1.25).floor());
      expect(b.damageOf(b.u('b1'), b.u('b0')), isNot(after));
    });

    test('Son Ok canı düşük hedefe ×3 vurur', () {
      final b = withBayanay(3);
      final full = b.damageOf(b.u('a0'), b.u('b0'), multiplier: 2);
      b.u('b0').hp = (b.u('b0').maxHp * 0.2).round();
      final r = b.must(
        const UseToz(Side.a, unitId: 'a0', index: 2, targetId: 'b0'),
      );
      final hit = r.events.whereType<DamageDealt>().first;
      if (hit.miss || hit.crit) return;
      expect(hit.amount, greaterThan(full));
    });
  });

  group('Merküt', () {
    Battle withMerkut(int tier) {
      final b = battle(
        aField: [
          unit(Roster.merkut, ownedTier: tier),
          unit(Roster.bozkurt, ownedTier: 2),
          unit(hero('y')),
        ],
        seed: 17,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Göğün Habercisi dostların saldırısını artırır', () {
      final b = withMerkut(1);
      final ally = b.u('a2');
      expect(b.effectiveAttack(ally), closeTo(ally.stats.attack * 1.10, 1e-9));
    });

    test('Kut Taşıyan dostun Töz beklemesini sıfırlar, kendini seçemez', () {
      final b = withMerkut(2);
      b.must(const Evolve(Side.a, unitId: 'a1'));
      b.must(const UseToz(Side.a, unitId: 'a1', index: 1));
      expect(b.u('a1').tozCooldowns[0], greaterThan(0));
      expect(
        b
            .apply(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'a0'))
            .rejection
            ?.code,
        RejectionCode.invalidTarget,
      );
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'a1'));
      expect(b.u('a1').tozCooldowns, [0, 0, 0]);
    });
  });

  group('Tulpar', () {
    Battle withTulpar(int tier, {int seed = 19}) {
      final b = battle(
        aField: [
          unit(Roster.tulpar, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: seed,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Görünmez Kanat bazı vuruşları savuşturur', () {
      var misses = 0;
      for (var seed = 0; seed < 200; seed++) {
        final b = withTulpar(1, seed: seed);
        b.must(const Pass(Side.a));
        final r = b.must(
          const Attack(Side.b, attackerId: 'b0', targetId: 'a0'),
        );
        if (r.events.whereType<DamageDealt>().first.miss) misses++;
      }
      expect(misses, inInclusiveRange(20, 60));
    });

    test('Karanlıkta Kanat: hedef alınamaz, inişte ilk saldırı güçlü', () {
      final b = withTulpar(2);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1));
      b.must(const Pass(Side.a));
      expect(
        b
            .apply(const Attack(Side.b, attackerId: 'b0', targetId: 'a0'))
            .rejection
            ?.code,
        RejectionCode.invalidTarget,
      );
      b.must(const Pass(Side.b));
      expect(b.u('a0').statusOf(StatusKind.untargetable), isNull);
      final plain = b.damageOf(b.u('a0'), b.u('b0'));
      final r = b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      final hit = r.events.whereType<DamageDealt>().first;
      if (!hit.miss && !hit.crit) {
        expect(hit.amount, greaterThan(plain));
      }
      expect(b.u('a0').statusOf(StatusKind.empowered), isNull);
    });

    test('Binicisini Kurtarır ölümcül vuruşu 1 canla atlatır', () {
      final b = withTulpar(3);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2, targetId: 'a1'));
      b.must(const Pass(Side.a));
      b.u('a1').hp = 1;
      final r = b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a1'));
      if (r.events.whereType<DamageDealt>().first.miss) return;
      expect(b.u('a1').isAlive, isTrue);
      expect(b.u('a1').hp, 1);
      expect(b.u('a1').statusOf(StatusKind.deathWard), isNull);
    });
  });

  group('Hüma', () {
    Battle withHuma(int tier, {int seed = 23}) {
      final b = battle(
        aField: [
          unit(Roster.huma, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: seed,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Devlet Gölgesi sıra başında en güçlü dosta kritik şansı verir', () {
      final b = withHuma(1);
      b.must(const Pass(Side.a));
      b.must(const Pass(Side.b));
      final shadowed = [
        for (final id in ['a0', 'a1', 'a2'])
          if (b.u(id).statusOf(StatusKind.shadowed) != null) id,
      ];
      expect(shadowed, hasLength(1));
      expect(shadowed.single, isNot('a0'));
      expect(b.u(shadowed.single).statusOf(StatusKind.shadowed)!.value, 0.10);
      b.must(const Pass(Side.a));
      expect(b.u(shadowed.single).statusOf(StatusKind.shadowed), isNull);
    });

    test('Kırk Gün: Hüma\'yı vuran düşmanın saldırısı düşer', () {
      final b = withHuma(2);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1));
      b.must(const Pass(Side.a));
      final before = b.effectiveAttack(b.u('b0'));
      final r = b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a0'));
      if (r.events.whereType<DamageDealt>().first.miss) return;
      final curse = b.u('b0').statusOf(StatusKind.cursed)!;
      expect(curse.value, 0.25);
      expect(curse.ticksLeft, 3);
      expect(b.effectiveAttack(b.u('b0')), lessThan(before));
    });

    test('Başa Konan Gölge iki isabetli vuruşu kritik yapar', () {
      final b = withHuma(3);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2, targetId: 'a1'));
      var crits = 0;
      for (var i = 0; i < 4 && crits < 2; i++) {
        final r = b.must(
          const Attack(Side.a, attackerId: 'a1', targetId: 'b0'),
        );
        final hit = r.events.whereType<DamageDealt>().first;
        if (!hit.miss) {
          expect(hit.crit, isTrue);
          crits++;
        }
        if (crits < 2) {
          b.must(const Pass(Side.a));
          b.must(const Pass(Side.b));
          b.u('b0').hp = b.u('b0').maxHp;
        }
      }
      expect(crits, 2);
      expect(b.u('a1').statusOf(StatusKind.sureCrit), isNull);
    });
  });

  group('Abra', () {
    Battle withAbra(int tier, {List<UnitSetup> bBench = const []}) {
      final b = battle(
        aField: [
          unit(Roster.abra, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        bBench: bBench,
        seed: 29,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test(
      'Derin Su rakip sırasında kaybedilen canın bir kısmını geri verir',
      () {
        final b = withAbra(1);
        b.must(const Pass(Side.a));
        final r = b.must(
          const Attack(Side.b, attackerId: 'b0', targetId: 'a0'),
        );
        if (r.events.whereType<DamageDealt>().first.miss) return;
        final hp = b.u('a0').hp;
        final lost = b.u('a0').maxHp - hp;
        b.must(const Pass(Side.b));
        expect(b.u('a0').hp, hp + (lost * 0.10).round());
      },
    );

    test('Girdap: düşman bir sıra saldıramaz ve çekilemez', () {
      final b = withAbra(2);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'));
      b.must(const Pass(Side.a));
      expect(
        b
            .apply(const Attack(Side.b, attackerId: 'b0', targetId: 'a1'))
            .rejection
            ?.code,
        RejectionCode.locked,
      );
      expect(
        b.apply(const Withdraw(Side.b, unitId: 'b0')).rejection?.code,
        RejectionCode.locked,
      );
      b.must(const Pass(Side.b));
      expect(b.u('b0').statusOf(StatusKind.rooted), isNull);
    });

    test('Dip Akıntısı dinlenen düşmanı boş yere geri çeker', () {
      final b = withAbra(3);
      b.must(const Pass(Side.a));
      b.must(const Withdraw(Side.b, unitId: 'b1'));
      b.must(const Pass(Side.b));
      expect(b.u('b1').location, UnitLocation.withdrawn);
      expect(
        b
            .apply(const UseToz(Side.a, unitId: 'a0', index: 2, targetId: 'b0'))
            .rejection
            ?.code,
        RejectionCode.invalidTarget,
      );
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2, targetId: 'b1'));
      expect(b.u('b1').onField, isTrue);
      expect(b.u('b1').restedSira, 0);
    });

    test('Dip Akıntısı: saha doluysa en son sürülen yedeğe döner', () {
      final b = withAbra(3, bBench: [unit(hero('bb'))]);
      b.must(const Pass(Side.a));
      b.must(const Swap(Side.b, fieldUnitId: 'b1', benchUnitId: 'b3'));
      b.must(const Pass(Side.b));
      final slot = b.u('b3').slot;
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2, targetId: 'b1'));
      expect(b.u('b1').onField, isTrue);
      expect(b.u('b1').slot, slot);
      expect(b.u('b3').location, UnitLocation.bench);
      expect(b.u('b3').deployable, isTrue);
    });
  });

  group('Talay Han', () {
    setUp(() => statScale = 100);
    tearDown(() => statScale = 1);
    Battle withTalay(int tier) {
      final b = battle(
        aField: [
          unit(Roster.talayHan, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: 31,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Dalga Yatıştıran dostlara gelen kritiği yumuşatır', () {
      final b = withTalay(1);
      final normal = b.damageOf(b.u('b0'), b.u('a1'));
      final crit = b.damageOf(b.u('b0'), b.u('a1'), crit: true);
      final full = normal * Rules.critMultiplier;
      expect(crit, lessThan(full.round()));
      expect(crit, greaterThan(normal));
    });

    test('3. kademede kritik dostlara hiç işlemez', () {
      final b = withTalay(3);
      expect(
        b.damageOf(b.u('b0'), b.u('a1'), crit: true),
        b.damageOf(b.u('b0'), b.u('a1')),
      );
    });

    test('Gelgit: verdiği canın 1,5 katı dosta gider', () {
      final b = withTalay(2);
      b.u('a1').hp = 100;
      final before = b.u('a0').hp;
      final give = (b.u('a0').maxHp * 0.15).round();
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'a1'));
      expect(b.u('a0').hp, before - give);
      expect(b.u('a1').hp, 100 + (give * 1.5).round());
      expect(
        b
            .apply(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'a0'))
            .rejection
            ?.code,
        isNotNull,
      );
    });

    test('Gelgit canı %30 altındayken kullanılamaz', () {
      final b = withTalay(2);
      b.u('a0').hp = (b.u('a0').maxHp * 0.2).round();
      expect(
        b
            .apply(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'a1'))
            .rejection
            ?.code,
        RejectionCode.hpTooLow,
      );
    });

    test('Kabaran Deniz vuruşun %20si vurana döner', () {
      final b = withTalay(3);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2));
      b.must(const Pass(Side.a));
      final hp = b.u('b0').hp;
      final r = b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a2'));
      final hit = r.events.whereType<DamageDealt>().first;
      if (hit.miss) return;
      expect(hp - b.u('b0').hp, (hit.amount * 0.2).floor().clamp(1, 1 << 30));
    });
  });

  group('Yutpa', () {
    setUp(() => statScale = 100);
    tearDown(() => statScale = 1);
    Battle withYutpa(int tier) {
      final b = battle(
        aField: [
          unit(Roster.yutpa, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: 37,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Doymayan Ağız öldürmede saldırıyı artırır, 5 kez birikir', () {
      final b = withYutpa(1);
      final base = b.effectiveAttack(b.u('a0'));
      b.u('b0').hp = 1;
      final r = b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
      if (r.events.whereType<DamageDealt>().first.miss) return;
      expect(b.u('a0').killStacks, 1);
      expect(
        b.effectiveAttack(b.u('a0')),
        closeTo(base + b.u('a0').stats.attack * 0.05, 0.01),
      );
      b.u('a0').killStacks = 5;
      b.u('b1').hp = 1;
      b.must(const Pass(Side.a));
      b.must(const Pass(Side.b));
      final r2 = b.must(const Attack(Side.a, attackerId: 'a0', targetId: 'b1'));
      if (r2.events.whereType<DamageDealt>().first.miss) return;
      expect(b.u('a0').killStacks, 5);
    });

    test('Bir Lokma olumlu etkileri yutar', () {
      final b = withYutpa(2);
      b
          .u('b0')
          .statuses
          .add(
            Status(
              kind: StatusKind.reflect,
              value: 0.5,
              ticksLeft: 2,
              tickOn: Side.a,
              source: 'test',
              sourceSide: Side.b,
            ),
          );
      final hp = b.u('a0').hp;
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'));
      expect(b.u('b0').statusOf(StatusKind.reflect), isNull);
      expect(b.u('a0').hp, hp);
    });

    test('Gün Tutulması düşman saldırılarını sık ıskalatır', () {
      var misses = 0;
      for (var seed = 0; seed < 200; seed++) {
        final b = battle(
          aField: [
            unit(Roster.yutpa, ownedTier: 3),
            unit(hero('x')),
            unit(hero('y')),
          ],
          seed: seed,
        );
        b.setKut(Side.a, 15);
        b.must(const Evolve(Side.a, unitId: 'a0'));
        b.must(const Evolve(Side.a, unitId: 'a0'));
        b.must(const UseToz(Side.a, unitId: 'a0', index: 2));
        b.must(const Pass(Side.a));
        final r = b.must(
          const Attack(Side.b, attackerId: 'b0', targetId: 'a1'),
        );
        if (r.events.whereType<DamageDealt>().first.miss) misses++;
        b.must(const Pass(Side.b));
        expect(b.u('b0').statusOf(StatusKind.blinded), isNull);
      }
      expect(misses, inInclusiveRange(50, 100));
    });
  });

  group('Yelbegen', () {
    setUp(() => statScale = 100);
    tearDown(() => statScale = 1);
    Battle withYelbegen(int tier) {
      final b = battle(
        aField: [
          unit(Roster.yelbegen, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: 41,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    double rage(Battle b, String id) => b
        .u(id)
        .statuses
        .where((s) => s.source == 'kesilenBas')
        .fold(0.0, (v, s) => v + s.value);

    test('Kesilen Baş her eşikte bir kez dostlara öfke verir', () {
      final b = withYelbegen(1);
      b.must(const Pass(Side.a));
      b.u('a0').hp = (b.u('a0').maxHp * 0.6).round();
      b.must(const Pass(Side.b));
      expect(b.u('a0').headsLost, 1);
      expect(rage(b, 'a1'), closeTo(0.05, 1e-9));
      expect(rage(b, 'a0'), 0);
      b.u('a0').hp = (b.u('a0').maxHp * 0.2).round();
      b.must(const Pass(Side.a));
      expect(b.u('a0').headsLost, 3);
      expect(rage(b, 'a2'), closeTo(0.15, 1e-9));
      b.u('a0').hp = b.u('a0').maxHp;
      b.must(const Pass(Side.b));
      b.u('a0').hp = (b.u('a0').maxHp * 0.6).round();
      b.must(const Pass(Side.a));
      expect(rage(b, 'a1'), closeTo(0.15, 1e-9));
    });

    test('Yedi Ağız dostu vurana karşılık verir', () {
      final b = withYelbegen(2);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1));
      b.must(const Pass(Side.a));
      final hp = b.u('b0').hp;
      final r = b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a1'));
      if (r.events.whereType<DamageDealt>().first.miss) return;
      expect(
        hp - b.u('b0').hp,
        b.damageOf(b.u('a0'), b.u('b0'), multiplier: 0.4),
      );
      b.must(const Pass(Side.b));
      expect(b.u('a0').statusOf(StatusKind.counter), isNull);
    });

    test('Yeniden Biten Baş iyileştirir ve dostları güçlendirir', () {
      final b = withYelbegen(3);
      b.u('a0').hp = 100;
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2));
      expect(b.u('a0').hp, 100 + (b.u('a0').maxHp * 0.3).round());
      expect(b.u('a1').statusOf(StatusKind.attackBuff), isNotNull);
    });
  });

  group('Semruk', () {
    setUp(() => statScale = 100);
    tearDown(() => statScale = 1);
    Battle withSemruk(int tier) {
      final b = battle(
        aField: [
          unit(Roster.semruk, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: 43,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Küllerinden Doğuş: bir kez yeniden doğar', () {
      final b = withSemruk(1);
      b.must(const Pass(Side.a));
      b.u('a0').hp = 1;
      var r = b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a0'));
      if (r.events.whereType<DamageDealt>().first.miss) return;
      expect(b.u('a0').isAlive, isFalse);
      b.must(const Pass(Side.b));
      expect(b.u('a0').onField, isTrue);
      expect(b.u('a0').hp, (b.u('a0').maxHp * 0.2).round());
      b.must(const Pass(Side.a));
      b.u('a0').hp = 1;
      r = b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a0'));
      if (r.events.whereType<DamageDealt>().first.miss) return;
      b.must(const Pass(Side.b));
      expect(b.u('a0').isAlive, isFalse);
    });

    test('Alev Kanat vurur ve yakar', () {
      final b = withSemruk(2);
      final r = b.must(
        const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'),
      );
      expect(r.events.whereType<DamageDealt>(), isNotEmpty);
      expect(b.u('b0').statusOf(StatusKind.poison), isNotNull);
    });

    test('Yeraltından Taşıma arındırır, iyileştirir, gizler', () {
      final b = withSemruk(3);
      b.u('a1').hp = 100;
      b
          .u('a1')
          .statuses
          .add(
            Status(
              kind: StatusKind.poison,
              value: 0.05,
              ticksLeft: 2,
              tickOn: Side.a,
              source: 'test',
              sourceSide: Side.b,
            ),
          );
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2, targetId: 'a1'));
      expect(b.u('a1').statusOf(StatusKind.poison), isNull);
      expect(b.u('a1').hp, 100 + (b.u('a1').maxHp * 0.25).round());
      b.must(const Pass(Side.a));
      expect(
        b
            .apply(const Attack(Side.b, attackerId: 'b0', targetId: 'a1'))
            .rejection
            ?.code,
        RejectionCode.invalidTarget,
      );
    });
  });

  group('Yalçuk ve dolunay', () {
    setUp(() => statScale = 100);
    tearDown(() => statScale = 1);
    Battle withYalcuk(int tier, {List<UnitSetup>? bField}) {
      final b = battle(
        aField: [
          unit(Roster.yalcuk, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        bField: bField,
        seed: 47,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    void toRound(Battle b, int round) {
      while (b.state.round < round) {
        b.must(Pass(b.state.current));
      }
    }

    test('Dolunay turunda Yalçuk takımı daha az hasar alır', () {
      final b = withYalcuk(1);
      final normal = b.damageOf(b.u('b0'), b.u('a1'));
      toRound(b, 4);
      expect(b.isFullMoon, isTrue);
      expect(b.damageOf(b.u('b0'), b.u('a1')), lessThan(normal));
      toRound(b, 5);
      expect(b.damageOf(b.u('b0'), b.u('a1')), normal);
    });

    test('Hilal Boynuz savunmayı düşürür', () {
      final b = withYalcuk(2);
      final def = b.effectiveDefense(b.u('b0'), b.u('a0'));
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'));
      expect(
        b.effectiveDefense(b.u('b0'), b.u('a0')),
        closeTo(def * 0.7, 0.01),
      );
    });

    test('Ay Işığı üç sıra iyileştirir', () {
      final b = withYalcuk(3);
      b.u('a1').hp = 100;
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2));
      final heal = (b.u('a1').maxHp * 0.08).round();
      for (var i = 1; i <= 3; i++) {
        b.must(const Pass(Side.a));
        b.must(const Pass(Side.b));
        expect(b.u('a1').hp, 100 + heal * i);
      }
      b.must(const Pass(Side.a));
      b.must(const Pass(Side.b));
      expect(b.u('a1').hp, 100 + heal * 3);
    });
  });

  group('Al Karısı', () {
    setUp(() => statScale = 100);
    tearDown(() => statScale = 1);
    Battle withAl(int tier, {List<UnitSetup>? bField}) {
      final b = battle(
        aField: [
          unit(Roster.alKarisi, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        bField: bField,
        seed: 53,
      );
      b.setKut(Side.a, 15);
      b.setKut(Side.b, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Al Basması düşman şifasını azaltır', () {
      final b = withAl(
        1,
        bField: [
          unit(Roster.talayHan, ownedTier: 2),
          unit(hero('p')),
          unit(hero('q')),
        ],
      );
      b.must(const Pass(Side.a));
      b.must(const Evolve(Side.b, unitId: 'b0'));
      b.u('b1').hp = 100;
      final give = (b.u('b0').maxHp * 0.15).round();
      b.must(const UseToz(Side.b, unitId: 'b0', index: 1, targetId: 'b1'));
      expect(b.u('b1').hp, 100 + ((give * 1.5).round() * 0.8).round());
    });

    test('Ciğer Çalma can söker, en zayıf dosta verir', () {
      final b = withAl(2);
      b.u('a1').hp = 50;
      final hp = b.u('b0').hp;
      final amount = (b.u('b0').maxHp * 0.10).round();
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'));
      expect(b.u('b0').hp, hp - amount);
      expect(b.u('a1').hp, 50 + amount);
    });

    test('Gece Binişi beklemeleri uzatır, saldırıyı düşürür', () {
      final b = withAl(3);
      final atk = b.effectiveAttack(b.u('b0'));
      b.must(const UseToz(Side.a, unitId: 'a0', index: 2, targetId: 'b0'));
      expect(b.u('b0').tozCooldowns, [2, 2, 2]);
      expect(b.effectiveAttack(b.u('b0')), lessThan(atk));
    });
  });

  group('Itbarak', () {
    setUp(() => statScale = 100);
    tearDown(() => statScale = 1);
    Battle withIt(int tier) {
      final b = battle(
        aField: [
          unit(Roster.itbarak, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        bBench: [unit(hero('bb'))],
        seed: 59,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Sürü: dostun vurduğu düşmana fazla vurur', () {
      final b = withIt(1);
      final plain = b.damageOf(b.u('a0'), b.u('b0'));
      final r = b.must(const Attack(Side.a, attackerId: 'a1', targetId: 'b0'));
      if (r.events.whereType<DamageDealt>().first.miss) return;
      expect(b.damageOf(b.u('a0'), b.u('b0')), greaterThan(plain));
    });

    test('Diş Geçirme: hedef çekilemez, takas edilemez', () {
      final b = withIt(2);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'));
      b.must(const Pass(Side.a));
      expect(
        b.apply(const Withdraw(Side.b, unitId: 'b0')).rejection?.code,
        RejectionCode.locked,
      );
      expect(
        b
            .apply(const Swap(Side.b, fieldUnitId: 'b0', benchUnitId: 'b3'))
            .rejection
            ?.code,
        RejectionCode.locked,
      );
      expect(
        b
            .apply(const Attack(Side.b, attackerId: 'b0', targetId: 'a1'))
            .accepted,
        isTrue,
      );
    });

    test('Sürü Saldırısı: tüm dostlar vurur, saldırı hakkı kalır', () {
      final b = withIt(3);
      final r = b.must(
        const UseToz(Side.a, unitId: 'a0', index: 2, targetId: 'b0'),
      );
      final hits = r.events
          .whereType<DamageDealt>()
          .where((e) => e.targetId == 'b0')
          .map((e) => e.sourceId)
          .toSet();
      expect(hits, {'a0', 'a1', 'a2'});
      expect(b.canAttackVisible('a1'), isTrue);
    });
  });

  group('Kambar', () {
    setUp(() => statScale = 100);
    tearDown(() => statScale = 1);
    Battle withKambar(int tier) {
      final b = battle(
        aField: [
          unit(Roster.kambar, ownedTier: tier),
          unit(hero('x')),
          unit(hero('y')),
        ],
        seed: 61,
      );
      b.setKut(Side.a, 15);
      for (var t = 1; t < tier; t++) {
        b.must(const Evolve(Side.a, unitId: 'a0'));
      }
      return b;
    }

    test('Yılkı Piri en zayıf dostu korur', () {
      final b = withKambar(1);
      b.u('a2').hp = 100;
      b.must(const Pass(Side.a));
      b.must(const Pass(Side.b));
      final st = b.u('a2').statusOf(StatusKind.damageReduction);
      expect(st?.value, 0.15);
      expect(b.u('a1').statusOf(StatusKind.damageReduction), isNull);
      b.must(const Pass(Side.a));
      b.must(const Pass(Side.b));
      expect(b.u('a2').statusOf(StatusKind.damageReduction)?.value, 0.15);
    });

    test('Kuruk: düşman yalnız Kambar\'ı hedefleyebilir', () {
      final b = withKambar(2);
      b.must(const UseToz(Side.a, unitId: 'a0', index: 1, targetId: 'b0'));
      b.must(const Pass(Side.a));
      expect(
        b
            .apply(const Attack(Side.b, attackerId: 'b0', targetId: 'a1'))
            .rejection
            ?.code,
        RejectionCode.mustTargetTaunt,
      );
      expect(
        b
            .apply(const Attack(Side.b, attackerId: 'b1', targetId: 'a1'))
            .accepted,
        isTrue,
      );
      expect(
        b
            .apply(const Attack(Side.b, attackerId: 'b0', targetId: 'a0'))
            .accepted,
        isTrue,
      );
    });

    test('Yılkı Akını tüm düşmanlara vurur, saldırılarını düşürür', () {
      final b = withKambar(3);
      final atk = b.effectiveAttack(b.u('b2'));
      final r = b.must(const UseToz(Side.a, unitId: 'a0', index: 2));
      final hit = r.events
          .whereType<DamageDealt>()
          .map((e) => e.targetId)
          .toSet();
      expect(hit.containsAll(['b0', 'b1', 'b2']), isTrue);
      expect(b.effectiveAttack(b.u('b2')), lessThan(atk));
    });
  });

  group('Takılı Töz (Murat 19 Ara)', () {
    const arrow = TozDef(
      id: 'gear_gok_oku',
      kutCost: 3,
      cooldown: 99,
      target: TozTarget.enemy,
      effects: [TozDamage(multiplier: 1.3)],
    );

    test('Töz 3 kademe şartsız kullanılır, savaşta bir kez', () {
      final b = battle(
        aField: [
          const UnitSetup(
            def: HeroDef(
              id: 'g',
              team: Team.gok,
              element: HeroElement.yel,
              role: Role.vurucu,
              baseStats: Stats(hp: 1000, attack: 100, defense: 30),
            ),
            gear: TozGear(manual: arrow),
          ),
          unit(hero('ha1')),
          unit(hero('ha2')),
        ],
      );
      final hp = b.u('b0').hp;
      b.must(const UseToz(Side.a, unitId: 'a0', index: 3, targetId: 'b0'));
      expect(b.u('b0').hp, lessThan(hp));
      expect(b.u('a0').tozCooldowns[2], 99);
      final again = b.apply(
        const UseToz(Side.a, unitId: 'a0', index: 3, targetId: 'b0'),
      );
      expect(again.accepted, isFalse);
      // Takılı Töz yoksa 3 reddedilir.
      expect(
        b
            .apply(const UseToz(Side.a, unitId: 'a1', index: 3, targetId: 'b0'))
            .accepted,
        isFalse,
      );
    });

    test('hasar azaltma, sıra başı iyileşme', () {
      UnitSetup tank(TozGear g) => UnitSetup(def: hero('t'), gear: g);
      final plain = battle(
        bField: [tank(TozGear.none), unit(hero('hb1')), unit(hero('hb2'))],
      );
      final geared = battle(
        bField: [
          tank(const TozGear(damageTaken: 0.5)),
          unit(hero('hb1')),
          unit(hero('hb2')),
        ],
      );
      final d1 = plain.damageOf(plain.u('a0'), plain.u('b0'));
      final d2 = geared.damageOf(geared.u('a0'), geared.u('b0'));
      expect(d2, closeTo(d1 / 2, 1));

      final h = battle(
        aField: [
          UnitSetup(
            def: hero('p'),
            hpRatio: 0.5,
            gear: const TozGear(siraHeal: 0.1),
          ),
          unit(hero('ha1')),
          unit(hero('ha2')),
        ],
        first: Side.b,
      );
      final before = h.u('a0').hp;
      h.must(const Pass(Side.b));
      expect(h.u('a0').hp, before + 100);
    });
  });
}
