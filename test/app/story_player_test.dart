import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/server/battle_room.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/story/chapter_script.dart';
import 'package:kam/app/story/story_map_data.dart';
import 'package:kam/app/story/story_player.dart';
import 'package:kam/app/story/story_battles.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam/sandbox/battle_tutorial.dart';
import 'package:kam/sandbox/status_info.dart';
import 'package:kam/app/widgets/kam_widgets.dart';
import 'package:kam/app/widgets/reward_tile.dart';
import 'package:kam_core/kam_core.dart'
    show ChapterReward, chapterLoot, xpForLevel, sideStoryDefs;
import 'package:kam_engine/kam_engine.dart';

/// Bölüm dosyaları ayrıştırılır ve Önsöz bölümleri baştan sona
/// oynanır; küçük ve büyük ekranda taşma olmamalı.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
  });
  // Savaşlar sunucuda açılır: testte aynı kurallar bellekte.
  setUp(() => GameServer.instance.debugUseLocal());

  test('tüm bölüm dosyaları ayrışır ve haritadaki bir bölüme ait', () {
    final ids = {
      for (final c in storyChapters) c.id,
      for (final s in sideStoryDefs)
        for (var e = 0; e < s.written; e++) s.episodeId(e),
    };
    final files = Directory(
      'assets/story',
    ).listSync().whereType<File>().where((f) => f.path.endsWith('.yaml'));
    expect(files, isNotEmpty);
    for (final f in files) {
      final s = ChapterScript.parse(f.readAsStringSync());
      expect(ids, contains(s.id), reason: f.path);
      expect(s.scenes, isNotEmpty);
      for (final sc in s.scenes) {
        for (final l in sc.lines) {
          if (l.battle != null) {
            expect(storyBattles, contains(l.battle), reason: f.path);
          }
        }
      }
    }
  });

  test('ekipteki kahraman oyuncunun kademesiyle, ötekiler sabit', () async {
    CastMember member(String chapter, String id) => ChapterScript.parse(
      File('assets/story/$chapter.yaml').readAsStringSync(),
    ).cast[id]!;
    final dag = member('b3_2', 'dagHani');
    expect(dag.cutout, isTrue);
    expect(dag.portrait, 'assets/ui/heroes/hero_dagHani_1.webp');

    await GameServer.instance.debugUseLocal(
      state: {
        'unlocked': ['dagHani'],
        'xp': {'dagHani': xpForLevel(20)},
        'kamXp': 1 << 30,
        'stars': {'dagHani': 5},
        'tiers': {'dagHani': 2},
      },
    );
    expect(GameServer.instance.data.ownedTier('dagHani'), 2);
    expect(dag.portraitFor(1), 'assets/ui/heroes/hero_dagHani_2.webp');
    // Savaşılan Abra ekipte değil: sabit.
    expect(
      member('b3_2', 'abra').portrait,
      endsWith('ui/heroes/hero_abra_1.webp'),
    );
  });

  test('sahnedeki kahraman görselleri var', () {
    for (final f in Directory('assets/story').listSync().whereType<File>()) {
      if (!f.path.endsWith('.yaml')) continue;
      for (final m in ChapterScript.parse(f.readAsStringSync()).cast.values) {
        if (m.hero == null) continue;
        for (var t = 1; t <= 3; t++) {
          final p = 'assets/ui/heroes/hero_${m.hero}_$t.webp';
          expect(File(p).existsSync(), isTrue, reason: '${f.path} $p');
        }
      }
    }
  });

  for (final chapter in const [
    'p1', 'p2', 'p3', 'p4', //
    'y_dagHani_1', 'y_tulpar_1', 'y_arcura_1', 'y_abra_1', 'y_itbarak_1',
    'y_kambar_1', 'y_huma_1', 'y_semruk_1', 'y_tepegoz_1',
    'y_sahmeran_1', 'y_bayanay_1', 'y_dagHani_2', 'y_arcura_2',
    'y_merkut_1', 'y_semruk_2', 'y_tulpar_2', 'y_kambar_2', 'y_talayHan_1',
    'y_talayHan_3',
    'y_yutpa_3',
    'y_yalcuk_3',
    'y_alKarisi_3',
    'y_yelbegen_3',
    'y_kambar_3',
    'y_arcura_3',
    'y_itbarak_3',
    'y_bozkurt_3',
    'y_dagHani_3',
    'y_tepegoz_3',
    'y_huma_3',
    'y_merkut_3',
    'y_sahmeran_3',
    'y_bayanay_3',
    'y_tulpar_3',
    'y_abra_3',
    'y_semruk_3',
    'y_merkut_2',
    'y_sahmeran_2',
    'y_bayanay_2',
    'y_yalcuk_2',
    'y_abra_2',
    'y_talayHan_2',
    'y_yutpa_2',
    'y_alKarisi_2',
    'y_yelbegen_2',
    'y_bozkurt_2',
    'y_alKarisi_1',
    'y_huma_2',
    'y_yalcuk_1',
    'y_yutpa_1',
    'y_itbarak_2',
    'y_tepegoz_2',
    'y_yelbegen_1',
    'y_bozkurt_1',
  ])
    for (final size in const [Size(320, 568), Size(430, 932)]) {
      for (final locale in const [Locale('tr'), Locale('en')]) {
        testWidgets('$chapter baştan sona $size $locale', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final raw = File('assets/story/$chapter.yaml').readAsStringSync();
          final script = ChapterScript.parse(raw);
          final hasBattle = script.scenes.any(
            (s) => s.lines.any((l) => l.battle != null),
          );
          StoryEnd? result;
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              supportedLocales: L.supportedLocales,
              localizationsDelegates: L.localizationsDelegates,
              home: Builder(
                builder: (context) => TextButton(
                  onPressed: () async =>
                      result = await StoryPlayer.open(context, script),
                  child: const Text('aç'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('aç'));
          await tester.pump(const Duration(milliseconds: 700));

          final l = locale.languageCode == 'en'
              ? lookupL(const Locale('en'))
              : lookupL(const Locale('tr'));
          var guard = 0;
          var sawBattle = false;
          while (find.text(l.chapterComplete).evaluate().isEmpty) {
            expect(guard++, lessThan(200));
            // Tanıtım savaşı: savaş ekranı açıldıysa kazanılmış gibi kapat.
            if (find.byType(BattleScreen).evaluate().isNotEmpty) {
              sawBattle = true;
              final nav = tester.state<NavigatorState>(find.byType(Navigator));
              nav.pop(true);
              await tester.pump(const Duration(milliseconds: 500));
              await tester.pump(const Duration(milliseconds: 500));
              continue;
            }
            // Satırı tamamla, sonra geç.
            await tester.tapAt(Offset(size.width / 2, size.height * 0.4));
            await tester.pump(const Duration(milliseconds: 50));
            await tester.tapAt(Offset(size.width / 2, size.height * 0.4));
            await tester.pump(const Duration(milliseconds: 50));
          }
          await tester.tapAt(Offset(size.width / 2, size.height / 2));
          await tester.pump(const Duration(milliseconds: 700));
          expect(result, StoryEnd.finished);
          expect(sawBattle, hasBattle);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 13));
        });
      }
    }

  // En kalabalık ganimet (akçe + parça + altı cevher + açılan kahraman) küçük
  // ekrana sığmalı; yazılamayan bitiriş yeniden denenir.
  for (final size in const [Size(320, 568), Size(430, 932)])
    testWidgets('bölüm sonunda ganimet $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final script = ChapterScript.parse('''
id: b1_9
cast: {}
scenes:
  - id: son
    lines:
      - tr: Bitti.
        en: Done.
''');
      var calls = 0;
      StoryEnd? result;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          supportedLocales: L.supportedLocales,
          localizationsDelegates: L.localizationsDelegates,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await StoryPlayer.open(
                context,
                script,
                hasNext: true,
                onFinished: () async => ++calls == 1
                    ? (ok: false, reward: null)
                    : (
                        ok: true,
                        reward: ChapterReward(
                          loot: chapterLoot['b1_9']!,
                          opened: const {'dagHani'},
                        ),
                      ),
              ),
              child: const Text('aç'),
            ),
          ),
        ),
      );
      final l = lookupL(const Locale('tr'));
      await tester.tap(find.text('aç'));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      final top = Offset(size.width / 2, size.height * 0.2);
      await tester.tapAt(top);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(top);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text(l.chapterLootFailed), findsOneWidget);
      expect(find.byType(RewardTile), findsNothing);
      // Yalnız "Tekrar dene"; "Sonraki bölüm" ganimet alınınca çıkar.
      expect(find.byType(KamButton), findsOneWidget);
      await tester.tap(find.byType(KamButton));
      await tester.pump(const Duration(milliseconds: 100));

      expect(calls, 2);
      expect(find.byType(RewardTile), findsNWidgets(8));
      expect(find.text('+500'), findsOneWidget);
      expect(find.textContaining('açıldı!'), findsOneWidget);
      await tester.tap(find.byType(KamButton));
      await tester.pump(const Duration(milliseconds: 700));
      expect(result, StoryEnd.next);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 13));
    });

  testWidgets('Ö1 tanıtım savaşı: adım adım öğretici baştan sona', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SeenStatuses.debugSet({});
    addTearDown(() => SeenStatuses.debugSet(null));
    final def = storyBattles['p1_yilki']!;
    BattleRoom? room;
    BattleRoom.start({
      'kind': 'story',
      'story': 'p1_yilki',
    }).then((r) => room = r);
    await tester.pump();
    expect(room, isNotNull);
    await tester.pumpWidget(
      MaterialApp(
        home: BattleScreen(
          setup: room!.setup,
          room: room,
          vsBot: true,
          botDifficulty: def.difficulty,
          botName: def.botName,
          practice: true,
          story: true,
          coach: def.coach,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('BABA'), findsOneWidget);
    // Kutu kendiliğinden kapanmaz.
    final first = def.coach!.tutorial.first.text;
    await tester.pump(const Duration(seconds: 20));
    expect(find.text(first), findsOneWidget);

    final seen = <String>{};
    for (var i = 0; i < 200; i++) {
      final step = def.coach!.tutorial.where(
        (s) => find.text(s.text).evaluate().isNotEmpty,
      );
      if (step.isEmpty) {
        // Bot oynuyor ya da öğretici bitti.
        if (seen.contains(def.coach!.tutorial.last.text)) break;
        await tester.pump(const Duration(milliseconds: 400));
        continue;
      }
      seen.add(step.first.text);
      // Öğretici sürerken genel "Yeni etki" kutusu çıkmaz.
      expect(find.textContaining('YENİ ETKİ'), findsNothing);
      if (find.text('DEVAM').evaluate().isNotEmpty) {
        await tester.tap(find.text('DEVAM'));
      } else if (step.first.anchor == TutAnchor.targetStrip) {
        await tester.tap(find.text('SALDIR'));
      } else {
        await tester.tapAt(
          tester.getCenter(find.byKey(const ValueKey('tut-hole'))),
        );
      }
      await tester.pump(const Duration(milliseconds: 300));
    }
    for (final s in def.coach!.tutorial) {
      if (s.skipIf != null) continue;
      expect(seen, contains(s.text));
    }
    expect(seen, contains(contains('Evrim')));
    expect(seen, contains(contains('Kurdun uluması')));
    expect(SeenStatuses.markSeen(StatusKind.attackBuff), isFalse);
    // Bot sunucuda oynadı: günlük sunucuda, ekranla aynı.
    final backend = GameServer.instance.debugBackend as LocalGameBackend;
    final log = backend.battles[room!.id]!.log;
    expect(log.where((m) => m['s'] == 'b'), isNotEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  });

  testWidgets('öğretici: ekran sunucudan yeniden kurulunca seçim düşmez', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SeenStatuses.debugSet({});
    addTearDown(() => SeenStatuses.debugSet(null));
    final backend = _WrongHashBackend();
    await GameServer.instance.attach(backend);
    final def = storyBattles['p1_yilki']!;
    BattleRoom? room;
    BattleRoom.start({
      'kind': 'story',
      'story': 'p1_yilki',
    }).then((r) => room = r);
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        home: BattleScreen(
          setup: room!.setup,
          room: room,
          vsBot: true,
          botDifficulty: def.difficulty,
          botName: def.botName,
          practice: true,
          story: true,
          coach: def.coach,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    final steps = def.coach!.tutorial;
    final aim = steps.firstWhere((s) => s.wait is TutTarget);
    for (var i = 0; i < 60 && find.text(aim.text).evaluate().isEmpty; i++) {
      if (find.text('DEVAM').evaluate().isNotEmpty) {
        await tester.tap(find.text('DEVAM'));
      } else if (find.byKey(const ValueKey('tut-hole')).evaluate().isNotEmpty) {
        await tester.tapAt(
          tester.getCenter(find.byKey(const ValueKey('tut-hole'))),
        );
      }
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(backend.wrong, 1);
    expect(find.text(aim.text), findsOneWidget);
    // Uluma'dan sonra itbaraka dokununca uyarı değil, hedef şeridi çıkar.
    await tester.tapAt(
      tester.getCenter(find.byKey(const ValueKey('tut-hole'))),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Önce kendi kahramanını seç.'), findsNothing);
    expect(find.text('SALDIR'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  });
}

/// İlk hamlenin özetini bozar: ekran sunucudan ayrışmış sayılır.
class _WrongHashBackend extends LocalGameBackend {
  int wrong = 0;

  @override
  Future<Map<String, Object?>> send(
    String action,
    Map<String, Object?> args,
  ) async {
    final r = await super.send(action, args);
    final moves = (r['result'] as Map?)?['moves'] as List?;
    if (action == 'battle_move' && wrong == 0 && moves != null) {
      final m = moves.first as Map;
      m['h'] = (m['h'] as int) ^ 1;
      wrong++;
    }
    return r;
  }
}
