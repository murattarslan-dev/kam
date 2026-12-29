import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/events/boss_screen.dart';
import 'package:kam/app/events/events_screen.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/l10n/tx.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam_core/kam_core.dart';

/// Erlik'in Kapısı ekranı her boyutta taşmadan çizilir; görev ödülü ve
/// dükkân çalışır. KAM_SHOTS=klasör ekran görüntüsü yazar.
void main() {
  final shots = Platform.environment['KAM_SHOTS'];
  final now = DateTime.utc(2027, 1, 25, 12).millisecondsSinceEpoch;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) => Completer<Object?>().future,
        );
    await UiAssets.load();
    for (final (family, file) in const [
      ('Cinzel', 'assets/fonts/Cinzel.ttf'),
      ('NotoSans', 'assets/fonts/NotoSans.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(file))).load();
    }
  });

  const board = BossBoard(
    gate: 562,
    players: 14,
    top: [
      BossRank('a', 'Alp Er Tunga', 9240, 1),
      BossRank('b', 'Gökbörü', 7105, 2),
      BossRank('ben', 'Kam', 4980, 3),
      BossRank('c', 'Bozkırın Çok Uzun Adlı Yolcusu', 4110, 4),
    ],
    me: BossRank('ben', 'Kam', 4980, 3),
  );

  for (final (name, size, lang, scale) in const [
    ('telefon', Size(390, 1150), 'tr', 1.0),
    ('kucuk', Size(320, 1250), 'en', 1.3),
    ('tablet', Size(1280, 1100), 'tr', 1.0),
  ]) {
    testWidgets('erlik\'in kapısı $name', (tester) async {
      setAppLanguage(lang);
      addTearDown(() => setAppLanguage('tr'));
      await tester.runAsync(
        () => GameServer.instance.debugUseLocal(
          clock: () => now,
          state: {
            'manualOpen': true,
            'unlocked': ['kambar', 'tulpar', 'huma', 'abra', 'dagHani'],
            'teams': {
              'boss': ['kambar', 'tulpar', 'huma', 'abra', 'dagHani'],
            },
            'event': {
              'id': erlikGate.id,
              'points': 4980,
              'best': 812,
              'badges': 220,
              'quarters': [1],
              'day': ShelfRules.dayOf(now),
              'done': {'boss': 3, 'battle': 1},
            },
          },
        ),
      );
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      Widget app(Widget home) => RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildKamTheme(),
          locale: Locale(lang),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: home,
        ),
      );
      Future<void> settle() async {
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(tester.takeException(), isNull);
      }

      Future<void> shot(String tab) async {
        if (shots == null) return;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 700)),
        );
        await settle();
        await tester.runAsync(() async {
          final o =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final b = await (await o.toImage(
            pixelRatio: 2,
          )).toByteData(format: ui.ImageByteFormat.png);
          File(
            '$shots/erlik_${name}_$tab.png',
          ).writeAsBytesSync(b!.buffer.asUint8List());
        });
      }

      Future<void> tapOn(Finder f) async {
        await tester.ensureVisible(f);
        await settle();
        await tester.tap(f);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await settle();
      }

      await tester.pumpWidget(app(EventsScreen(demo: [bossGateEvent])));
      await settle();
      await shot('0liste');

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(const BossGateScreen(demo: board)));
      await settle();
      await shot('1savas');

      final tr = lang == 'tr';
      await tapOn(find.text(tr ? 'GÖREV' : 'TASKS').last);
      await shot('2gorev');
      // Bitmiş tek görev: Erlik'le üç savaş.
      await tapOn(find.text(tr ? 'AL' : 'CLAIM').at(1));
      expect(GameServer.instance.data.event.badges, 230);
      await tapOn(find.text(tr ? 'DÜKKÂN' : 'SHOP').last);
      await shot('3dukkan');
      await tapOn(find.text('200'));
      expect(GameServer.instance.data.worn[LookKind.frame], 'frame_tamag');
      await tapOn(find.text(tr ? 'SIRA' : 'RANK').last);
      await shot('4sira');
      await tester.pumpWidget(const SizedBox());
    });
  }
}
