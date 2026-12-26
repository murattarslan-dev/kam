import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/story/story_battles.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam_core/kam_core.dart' show storyBattleDefs;
import 'package:kam_engine/kam_engine.dart';

/// Yan hikayelerin ilk bölümleri kahramanın pasifini tanıtır (Murat 24 Ara):
/// pasif savaşta işler ve ilk işlediğinde delikanlı onu söyler.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
  });

  const hero = {
    'y_bayanay': BattleRule.defenseAura,
    'y_tulpar': BattleRule.evade,
    'y_yanki': BattleRule.barkSkin,
    'y_yutpa': BattleRule.regenLost,
    'y_kardes': BattleRule.packHunt,
    'y_talay': BattleRule.guardLowest,
    'y_bey': BattleRule.critAura,
    'y_merkut': BattleRule.emberLeft,
    'y_oguz': BattleRule.firstHit,
    'y_iz': BattleRule.healLowest,
  };

  test('her yan savaşta tanıtılan pasif savaş içinde işler', () {
    expect(
      hero.keys.toSet(),
      storyBattleDefs.keys.where((k) => k.startsWith('y_')).toSet(),
    );
    for (final MapEntry(key: id, value: rule) in hero.entries) {
      final lines = storyBattles[id]!.coach!.ruleLines;
      final key = lines.keys.first;
      expect(key.$1, rule, reason: id);
      final def = storyBattleDefs[id]!;
      final b = Battle.start(def.setup());
      final seen = <(BattleRule, Side)>{
        for (final e in b.openingEvents)
          if (e is RuleTriggered) (e.rule, e.side),
      };
      final bots = {
        Side.a: Bot(Side.a, seed: 1),
        // Rakip oyundaki zorlukla oynar.
        Side.b: Bot(
          Side.b,
          tankFirst: def.tankFirst,
          seed: 2,
          difficulty: def.difficulty,
        ),
      };
      var sira = -1;
      var tried = <String>{};
      while (!b.state.isOver && !seen.contains(key)) {
        if (b.state.sira != sira) {
          sira = b.state.sira;
          tried = {};
        }
        final r = b.apply(bots[b.state.current]!.next(b, tried));
        seen.addAll([
          for (final e in r.events)
            if (e is RuleTriggered) (e.rule, e.side),
        ]);
      }
      expect(seen, contains(key), reason: id);
    }
  });

  testWidgets('pasif işleyince delikanlının sözü çıkar', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final def = storyBattles['y_bayanay']!;
    await tester.pumpWidget(
      MaterialApp(
        home: BattleScreen(
          setup: def.setup(),
          vsBot: true,
          story: true,
          coach: def.coach,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Sekiz tur dayanırsa'), findsOneWidget);
    await tester.tap(find.textContaining('Sekiz tur dayanırsa'));
    await tester.pump(const Duration(milliseconds: 600));
    // Kut hamlelerini ilk kez gören oyuncuda önce onların ipuçları gelir.
    for (final title in ['GÜÇLÜ VURUŞ', 'SİPER']) {
      expect(find.text(title), findsOneWidget);
      await tester.tap(find.text('TAMAM'));
      await tester.pump(const Duration(milliseconds: 600));
    }
    expect(find.textContaining('Cebimdeki taş ağırlaştı'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
