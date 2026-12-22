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
import 'package:kam/app/worlds/worlds_screen.dart';
import 'package:kam_core/kam_core.dart';

/// Üç Dünya ekranı telefon ve tablette taşmadan çizilir; "Hızlı git"
/// atlanan bölümlerin ganimetini gösterir. KAM_SHOTS=klasör verilirse
/// ekran görüntüleri oraya yazılır.
void main() {
  final shots = Platform.environment['KAM_SHOTS'];
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Düğme sesi: test ortamında ses eklentisi yok.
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
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(file))).load();
    }
  });

  final now = DateTime.now().millisecondsSinceEpoch;
  Map<String, Object?> state() => {
    'unlocked': ['kambar', 'tulpar', 'huma', 'abra', 'dagHani'],
    'story': {'done': storyChapterIds.length, 'loot': storyChapterIds.length},
    'teams': {
      'world_tamag': ['kambar'],
      'world_bozkir': ['dagHani', 'tulpar', 'kambar', 'huma', 'abra'],
    },
    'worlds': {
      'week': WorldRules.weekOf(now),
      'floors': {'tamag': 9, 'ucmag': 2},
      'best': {'tamag': 9, 'ucmag': 14},
    },
  };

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
      final img = await b.toImage();
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  }

  for (final (name, size) in const [
    ('kucuk', Size(320, 568)),
    ('telefon', Size(390, 1000)),
    ('tablet', Size(1280, 800)),
  ]) {
    for (final w in World.values) {
      testWidgets('${w.name} $name taşmadan çizilir', (tester) async {
        await GameServer.instance.debugUseLocal(state: state());
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('shot'),
            child: MaterialApp(
              theme: buildKamTheme(),
              locale: const Locale('tr'),
              localizationsDelegates: L.localizationsDelegates,
              supportedLocales: L.supportedLocales,
              home: WorldsScreen(initial: w),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await shoot(tester, '${w.name}_$name');
        expect(tester.takeException(), isNull);
        if (w == World.ucmag && name == 'telefon') {
          final b = find.textContaining(
            RegExp('H[Iı]ZL[Iı] G[İi]T', caseSensitive: false),
          );
          await tester.ensureVisible(b);
          await tester.tap(b);
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(milliseconds: 500));
          await shoot(tester, 'hizli_git');
          expect(GameServer.instance.data.worldFloor(w, now), 15);
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
