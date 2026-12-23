import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/server/battle_room.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/story/story_map.dart';
import 'package:kam/app/story/story_map_data.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam/sandbox/status_info.dart';
import 'package:kam_engine/kam_engine.dart';

/// Yarım kalan hikaye savaşı kaldığı yerden sürer (Murat 23 Ara).
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Testte ses eklentisi yok: çağrılar yanıtsız bekler.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) => Completer<Object?>().future,
        );
    await UiAssets.load();
  });
  setUp(() => GameServer.instance.debugUseLocal());

  LocalBattle battleOf(String id) => GameServer.instance.localBattle(id)!;

  /// Bölümün savaşını açar, [rounds] tur oynar; uygulama kapanmış gibi
  /// savaş sunucuda açık kalır.
  Future<BattleRoom> leaveHalfway(String story, int rounds) async {
    final room = (await BattleRoom.start({'kind': 'story', 'story': story}))!;
    for (var i = 0; i < rounds; i++) {
      final n = battleOf(room.id).log.length + 1;
      final r = await room.send(Pass(Side.a), n);
      expect(r.ok, isTrue);
    }
    return room;
  }

  test('yalnız o bölümün süren savaşı bulunur', () async {
    final room = await leaveHalfway('b1_kambar', 3);
    expect(await BattleRoom.unfinishedStory({}), isNull);
    expect(await BattleRoom.unfinishedStory({'b1_tepegoz'}), isNull);
    final found = await BattleRoom.unfinishedStory({'b1_kambar'});
    expect(found?.id, room.id);
    expect(found!.history.length, battleOf(room.id).log.length);

    // Çekilince savaş biter, sürdürülmez.
    final n = battleOf(room.id).log.length + 1;
    expect((await room.send(Retreat(Side.a), n)).ok, isTrue);
    expect(battleOf(room.id).over, isTrue);
    expect(await BattleRoom.unfinishedStory({'b1_kambar'}), isNull);
  });

  test('günlüğü artık oynatılamayan savaş önerilmez', () async {
    final room = await leaveHalfway('b1_kambar', 2);
    battleOf(room.id).log.removeAt(0);
    expect(await BattleRoom.unfinishedStory({'b1_kambar'}), isNull);
  });

  for (final (chapter, story) in [('b1_3', 'b1_kambar'), ('p1', 'p1_yilki')]) {
    testWidgets('$chapter: devam et ve baştan başla', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SeenStatuses.debugSet({});
      addTearDown(() => SeenStatuses.debugSet(null));
      late BattleRoom room;
      await tester.runAsync(() async => room = await leaveHalfway(story, 3));
      final log = battleOf(room.id).log;
      final played = log.length;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          supportedLocales: L.supportedLocales,
          localizationsDelegates: L.localizationsDelegates,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => playChapter(
                  context,
                  storyChapters.firstWhere((c) => c.id == chapter),
                ),
                child: const Text('aç'),
              ),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await tester.tap(find.text('aç'));
        for (
          var i = 0;
          i < 20 && find.text('Yarım kalan savaş').evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pump(const Duration(milliseconds: 400));
      }

      Future<void> settle() async {
        for (var i = 0; i < 12; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 200));
        }
      }

      // Baştan başla: savaş değil, bölümün ilk sahnesi açılır.
      await open();
      expect(find.textContaining('4. turda'), findsOneWidget);
      await tester.tap(find.text('BAŞTAN BAŞLA'));
      await settle();
      expect(find.byType(BattleScreen), findsNothing);
      await tester.tap(find.byTooltip('Hikayeden çık'));
      await settle();

      // Devam et: sahneler geçilir, savaş aynı günlükle sürer.
      await open();
      await tester.tap(find.text('DEVAM ET'));
      await settle();
      expect(find.byType(BattleScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('tut-hole')), findsNothing);
      expect(log.length, played);
      for (var i = 0; i < 20 && log.length == played; i++) {
        await tester.tap(find.text('SIRAYI BİTİR'), warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(log.length, greaterThan(played));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 13));
    });
  }
}
