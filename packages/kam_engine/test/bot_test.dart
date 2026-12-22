import 'dart:math';

import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

/// İki botu baştan sona savaştırır; her hamlenin kabul edildiğini, savaşın
/// kurallar içinde bittiğini doğrular.
({BattleState state, Map<String, int> actions}) duel(
  BotPersonality a,
  BotPersonality b, {
  required int seed,
  int tier = 3,
  BotDifficulty da = BotDifficulty.usta,
  BotDifficulty db = BotDifficulty.usta,
  void Function(Battle battle)? onTurn,
}) {
  final rnd = Random(seed);
  final ids = Roster.all.toList()..shuffle(rnd);
  SideSetup side(Iterable<HeroDef> defs) {
    final list = [for (final d in defs) UnitSetup(def: d, ownedTier: tier)];
    return SideSetup(
      field: list.take(3).toList(),
      bench: list.skip(3).toList(),
      miracles: MiracleId.values.toSet(),
    );
  }

  final battle = Battle.start(
    BattleSetup(
      mode: BattleMode.practice,
      seed: seed,
      firstSide: Side.a,
      a: side(ids.take(5)),
      b: side(ids.skip(5).take(5)),
    ),
  );
  final bots = {
    Side.a: Bot(Side.a, personality: a, difficulty: da, seed: seed),
    Side.b: Bot(Side.b, personality: b, difficulty: db, seed: seed + 1),
  };
  final counts = <String, int>{};
  var siras = 0;
  while (!battle.state.isOver) {
    final side = battle.state.current;
    final sira = battle.state.sira;
    onTurn?.call(battle);
    final tried = <String>{};
    var guard = 0;
    while (!battle.state.isOver &&
        battle.state.current == side &&
        battle.state.sira == sira) {
      final action = guard++ > 60
          ? Pass(side)
          : bots[side]!.next(battle, tried);
      final res = battle.apply(action);
      if (res.accepted) {
        final k = '${side.name}${action.runtimeType}';
        counts[k] = (counts[k] ?? 0) + 1;
      } else {
        expect(action, isNot(isA<Pass>()), reason: 'Pas reddedilmemeli');
      }
    }
    expect(++siras, lessThan(Rules.maxRounds * 2 + 5));
  }
  return (state: battle.state, actions: counts);
}

void main() {
  group('Bot kişilikleri', () {
    test('her hazır kişilik birbirine karşı savaşı bitirir', () {
      var seed = 1;
      for (final a in BotPreset.values) {
        for (final b in BotPreset.values) {
          final r = duel(a.personality, b.personality, seed: seed++);
          expect(r.state.outcome, isNotNull);
        }
      }
    });

    test('temkinli kenara çeker, akıncı hiç çekmez', () {
      var temkinli = 0, akinci = 0;
      for (var seed = 0; seed < 12; seed++) {
        final r = duel(
          BotPreset.temkinli.personality,
          BotPreset.akinci.personality,
          seed: seed,
        );
        temkinli += (r.actions['aSwap'] ?? 0) + (r.actions['aWithdraw'] ?? 0);
        akinci += (r.actions['bSwap'] ?? 0) + (r.actions['bWithdraw'] ?? 0);
      }
      expect(temkinli, greaterThan(0));
      expect(akinci, 0);
    });

    test('Kut biriktiren mucize için Kut ayırır', () {
      const saver = BotPersonality(evolveVsSave: 1, tozVsMiracle: 1);
      const spender = BotPersonality(evolveVsSave: -1, tozVsMiracle: -1);
      double avgKut(BotPersonality p) {
        var total = 0, n = 0;
        for (var seed = 0; seed < 8; seed++) {
          final rnd = Random(seed);
          final ids = Roster.all.toList()..shuffle(rnd);
          final battle = Battle.start(
            BattleSetup(
              mode: BattleMode.practice,
              seed: seed,
              firstSide: Side.a,
              a: SideSetup(
                field: [
                  for (final d in ids.take(3)) UnitSetup(def: d, ownedTier: 3),
                ],
                miracles: MiracleId.values.toSet(),
              ),
              b: SideSetup(
                field: [
                  for (final d in ids.skip(3).take(3))
                    UnitSetup(def: d, ownedTier: 3),
                ],
              ),
            ),
          );
          final bot = Bot(Side.a, personality: p);
          // Yalnız ilk 6 sıra: mucizeler henüz açılmadı, fark biriktirmede.
          for (var i = 0; i < 6 && !battle.state.isOver; i++) {
            final tried = <String>{};
            final sira = battle.state.sira;
            while (battle.state.current == Side.a &&
                battle.state.sira == sira &&
                !battle.state.isOver) {
              battle.apply(bot.next(battle, tried));
            }
            total += battle.state.sideOf(Side.a).kut;
            n++;
            if (!battle.state.isOver) battle.apply(Pass(Side.b));
          }
        }
        return total / n;
      }

      expect(avgKut(saver), greaterThan(avgKut(spender)));
    });

    test('avcı öldürebileceği düşmanı seçer', () {
      final atk = UnitSetup(def: Roster.bozkurt);
      final weak = UnitSetup(def: Roster.tulpar, hpRatio: 0.05);
      final battle = Battle.start(
        BattleSetup(
          mode: BattleMode.practice,
          seed: 3,
          firstSide: Side.a,
          a: SideSetup(field: [atk]),
          b: SideSetup(
            field: [
              UnitSetup(def: Roster.dagHani),
              weak,
              UnitSetup(def: Roster.huma),
            ],
          ),
        ),
      );
      final bot = Bot(Side.a, personality: BotPreset.avci.personality);
      final action = bot.next(battle, {});
      expect(action, isA<Attack>());
      expect(
        (action as Attack).targetId,
        battle.state.sideOf(Side.b).units[1].id,
      );
    });

    test('acemi ustaya genelde yenilir', () {
      var usta = 0;
      for (var seed = 0; seed < 20; seed++) {
        final r = duel(
          BotPreset.bilge.personality,
          BotPreset.bilge.personality,
          seed: seed,
          da: BotDifficulty.usta,
          db: BotDifficulty.acemi,
        );
        if (r.state.outcome!.winner == Side.a) usta++;
      }
      expect(usta, greaterThan(10));
    });

    test('tözcü Töz, evrimci evrim önceler', () {
      var tozcuToz = 0, kademeciToz = 0, tozcuEvo = 0, kademeciEvo = 0;
      for (var seed = 0; seed < 10; seed++) {
        final r = duel(
          const BotPersonality(tozVsMiracle: -1),
          const BotPersonality(evolveVsSave: -1),
          seed: seed,
        );
        tozcuToz += r.actions['aUseToz'] ?? 0;
        kademeciToz += r.actions['bUseToz'] ?? 0;
        tozcuEvo += r.actions['aEvolve'] ?? 0;
        kademeciEvo += r.actions['bEvolve'] ?? 0;
      }
      expect(
        tozcuToz / (tozcuEvo + 1),
        greaterThan(kademeciToz / (kademeciEvo + 1)),
      );
    });

    test('kişilik JSON gidiş-dönüş', () {
      for (final p in BotPreset.values) {
        expect(BotPersonality.fromJson(p.personality.toJson()), p.personality);
      }
    });

    test('hazırlık maçı şarj kullanmaz, rakip insan değil', () {
      expect(BattleMode.practice.usesCharge, isFalse);
      expect(BattleMode.practice.hasHumanOpponent, isFalse);
    });
  });
}
