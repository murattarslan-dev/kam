import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/story/story_battles.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam/sandbox/texts.dart' show tozNameTr;
import 'package:kam_core/kam_core.dart' show storyBattleDefs;
import 'package:kam_engine/kam_engine.dart';

/// Yan hikayelerin ilk bölümleri kahramanın pasifini tanıtır (Murat 24 Ara):
/// pasif savaşta işler ve ilk işlediğinde delikanlı onu söyler.
String _tozId(String hero, int n) {
  final h = Roster.all.firstWhere((h) => h.id == hero);
  return (n == 1 ? h.toz1 : h.toz2)!.id;
}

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
    'y_pay': BattleRule.killReward,
    'y_davul': BattleRule.attackAura,
    'y_kisrak': BattleRule.critDampen,
    'y_kaf': BattleRule.bloodFang,
    'y_bas': BattleRule.headLost,
    'y_bogaz': BattleRule.killStack,
    'y_dolunay': BattleRule.fullMoon,
    'y_igne': BattleRule.healCut,
  };

  // 2. bölümler 1. Töz'ü, 3. bölümler 2. Töz'ü anlatır (Murat 26 Ara).
  const toz = {
    'y_cig': ('dagHani', 1),
    'y_ev': ('arcura', 1),
    'y_lokma': ('semruk', 1),
    'y_orgu': ('tulpar', 1),
    'y_kemend': ('kambar', 1),
    'y_boru': ('bozkurt', 2),
    'y_suru': ('itbarak', 2),
    'y_gidik': ('arcura', 2),
    'y_yilki': ('kambar', 2),
    'y_baslik': ('yelbegen', 2),
    'y_binis': ('alKarisi', 2),
    'y_ayisigi': ('yalcuk', 2),
    'y_tutulma': ('yutpa', 2),
    'y_kirbac': ('talayHan', 2),
    'y_tasima': ('semruk', 2),
    'y_dip': ('abra', 2),
    'y_binici': ('tulpar', 2),
    'y_sonok': ('bayanay', 2),
    'y_ikincisu': ('sahmeran', 2),
    'y_dalis': ('merkut', 2),
    'y_kurultay': ('huma', 2),
    'y_agiz': ('tepegoz', 2),
    'y_cati': ('dagHani', 2),
    'y_uluma': ('bozkurt', 1),
    'y_nobet': ('yelbegen', 1),
    'y_ciger': ('alKarisi', 1),
    'y_muska': ('yutpa', 1),
    'y_med': ('talayHan', 1),
    'y_gomlek': ('abra', 1),
    'y_hilal': ('yalcuk', 1),
    'y_yarim': ('bayanay', 1),
    'y_ilksu': ('sahmeran', 1),
    'y_isik': ('merkut', 1),
    'y_harac': ('tepegoz', 1),
    'y_zincir': ('itbarak', 1),
    'y_kirk': ('huma', 1),
  };

  test(
    'Töz bölümünün savaşında o Töz kademesi olmayan oyuncuya da açıktır',
    () {
      for (final MapEntry(key: id, value: (hero, n)) in toz.entries) {
        final def = storyBattleDefs[id]!;
        for (final own in [
          const <String, UnitSetup>{},
          {
            hero: UnitSetup(
              def: Roster.all.firstWhere((h) => h.id == hero),
              bonusStars: 3,
            ),
          },
        ]) {
          final u = Battle.start(
            def.setupWith(own),
          ).state.sideOf(Side.a).units.firstWhere((u) => u.def.id == hero);
          expect(u.tozUnlocked(n), isTrue, reason: id);
          expect(u.onField, isTrue, reason: id);
        }
        expect(
          storyBattles[id]!.coach!.opening.last,
          contains(tozNameTr(_tozId(hero, n))),
          reason: id,
        );
      }
    },
  );

  test('her yan savaşta tanıtılan pasif savaş içinde işler', () {
    expect({
      ...hero.keys,
      ...toz.keys,
    }, storyBattleDefs.keys.where((k) => k.startsWith('y_')).toSet());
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
