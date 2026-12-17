import 'package:flutter_test/flutter_test.dart';
import 'package:kam/sandbox/bot.dart';
import 'package:kam/sandbox/heroes.dart';
import 'package:kam_engine/kam_engine.dart';

void main() {
  test('bot bota karşı savaşlar takılmadan biter', () {
    final outcomes = <String, int>{};
    for (var seed = 1; seed <= 200; seed++) {
      final ids = sandboxHeroes.map((h) => h.def).toList();
      final a = [
        for (var i = 0; i < 5; i++) ids[(seed * 7 + i * 5) % ids.length],
      ];
      final b = [
        for (var i = 0; i < 5; i++) ids[(seed * 11 + i * 3 + 1) % ids.length],
      ];
      SideSetup side(List<HeroDef> d) => SideSetup(
        field: [for (final x in d.take(3)) UnitSetup(def: x, ownedTier: 3)],
        bench: [for (final x in d.skip(3)) UnitSetup(def: x, ownedTier: 3)],
        miracles: MiracleId.values.toSet(),
      );
      final battle = Battle.start(
        BattleSetup(
          mode: BattleMode.friendly,
          seed: seed,
          firstSide: seed.isEven ? Side.a : Side.b,
          a: side(a),
          b: side(b),
        ),
      );
      final bots = {Side.a: SandboxBot(Side.a), Side.b: SandboxBot(Side.b)};
      var steps = 0;
      var sira = -1;
      var tried = <String>{};
      while (!battle.state.isOver) {
        expect(steps++, lessThan(5000), reason: 'seed $seed takıldı');
        if (battle.state.sira != sira) {
          sira = battle.state.sira;
          tried = <String>{};
        }
        final side = battle.state.current;
        final action = bots[side]!.next(battle, tried);
        battle.apply(action);
      }
      final o = battle.state.outcome!;
      final key = '${o.winner}/${o.reason.name}';
      outcomes[key] = (outcomes[key] ?? 0) + 1;
    }
    // ignore: avoid_print
    print(outcomes);
  });
}
