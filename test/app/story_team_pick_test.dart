import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/story/chapter_script.dart';
import 'package:kam/app/story/story_player.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam/sandbox/setup_screen.dart';
import 'package:kam/sandbox/status_info.dart';
import 'package:kam_core/kam_core.dart';

/// Hikaye savaşından önce takım seçimi (Murat 26 Ara): senaryonun kahramanı
/// kilitli, kalan yerler oyuncunun.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) => Completer<Object?>().future,
        );
    await UiAssets.load();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> open(
    WidgetTester tester,
    String battle,
    List<String> owned,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SeenStatuses.debugSet({});
    addTearDown(() => SeenStatuses.debugSet(null));
    await tester.runAsync(
      () => GameServer.instance.debugUseLocal(
        state: {
          'manualOpen': true,
          'unlocked': owned,
          'story': {'done': 20, 'loot': 20},
        },
      ),
    );
    final script = ChapterScript.parse('''
id: deneme
cast: {}
scenes:
  - id: s
    title: { tr: "S", en: "S" }
    bg: [bg_b1_kervan.jpg]
    lines:
      - battle: $battle
      - tr: "Bitti"
        en: "Done"
''');
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        supportedLocales: L.supportedLocales,
        localizationsDelegates: L.localizationsDelegates,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<StoryEnd>(
                builder: (_) => StoryPlayer(script: script),
              ),
            ),
            child: const Text('aç'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('aç'));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  }

  const team = ['dagHani', 'tulpar', 'arcura', 'kambar', 'semruk'];

  testWidgets('kilitli kahraman takımda, seçimle savaş açılır', (tester) async {
    await open(tester, 'b2_yol', team);
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.text('HİKAYE SAVAŞI'), findsOneWidget);
    expect(find.byIcon(Icons.lock), findsOneWidget);
    await tester.tap(find.text('SAVAŞA BAŞLA'));
    await settle(tester);
    expect(find.byType(BattleScreen), findsOneWidget);
    final field = tester
        .widget<BattleScreen>(find.byType(BattleScreen))
        .setup
        .a;
    expect([...field.field, ...field.bench].map((u) => u.def.id), [
      'tulpar',
      'kambar',
      'arcura',
      'semruk',
    ]);
    expect(GameServer.instance.data.teams[storyTeamKey], [
      'tulpar',
      'kambar',
      'arcura',
      'semruk',
    ]);
    await close(tester);
  });

  testWidgets('takım kurmadan geri dönülünce hikaye kapanır', (tester) async {
    await open(tester, 'b2_yol', team);
    await tester.tap(find.byTooltip('Geri').last);
    await settle(tester);
    expect(find.byType(StoryPlayer), findsNothing);
    expect(find.byType(BattleScreen), findsNothing);
    await close(tester);
  });

  testWidgets('seçecek kimse yoksa savaş doğrudan açılır', (tester) async {
    await open(tester, 'b1_bayanay', ['dagHani', 'tulpar']);
    expect(find.byType(SetupScreen), findsNothing);
    expect(find.byType(BattleScreen), findsOneWidget);
    await close(tester);
  });
}
