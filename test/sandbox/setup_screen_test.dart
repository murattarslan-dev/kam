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

/// Takım seçimi: oyuncunun tarafında yalnız sahip olduğu kahramanlar var,
/// "Rastgele" de yalnız onlardan seçer. KAM_SHOTS=klasör verilirse ekran
/// görüntüleri oraya yazılır.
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
        'unlocked': ['bozkurt', 'tulpar', 'huma'],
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

  Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  for (final pvp in [PvpPick.none, PvpPick.friendly]) {
    testWidgets('rastgele yalnız sahip olunanlardan seçer (${pvp.name})', (
      tester,
    ) async {
      final practice = pvp == PvpPick.none;
      await open(tester, SetupScreen(practice: practice, pvp: pvp));
      expect(find.text('TEPEGÖZ'), findsNothing);
      await tester.tap(find.byTooltip('Rastgele takım'));
      await tester.pump();
      // Üç kahramanı olan oyuncunun takımı üç kişi olur; yedek mührü çıkmaz.
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Y'), findsNothing);
      if (practice) {
        expect(find.textContaining('3/5'), findsOneWidget);
        // Rakip bütün kahramanlardan kurulur.
        await tester.tap(find.textContaining('RAKİP  '));
        await tester.pump();
        await tester.tap(find.byTooltip('Rastgele takım'));
        await tester.pump();
        expect(find.textContaining('5/5'), findsOneWidget);
      }
      await shoot(tester, 'rastgele_${pvp.name}');
      await close(tester);
    });
  }

  for (final (name, size) in const [
    ('kucuk', Size(320, 568)),
    ('telefon', Size(390, 844)),
    ('tablet', Size(1280, 800)),
  ]) {
    testWidgets('bilgi simgesi pasif ve Tözleri açar ($name)', (tester) async {
      await open(tester, const SetupScreen(practice: true), size: size);
      final info = find.bySemanticsLabel(RegExp('^Bozkurt: pasif'));
      await shoot(tester, 'bilgi_${name}_kart');
      // Küçük telefonda kartın altı listenin görünen kısmının dışında kalır.
      await tester.ensureVisible(find.text('TULPAR'));
      await tester.pump();
      await tester.tap(find.text('TULPAR'));
      await tester.pump(const Duration(seconds: 1));
      // Kart dönmez: arkadaki özellikler görünmeden pencere açılır.
      await tester.tap(info);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Saldırı'), findsOneWidget); // yalnız Tulpar'ın arkası
      expect(find.textContaining('DİŞİNE KAN DEĞEN'), findsOneWidget);
      expect(find.textContaining('ULUMA'), findsOneWidget);
      expect(find.textContaining('BÖRÜ YÜREĞİ'), findsOneWidget);
      expect(
        find.textContaining('2.\u00a0kademede\u00a0açılır'),
        findsOneWidget,
      );
      expect(
        find.textContaining('3.\u00a0kademede\u00a0açılır'),
        findsOneWidget,
      );
      await shoot(tester, 'bilgi_${name}_pencere');
      await close(tester);
    });
  }

  testWidgets('tam gelişmiş kadroda Tözler açık görünür', (tester) async {
    await open(tester, const SetupScreen(pvp: PvpPick.friendly, maxed: true));
    // Sahip olunmayan kahraman da listede ve 3. kademede.
    await tester.tap(find.bySemanticsLabel(RegExp('^Tepegöz: pasif')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('· 3. kademe'), findsOneWidget);
    expect(find.textContaining('HARAÇ'), findsOneWidget);
    expect(find.textContaining('açılır'), findsNothing);
    await shoot(tester, 'bilgi_maxed');
    await close(tester);
  });
}
