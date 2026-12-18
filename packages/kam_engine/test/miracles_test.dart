import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  Battle withMiracle(
    MiracleId id, {
    List<UnitSetup>? aField,
    List<UnitSetup>? bField,
    Set<MiracleId> bMiracles = const {},
    int seed = 21,
  }) {
    final b = battle(
      aField: aField,
      bField: bField,
      aMiracles: {id},
      bMiracles: bMiracles,
      seed: seed,
    );
    b.setKut(Side.a, 15);
    return b;
  }

  test('mucize Kut ister ve savaşta bir kez kullanılır', () {
    final b = battle(aMiracles: {MiracleId.akSu});
    expect(
      b
          .apply(const CastMiracle(Side.a, miracle: MiracleId.akSu))
          .rejection
          ?.code,
      RejectionCode.notEnoughKut,
    );
    b.setKut(Side.a, 15);
    b.must(const CastMiracle(Side.a, miracle: MiracleId.akSu));
    expect(b.state.sideOf(Side.a).kut, 5);
    expect(
      b
          .apply(const CastMiracle(Side.a, miracle: MiracleId.akSu))
          .rejection
          ?.code,
      RejectionCode.miracleAlreadyUsed,
    );
  });

  test('açılmamış mucize kullanılamaz', () {
    final b = battle();
    b.setKut(Side.a, 15);
    expect(
      b
          .apply(const CastMiracle(Side.a, miracle: MiracleId.kargasa))
          .rejection
          ?.code,
      RejectionCode.miracleUnavailable,
    );
  });

  group('Erlik', () {
    test('Kargaşa: rakipler biri kalana dek birbirine vurur, Kut vermez, '
        'bedel: buff silinir ve pasifler söner', () {
      final b = withMiracle(
        MiracleId.kargasa,
        aField: [unit(Roster.bozkurt), unit(hero('x'))],
      );
      b
          .u('a1')
          .statuses
          .add(
            Status(
              kind: StatusKind.attackBuff,
              value: 0.2,
              ticksLeft: 2,
              tickOn: Side.a,
              source: 'deneme',
              sourceSide: Side.a,
            ),
          );
      final kutBefore = b.state.sideOf(Side.a).kut;
      b.must(const CastMiracle(Side.a, miracle: MiracleId.kargasa));
      expect(b.state.sideOf(Side.b).field.length, 1);
      expect(b.state.sideOf(Side.a).kut, kutBefore - 12);
      expect(b.u('a1').statuses, isEmpty);
      expect(b.state.sideOf(Side.a).passivesSuppressed, isTrue);
      // Önder aurası artık işlemez.
      expect(b.effectiveAttack(b.u('a1')), 100);
    });

    test('Kargaşa: rakip sahasında tek kahraman varsa kullanılamaz', () {
      final b = withMiracle(MiracleId.kargasa, bField: [unit(hero('y'))]);
      expect(
        b
            .apply(const CastMiracle(Side.a, miracle: MiracleId.kargasa))
            .rejection
            ?.code,
        RejectionCode.needsTwoEnemies,
      );
      expect(b.state.sideOf(Side.a).kut, 15);
    });

    test('Ölüm Çağrısı: canı %25 altındakiler ölür, her ölüm için takım '
        '%10 öder, Kut kazandırır', () {
      final b = withMiracle(
        MiracleId.olumCagrisi,
        bField: [
          unit(hero('y0'), hpRatio: 0.2),
          unit(hero('y1'), hpRatio: 0.1),
          unit(hero('y2'), hpRatio: 0.9),
        ],
      );
      b.must(const CastMiracle(Side.a, miracle: MiracleId.olumCagrisi));
      expect(b.u('b0').isAlive, isFalse);
      expect(b.u('b1').isAlive, isFalse);
      expect(b.u('b2').isAlive, isTrue);
      expect(b.u('a0').hp, 800);
      expect(b.state.sideOf(Side.a).kut, 15 - 11 + 4);
    });

    test('Ölüm Çağrısı bedeli kimseyi öldürmez', () {
      final b = withMiracle(
        MiracleId.olumCagrisi,
        aField: [unit(hero('x'), hpRatio: 0.05), unit(hero('w'))],
        bField: [
          unit(hero('y0'), hpRatio: 0.2),
          unit(hero('y1'), hpRatio: 0.2),
          unit(hero('y2')),
        ],
      );
      b.must(const CastMiracle(Side.a, miracle: MiracleId.olumCagrisi));
      expect(b.u('a0').hp, 1);
    });

    test('Kan Bedeli: kurban ölür, dostlar canını ve saldırı payını '
        'alır, kurban 1 canla çıkar', () {
      final b = withMiracle(
        MiracleId.kanBedeli,
        aField: [
          unit(hero('x'), hpRatio: 0.8),
          unit(hero('w'), hpRatio: 0.5),
          unit(hero('v'), hpRatio: 0.5),
        ],
      );
      b.must(
        const CastMiracle(Side.a, miracle: MiracleId.kanBedeli, targetId: 'a0'),
      );
      expect(b.u('a0').isAlive, isFalse);
      expect(b.u('a1').hp, 900);
      expect(
        b.u('a1').flatAttackBonus,
        (100 * MiracleRules.kanBedeliAttackShare).round(),
      );
      // Rakibe Kut gitmez (ikinci başlayan başlangıç + 1).
      expect(b.state.sideOf(Side.b).kut, Rules.startingKut + 1);
      b.state.outcome = const BattleOutcome(
        winner: Side.a,
        reason: OutcomeReason.scenario,
      );
      final report = BattleReport.from(b.state);
      final exit = report.exits[Side.a]!.firstWhere((e) => e.unitId == 'a0');
      expect(exit.hpRatio, closeTo(1 / 1000, 1e-9));
    });
  });

  group('Ülgen', () {
    test('Ak Su: iyileştirir, olumsuz etkiler silinir', () {
      final b = withMiracle(
        MiracleId.akSu,
        aField: [unit(hero('x'), hpRatio: 0.5), unit(hero('w'))],
      );
      b
          .u('a0')
          .statuses
          .add(
            Status(
              kind: StatusKind.rooted,
              value: 1,
              ticksLeft: 3,
              tickOn: Side.a,
              source: 'kokBagi',
              sourceSide: Side.b,
            ),
          );
      b.must(const CastMiracle(Side.a, miracle: MiracleId.akSu));
      expect(b.u('a0').hp, 500 + (1000 * MiracleRules.akSuHeal).round());
      expect(b.u('a0').isRooted, isFalse);
    });

    test('Ak Örtü: rakibin 3 sırası boyunca hasar azalır', () {
      final b = withMiracle(MiracleId.akOrtu);
      b.must(const CastMiracle(Side.a, miracle: MiracleId.akOrtu));
      final normal = (100 * 100 / 130).floor();
      expect(
        b.damageOf(b.u('b0'), b.u('a0')),
        (100 * 100 / 130 * (1 - MiracleRules.akOrtuReduction)).floor(),
      );
      for (var i = 0; i < 3; i++) {
        b.must(Pass(b.state.current));
        b.must(Pass(b.state.current));
      }
      expect(b.damageOf(b.u('b0'), b.u('a0')), normal);
    });

    test('Yazgı Bükümü: takım 3 tur önceki hâline döner, ölüler dirilir', () {
      final b = battle(aMiracles: {MiracleId.yazgiBukumu}, seed: 99);
      // a0'ı rakip öldürsün.
      b.must(const Pass(Side.a));
      b.u('a0').hp = 1;
      b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a0'));
      expect(b.u('a0').isAlive, isFalse);
      b.must(const Pass(Side.b));
      for (var i = 0; i < 2; i++) {
        b.must(const Pass(Side.a));
        b.must(const Pass(Side.b));
      }
      b.setKut(Side.a, 15);
      b.must(const CastMiracle(Side.a, miracle: MiracleId.yazgiBukumu));
      expect(b.u('a0').isAlive, isTrue);
      expect(b.u('a0').hp, 1000);
      expect(b.u('a0').slot, 0);
      // Kut geri sarılmaz.
      expect(b.state.sideOf(Side.a).kut, 3);
    });
  });

  group('Kayra', () {
    test('Toprak Mührü: rakibin ilk mucizesi boşa düşer, Kut ve bedel '
        'ödenir', () {
      final b = battle(
        aMiracles: {MiracleId.toprakMuhru},
        bMiracles: {MiracleId.kargasa},
      );
      b.setKut(Side.a, 15);
      b.must(const CastMiracle(Side.a, miracle: MiracleId.toprakMuhru));
      expect(b.state.sideOf(Side.b).hasEffect(SideEffectKind.sealed), isTrue);
      b.must(const Pass(Side.a));
      b.setKut(Side.b, 15);
      final r = b.must(const CastMiracle(Side.b, miracle: MiracleId.kargasa));
      expect(r.events.whereType<MiracleCast>().single.wasSealed, isTrue);
      expect(b.state.sideOf(Side.a).field.length, 3);
      expect(b.state.sideOf(Side.b).kut, 3);
      expect(b.state.sideOf(Side.b).passivesSuppressed, isTrue);
      expect(b.state.sideOf(Side.b).hasEffect(SideEffectKind.sealed), isFalse);
    });

    test('Toprak Mührü 5 tur sonra kalkar', () {
      final b = battle(aMiracles: {MiracleId.toprakMuhru});
      b.setKut(Side.a, 15);
      b.must(const CastMiracle(Side.a, miracle: MiracleId.toprakMuhru));
      b.must(const Pass(Side.a));
      for (var i = 0; i < 5; i++) {
        expect(b.state.sideOf(Side.b).hasEffect(SideEffectKind.sealed), isTrue);
        b.must(const Pass(Side.b));
        b.must(const Pass(Side.a));
      }
      expect(b.state.sideOf(Side.b).hasEffect(SideEffectKind.sealed), isFalse);
    });

    test('Susturan Toprak: rakip Töz kullanamaz, deneme Kut harcamaz ve '
        'kaynağı söyler', () {
      const toz = TozDef(
        id: 'vurus',
        kutCost: 2,
        cooldown: 2,
        target: TozTarget.none,
        effects: [TozTeamHeal(percent: 0.1)],
      );
      final b = battle(
        aMiracles: {MiracleId.susturanToprak},
        bField: [
          unit(hero('y', toz1: toz), ownedTier: 2),
          unit(hero('z')),
        ],
      );
      b.setKut(Side.a, 15);
      b.must(const CastMiracle(Side.a, miracle: MiracleId.susturanToprak));
      b.must(const Pass(Side.a));
      b.setKut(Side.b, 10);
      b.must(const Evolve(Side.b, unitId: 'b0'));
      final kut = b.state.sideOf(Side.b).kut;
      final r = b.apply(const UseToz(Side.b, unitId: 'b0', index: 1));
      expect(r.rejection?.code, RejectionCode.locked);
      expect(r.rejection?.source, 'susturanToprak');
      expect(r.rejection?.sourceSide, Side.a);
      expect(b.state.sideOf(Side.b).kut, kut);
    });

    test('Kök Bağı: hedef saldıramaz, çekilemez; süresi bitince çözülür', () {
      final b = battle(
        aMiracles: {MiracleId.kokBagi},
        bBench: [unit(hero('yb'))],
      );
      b.setKut(Side.a, 15);
      b.must(
        const CastMiracle(Side.a, miracle: MiracleId.kokBagi, targetId: 'b0'),
      );
      b.must(const Pass(Side.a));
      for (var i = 0; i < MiracleRules.kokBagiRounds; i++) {
        final attack = b.apply(
          const Attack(Side.b, attackerId: 'b0', targetId: 'a0'),
        );
        expect(attack.rejection?.code, RejectionCode.locked);
        expect(attack.rejection?.source, 'kokBagi');
        final swap = b.apply(
          const Swap(Side.b, fieldUnitId: 'b0', benchUnitId: 'b3'),
        );
        expect(swap.rejection?.code, RejectionCode.locked);
        b.must(const Pass(Side.b));
        b.must(const Pass(Side.a));
      }
      expect(b.u('b0').isRooted, isFalse);
    });
  });

  group('etki grupları turla açılır (5/10/15. tur sonrası)', () {
    Battle locked() {
      final b = battle(
        aMiracles: MiracleId.values.toSet(),
        miracleRoundLock: true,
      );
      b.setKut(Side.a, 15);
      return b;
    }

    test('gruplar doğru', () {
      expect(
        {
          for (final d in miracleDefs.values)
            if (d.unlockAfterRound == MiracleUnlock.support) d.id,
        },
        {MiracleId.kanBedeli, MiracleId.akSu, MiracleId.akOrtu},
      );
      expect(
        {
          for (final d in miracleDefs.values)
            if (d.unlockAfterRound == MiracleUnlock.control) d.id,
        },
        {MiracleId.toprakMuhru, MiracleId.susturanToprak, MiracleId.kokBagi},
      );
      expect(
        {
          for (final d in miracleDefs.values)
            if (d.unlockAfterRound == MiracleUnlock.finisher) d.id,
        },
        {MiracleId.kargasa, MiracleId.olumCagrisi, MiracleId.yazgiBukumu},
      );
    });

    test('vakti gelmeden reddedilir, Kut harcanmaz', () {
      final b = locked();
      final r = b.apply(const CastMiracle(Side.a, miracle: MiracleId.akSu));
      expect(r.rejection?.code, RejectionCode.miracleLocked);
      expect(b.state.sideOf(Side.a).kut, 15);
      expect(b.miracleOpensAtRound(MiracleId.akSu), 6);
      expect(b.miracleOpensAtRound(MiracleId.kokBagi), 11);
      expect(b.miracleOpensAtRound(MiracleId.kargasa), 16);
    });

    test('tur sayısına göre kademeli açılır', () {
      final b = locked();
      Set<MiracleId> open() => {
        for (final id in MiracleId.values)
          if (b.miracleBlocker(id)?.code != RejectionCode.miracleLocked) id,
      };
      b.state.round = 5;
      expect(open(), isEmpty);
      b.state.round = 6;
      expect(open(), {MiracleId.kanBedeli, MiracleId.akSu, MiracleId.akOrtu});
      b.state.round = 11;
      expect(open().length, 6);
      expect(open(), contains(MiracleId.kokBagi));
      b.state.round = 16;
      expect(open(), MiracleId.values.toSet());
    });

    test('5. tur oynanıp bitince destek mucizesi kullanılabilir', () {
      final b = locked();
      while (b.state.round <= MiracleUnlock.support) {
        b.must(Pass(b.state.current));
      }
      expect(b.state.current, Side.a);
      b.setKut(Side.a, 15);
      b.must(const CastMiracle(Side.a, miracle: MiracleId.akSu));
    });
  });
}
