import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/research/research_screen.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam_core/kam_core.dart' show storyChapterIds;
import 'package:kam_engine/kam_engine.dart';

/// Hayat Ağacı ekranı telefon, katlanabilir ve tablet boyutlarında taşmadan
/// çizilir; düğüm penceresinden araştırma sunucu kuralıyla yapılır.
/// KAM_SHOTS=klasör verilirse ekran görüntüleri oraya yazılır.
void main() {
  final shots = Platform.environment['KAM_SHOTS'];
  var t = DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) async => <String, dynamic>{},
        );
    await UiAssets.load();
    if (shots != null) {
      for (final (family, file) in const [
        ('Cinzel', 'assets/fonts/Cinzel.ttf'),
        ('NotoSans', 'assets/fonts/NotoSans.ttf'),
        ('NotoSansOldTurkic', 'assets/fonts/NotoSansOldTurkic.ttf'),
      ]) {
        final loader = FontLoader(family)..addFont(rootBundle.load(file));
        await loader.load();
      }
    }
  });

  Future<void> start({List<String> research = const ['kok_od', 'kok_yer']}) =>
      GameServer.instance.debugUseLocal(
        state: {
          'akce': 20000,
          'ore': {for (final e in HeroElement.values) e.name: 120},
          'story': {'done': storyChapterIds.length},
          'research': research,
        },
        clock: () => t,
      );

  Future<GlobalKey> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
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
          home: const ResearchScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    return key;
  }

  const sizes = {
    'kucuk_telefon': Size(320, 568),
    'telefon': Size(390, 844),
    'fold_dis': Size(344, 882),
    'fold_acik_yatay': Size(829, 690),
    'tablet_yatay': Size(1280, 800),
  };

  for (final z in sizes.entries) {
    testWidgets('ağaç ${z.key}', (tester) async {
      await start();
      final key = await pump(tester, z.value);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Od Kökü'), findsOneWidget);
      if (shots != null) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump();
        await _shoot(tester, key, '$shots/agac_${z.key}.png');
      }
    });
  }

  testWidgets('düğüm penceresinden araştırılır', (tester) async {
    await start();
    final key = await pump(tester, const Size(390, 844));
    await tester.tap(find.text('GÖVDE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Akçe Bereketi'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    if (shots != null) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await _shoot(tester, key, '$shots/agac_pencere.png');
    }
    await tester.tap(find.text('ARAŞTIR'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(GameServer.instance.data.research, contains('govde_akce'));
    expect(GameServer.instance.data.akce, lessThan(20000));
  });
}

Future<void> _shoot(WidgetTester tester, GlobalKey key, String path) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}
