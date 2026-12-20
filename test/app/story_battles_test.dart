import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/story/story_battles.dart';
import 'package:kam_engine/kam_engine.dart';

/// Hikaye savaşlarının dengesi: oyuncunun yerine bot oynar, rakip savaşın
/// kendi zorluğunda. Yeni başlayan oyuncu (acemi bot) de çoğunlukla
/// kazanabilmeli, ama savaş tek taraflı olmamalı.
double winRate(String id, BotDifficulty player, {int games = 120}) {
  final def = storyBattles[id]!;
  var wins = 0;
  for (var g = 0; g < games; g++) {
    final battle = Battle.start(def.setup());
    final bots = {
      Side.a: Bot(Side.a, difficulty: player, seed: g * 31 + 7),
      Side.b: Bot(
        Side.b,
        difficulty: def.difficulty,
        tankFirst: true,
        seed: g * 17 + 3,
      ),
    };
    var steps = 0;
    var sira = -1;
    var tried = <String>{};
    while (!battle.state.isOver) {
      expect(steps++, lessThan(5000), reason: '$id takıldı');
      if (battle.state.sira != sira) {
        sira = battle.state.sira;
        tried = <String>{};
      }
      battle.apply(bots[battle.state.current]!.next(battle, tried));
    }
    if (battle.state.outcome!.winner == Side.a) wins++;
  }
  return wins / games;
}

void main() {
  for (final id in storyBattles.keys.where(
    (k) => !storyBattles[k]!.scriptedLoss,
  )) {
    test('$id dengesi', () {
      final novice = winRate(id, BotDifficulty.acemi);
      final skilled = winRate(id, BotDifficulty.usta);
      // ignore: avoid_print
      print(
        '$id acemi ${novice.toStringAsFixed(2)} usta '
        '${skilled.toStringAsFixed(2)}',
      );
      expect(novice, greaterThanOrEqualTo(0.5));
      expect(skilled, greaterThanOrEqualTo(0.85));
    });
  }

  test('senaryo yenilgisi: p2_sahmeran Şahmeran kazanır, savaş takılmaz', () {
    expect(storyBattles['p2_sahmeran']!.scriptedLoss, isTrue);
    expect(winRate('p2_sahmeran', BotDifficulty.usta), 0);
  });
}
