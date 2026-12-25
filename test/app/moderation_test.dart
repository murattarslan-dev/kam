import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/sfx.dart';
import 'package:kam/app/chat/chat_service.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/moderation/moderation.dart';
import 'package:kam/app/moderation/moderation_screen.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Map<String, Object?> _sample() => {
  'reports': [
    {
      'id': 3,
      'reported': 'a',
      'name': 'KaraKam',
      'by_name': 'Aybike',
      'reason': 'kufur',
      'context': 'genel',
      'message_body': 'S***** git buradan',
      'created_at': '2026-12-25T07:00:00Z',
    },
    {
      'id': 2,
      'reported': 'b',
      'name': 'Çok Uzun Adlı Bir Bozkır Kamı',
      'by_name': 'Tarkan',
      'reason': 'uygunsuz_ad',
      'context': 'profil',
      'message_body': null,
      'created_at': '2026-12-25T06:00:00Z',
    },
    {
      'id': 1,
      'reported': 'a',
      'name': 'KaraKam',
      'by_name': 'Tarkan',
      'reason': 'taciz',
      'context': 'boy',
      'message_body': 'Seni bulurum',
      'created_at': '2026-12-25T05:00:00Z',
    },
  ],
  'mutes': [
    {'player_id': 'c', 'name': 'Susan', 'until': '2126-12-25T07:00:00Z'},
  ],
};

/// Sohbet denetimi (Murat 25 Ara). KAM_SHOTS=klasör verilirse ekran
/// görüntüsü yazar.
void main() {
  final shots = Platform.environment['KAM_SHOTS'];
  final mod = Moderation.instance;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
    await Sfx.instance.setEnabled(false);
    for (final (family, file) in const [
      ('Cinzel', 'assets/fonts/Cinzel.ttf'),
      ('NotoSans', 'assets/fonts/NotoSans.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(file))).load();
    }
  });
  setUp(() => GameServer.instance.debugUseLocal());
  tearDown(() {
    mod.apply(const {}, moderator: false);
    GameServer.instance.reset();
  });

  test('şikâyetler oyuncu başına toplanır, en yenisi başta', () {
    mod.apply(_sample(), moderator: true);
    expect([for (final p in mod.reported) p.playerId], ['a', 'b']);
    expect([for (final r in mod.reported.first.reports) r.id], [3, 1]);
    expect(mod.openCount, 3);
    expect(isForever(mod.muted.single.until), isTrue);
  });

  test('susturulanın mesajı: bitiş zamanı sunucudan okunur', () {
    final r = ChatService.muted(
      const PostgrestException(
        message: 'sohbet: susturuldu',
        code: 'MU001',
        details: '2026-12-26T07:00:00Z',
      ),
    );
    expect(r, ChatSendResult.muted);
    expect(ChatService.mutedUntil!.toUtc(), DateTime.utc(2026, 12, 26, 7));
  });

  Future<GlobalKey> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildKamTheme(),
          locale: const Locale('tr'),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          home: home,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    return key;
  }

  Future<void> shoot(WidgetTester tester, GlobalKey key, String name) async {
    if (shots == null) return;
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump(const Duration(milliseconds: 100));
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

  testWidgets('düğme yalnız denetçide, sayıyla görünür', (tester) async {
    await pump(
      tester,
      Scaffold(appBar: AppBar(actions: const [ModerationButton()])),
    );
    expect(find.byType(InkResponse), findsNothing);
    expect(find.text('3'), findsNothing);
    mod.apply(_sample(), moderator: true);
    await tester.pump();
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('ekran: şikâyetler, süre seçimi, susturulanlar', (tester) async {
    mod.apply(_sample(), moderator: true);
    final key = await pump(tester, const ModerationScreen());
    expect(find.text('"S***** git buradan"'), findsOneWidget);
    expect(find.text('2 şikâyet'), findsOneWidget);
    await shoot(tester, key, 'sikayetler');

    await tester.tap(find.text('SUSTUR').first);
    await tester.pump(const Duration(milliseconds: 500));
    for (final l in MuteLength.values) {
      expect(find.text(l.label), findsWidgets);
    }
    await shoot(tester, key, 'sustur');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
