import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/sfx.dart';
import 'package:kam/app/chat/battle_chat.dart';
import 'package:kam/app/chat/chat_service.dart';
import 'package:kam/app/events/tournament_links.dart';
import 'package:kam/app/friends/friend_service.dart';
import 'package:kam/app/pvp/watch_battle.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/battle_chat_view.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam/sandbox/heroes.dart';
import 'package:kam/sandbox/status_info.dart';
import 'package:kam_engine/kam_engine.dart';

/// Savaş izleme ve izleyici sohbeti (Murat 28 Ara). KAM_SHOTS=klasör
/// verilirse ekran görüntülerini yazar.
void main() {
  final shots = Platform.environment['KAM_SHOTS'];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
    await Sfx.instance.setEnabled(false);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) async => <Object?, Object?>{},
        );
    for (final (family, file) in const [
      ('Cinzel', 'assets/fonts/Cinzel.ttf'),
      ('NotoSans', 'assets/fonts/NotoSans.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(file))).load();
    }
  });
  setUp(() => SeenStatuses.debugSet({'kutHamleleri'}));
  tearDown(() {
    SeenStatuses.debugSet(null);
    FriendService.blocked.value = const {};
  });

  BattleSetup setup() {
    SideSetup side(List<String> ids) => SideSetup(
      field: [
        for (final id in ids.take(3))
          UnitSetup(def: currentDef(id), ownedTier: 2),
      ],
      bench: [
        for (final id in ids.skip(3))
          UnitSetup(def: currentDef(id), ownedTier: 2),
      ],
      miracles: MiracleId.values.toSet(),
    );
    return BattleSetup(
      mode: BattleMode.friendly,
      seed: 7,
      firstSide: Side.a,
      a: side(['bozkurt', 'tulpar', 'semruk', 'huma', 'merkut']),
      b: side(['alKarisi', 'tepegoz', 'sahmeran', 'yelbegen', 'abra']),
    );
  }

  var nextId = 1;
  ChatMessage msg(String name, String body) => ChatMessage(
    id: nextId++,
    playerId: 'p-$name',
    name: name,
    body: body,
    at: DateTime(2026, 12, 28, 16),
  );

  final key = GlobalKey();
  Future<BattleChat> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    bool spectate = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final chat = BattleChat('test');
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildKamTheme(),
          home: BattleScreen(
            setup: setup(),
            vsBot: false,
            pvp: spectate ? ReplayLink(const []) : null,
            spectate: spectate,
            sideNames: spectate
                ? const {Side.a: 'Aybars', Side.b: 'Tomris'}
                : null,
            debugChat: chat,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    return chat;
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    final box =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> leave(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  Finder pop(String text) => find.descendant(
    of: find.byType(BattleChatPops),
    matching: find.textContaining(text),
  );

  for (final e in const {
    'telefon': Size(390, 844),
    'kucuk': Size(320, 568),
    'fold': Size(829, 690),
  }.entries) {
    testWidgets('mesaj kenarda görünüp kaybolur: ${e.key}', (tester) async {
      final chat = await open(tester, size: e.value);
      expect(find.text('AYBARS OYNUYOR'), findsOneWidget);
      chat.receive(msg('Börte', 'Haydi Aybars, bastır!'));
      chat.receive(msg('Alp', 'O mucizeyi erken harcadın, Kut biriktirseydin'));
      chat.receive(msg('Umay Hatun', 'Tepegöz sağlam duruyor'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      // Alçak arenada iki mesaj sığar.
      expect(
        pop('Haydi Aybars'),
        e.key == 'kucuk' ? findsNothing : findsOneWidget,
      );
      expect(pop('Tepegöz sağlam'), findsOneWidget);
      await shot(tester, 'savas_${e.key}');
      // Yenisi gelince en eskisi çekilir.
      chat.receive(msg('Börte', 'Vur!'));
      await tester.pump();
      expect(pop('Haydi Aybars'), findsNothing);
      await tester.pump(BattleChatPops.hold);
      await tester.pump();
      expect(pop('Vur!'), findsNothing);
      expect(chat.messages.value, hasLength(4));
      await leave(tester);
    });
  }

  testWidgets('izleyicide günlük düğmesi sohbeti açar; engellenen görünmez', (
    tester,
  ) async {
    FriendService.blocked.value = const {'p-Kötü': 'Kötü'};
    final chat = await open(tester);
    for (var i = 0; i < 4; i++) {
      chat.receive(msg('Börte', 'Tezahürat $i'));
    }
    chat.receive(msg('Kötü', 'görünmemeli'));
    await tester.pump();
    expect(pop('görünmemeli'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.tap(find.byTooltip('Sohbet ve günlük'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('Tezahürat 0'), findsOneWidget);
    expect(find.textContaining('görünmemeli'), findsNothing);
    await shot(tester, 'sohbet');
    // Klavye açılınca yazı alanı üstünde kalır, arkadaki savaş taşmaz.
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pump();
    expect(
      tester.getRect(find.byType(TextField)).bottom,
      lessThanOrEqualTo(844 - 320),
    );
    await shot(tester, 'sohbet_klavye');
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.enterText(find.byType(TextField), 'Helal!');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump(const Duration(milliseconds: 100));
    // Sunucu yok: gönderilemedi denir, yazı silinmez.
    expect(find.text('Mesaj gönderilemedi.'), findsOneWidget);
    expect(find.text('Helal!'), findsOneWidget);
    await tester.tap(find.text('GÜNLÜK'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TextField), findsNothing);
    await leave(tester);
  });

  testWidgets('savaşan oyuncuda günlük açılır, sohbet yan sekmede', (
    tester,
  ) async {
    await open(tester, spectate: false);
    await tester.tap(find.byTooltip('Sohbet ve günlük'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('SOHBET'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TextField), findsOneWidget);
    await leave(tester);
  });

  test('hangi savaş izlenir', () {
    final now = DateTime.utc(2026, 12, 28, 13);
    Map<String, dynamic> row(String kind, {Map? meta, int agoSec = 20}) => {
      'kind': kind,
      'meta': meta,
      'starts_at': now.subtract(const Duration(minutes: 30)).toIso8601String(),
      'battle_moves': [
        {
          'created_at': now
              .subtract(Duration(seconds: agoSec))
              .toIso8601String(),
        },
      ],
    };
    bool live(Map<String, dynamic> r) => WatchBattle.isLive(r, now);
    expect(live(row('pvp')), isTrue);
    expect(live(row('dostluk')), isTrue);
    expect(live(row('hazirlik', meta: {'arena': {}})), isTrue);
    expect(live(row('hazirlik', meta: {'tour': {}})), isTrue);
    // Hazırlık maçı ve hikaye izlenmez; bırakılmış savaş da.
    expect(live(row('hazirlik')), isFalse);
    expect(live(row('hikaye')), isFalse);
    expect(live(row('pvp', agoSec: 600)), isFalse);
    // Hiç hamle yokken başlangıcına bakılır.
    expect(live(row('pvp')..['battle_moves'] = const []), isFalse);
  });
}
