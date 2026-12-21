import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

/// Ö1 ağıl savaşı (Murat 21 Ara): bir itbarak ölür, biri ~%10'a inince
/// sağlam olan kaçar, yaralı pes eder; savaş oyuncunun zaferiyle biter.
void main() {
  test('p1_yilki: biri ölür, yaralı sağ kalır, savaş senaryoyla biter', () {
    final def = storyBattleDefs['p1_yilki']!;
    var wins = 0, wounded = 0, rounds = 0;
    const games = 120;
    for (var g = 0; g < games; g++) {
      final battle = Battle.start(def.setup());
      final bots = {
        Side.a: Bot(Side.a, difficulty: BotDifficulty.acemi, seed: g * 31 + 7),
        Side.b: Bot(
          Side.b,
          personality: def.bot,
          difficulty: def.difficulty,
          tankFirst: true,
          seed: g * 17 + 3,
        ),
      };
      var steps = 0, sira = -1;
      var tried = <String>{};
      while (!battle.state.isOver) {
        expect(steps++, lessThan(5000));
        if (battle.state.sira != sira) {
          sira = battle.state.sira;
          tried = <String>{};
        }
        battle.apply(bots[battle.state.current]!.next(battle, tried));
      }
      final o = battle.state.outcome!;
      if (o.winner == Side.a) {
        wins++;
        expect(o.reason, OutcomeReason.scenario);
        final b = battle.state.sideOf(Side.b).units;
        expect(b.where((u) => !u.isAlive).length, 1);
        if (b.any((u) => u.isAlive && u.hpRatio < 0.12)) wounded++;
      }
      rounds += battle.state.round;
    }
    // ignore: avoid_print
    print(
      'acemi kazanma ${wins / games}, yaralı ${wounded / games}, '
      'ort. tur ${rounds / games}',
    );
    expect(wins / games, greaterThanOrEqualTo(0.85));
  });
}
