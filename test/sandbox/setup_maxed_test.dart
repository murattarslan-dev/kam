import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/setup_screen.dart';
import 'package:kam_core/kam_core.dart';

/// Tam gelişmiş kadro seçimi (dostluk daveti ve hazırlık maçı).
/// KAM_SHOTS=klasör verilirse ekran görüntüsü yazar.
void main() {
  final shots = Platform.environment['KAM_SHOTS'];
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) async => <String, Object?>{},
        );
    await UiAssets.load();
    if (shots == null) return;
    for (final (family, file) in const [
      ('Cinzel', 'assets/fonts/Cinzel.ttf'),
      ('NotoSans', 'assets/fonts/NotoSans.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(file))).load();
    }
  });

  Future<void> shoot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump();
    await tester.runAsync(() async {
      final b = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot')),
      );
      final img = await b.toImage(pixelRatio: 2);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  }

  Future<void> open(
    WidgetTester tester,
    Widget screen, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    GameServer.instance.debugSetData(
      PlayerData.fromJson({
        'unlocked': ['bozkurt'],
      }),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildKamTheme(),
          locale: const Locale('tr'),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          home: screen,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  for (final size in const [Size(360, 640), Size(390, 844), Size(844, 390)]) {
    testWidgets('dostluk daveti: kadro seçimi $size', (tester) async {
      final seen = <bool>[];
      await open(
        tester,
        SetupScreen(pvp: PvpPick.friendly, onMaxed: seen.add),
        size: size,
      );
      expect(find.text('BOZKURT'), findsWidgets);
      expect(find.text('TULPAR'), findsNothing);
      await tester.tap(find.text('TAM GELİŞMİŞ'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(seen, [true]);
      expect(find.text('Sv 50 · III'), findsWidgets);
      expect(tester.takeException(), isNull);
      await shoot(tester, 'dostluk_${size.width.toInt()}');
      await tester.tap(find.text('KENDİ KADROM'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(seen, [true, false]);
      expect(find.text('Sv 50 · III'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('hazırlık maçı: kadro seçimi $size', (tester) async {
      await open(tester, const SetupScreen(practice: true), size: size);
      await tester.tap(find.text('TAM GELİŞMİŞ'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('50'), findsOneWidget); // rakip seviye
      expect(tester.takeException(), isNull);
      await shoot(tester, 'hazirlik_${size.width.toInt()}');
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('kabul eden kadroyu değiştiremez, son takımı seçili gelir', (
    tester,
  ) async {
    await open(
      tester,
      const SetupScreen(
        pvp: PvpPick.friendly,
        maxed: true,
        initial: ['tulpar', 'abra'],
      ),
    );
    expect(find.text('KENDİ KADROM'), findsNothing);
    expect(find.text('Sv 50 · III'), findsWidgets);
    expect(find.text('1'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });
}
