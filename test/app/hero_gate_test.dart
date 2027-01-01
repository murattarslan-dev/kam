import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/heroes/hero_catalog.dart';
import 'package:kam/app/heroes/hero_progress.dart';
import 'package:kam/app/heroes/heroes_screen.dart';
import 'package:kam/app/heroes/star_path.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/app/widgets/notice_badge.dart';

/// Hikaye şartı ve siluet (Murat 24 Ara). SHOTS klasörü verilirse ekran
/// görüntüsü de yazar.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await UiAssets.load();
    for (final (family, file) in const [
      ('Cinzel', 'assets/fonts/Cinzel.ttf'),
      ('NotoSans', 'assets/fonts/NotoSans.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(file))).load();
    }
  });
  final shots = Platform.environment['SHOTS'];

  Future<void> open(WidgetTester tester, Widget body) async {
    tester.view
      ..physicalSize = const Size(780, 1688)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildKamTheme(),
          locale: const Locale('tr'),
          supportedLocales: L.supportedLocales,
          localizationsDelegates: L.localizationsDelegates,
          home: Scaffold(backgroundColor: KamColors.leatherDeep, body: body),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump();
    final box =
        tester.renderObject(find.byKey(const ValueKey('shot')))
            as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('yan hikayesi açılmamış kahraman siluet durur', (tester) async {
    await GameServer.instance.debugUseLocal(
      state: {
        'story': {'done': 9, 'loot': 9},
        'unlocked': ['dagHani', 'tulpar', 'arcura', 'kambar'],
        'shards': {'tepegoz': 10, 'bayanay': 4},
      },
    );
    await open(tester, const HeroesTab());
    expect(find.text('?'), findsWidgets);
    expect(find.text('TEPEGÖZ'), findsNothing);
    expect(find.text('10/10 parça'), findsOneWidget);
    expect(find.text('4/10 parça'), findsOneWidget);
    await shot(tester, 'liste');
    await tester.tap(find.text('10/10 parça'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('yan hikayesi açılınca'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('sıralama güce göre başlar, son seçim saklanır', (tester) async {
    Future<void> serve([Map<String, Object?> settings = const {}]) =>
        GameServer.instance.debugUseLocal(
          state: {
            'story': {'done': 40, 'loot': 40},
            'unlocked': [for (final h in heroCatalog) h.id],
            'xp': {'kambar': 100000},
            'settings': settings,
          },
        );
    List<int> powers() => [
      for (final t in tester.widgetList<Text>(
        find.textContaining(RegExp(r'^Güç [\d.]+$')),
      ))
        int.parse(t.data!.replaceAll(RegExp(r'\D'), '')),
    ];

    await serve();
    await open(tester, const HeroesTab());
    final shown = powers();
    expect(shown.length, greaterThan(5));
    expect(shown, [...shown]..sort((a, b) => b.compareTo(a)));
    expect(shown.toSet().length, greaterThan(1));

    await tester.tap(find.textContaining('Sırala: '));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Seviye').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Sırala: Seviye'), findsOneWidget);
    final saved = GameServer.instance.data.toJson()['settings'] as Map;
    expect(saved['heroSort'], 'level');

    // Oyun kapanıp açılınca: veri yeniden sunucudan okunur.
    await tester.pumpWidget(const SizedBox());
    await serve(Map<String, Object?>.from(saved));
    await open(tester, const HeroesTab());
    expect(find.text('Sırala: Seviye'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('hazır kahraman listede rozetli, detayda oyuncu açar', (
    tester,
  ) async {
    await GameServer.instance.debugUseLocal(
      state: {
        'manualOpen': true,
        'story': {'done': 5, 'loot': 5},
        'unlocked': ['dagHani', 'tulpar'],
        'shards': {'arcura': 12},
      },
    );
    await open(tester, const HeroesTab());
    expect(find.text('Açılmaya hazır'), findsOneWidget);
    expect(find.byType(NoticeBadge), findsOneWidget);
    await shot(tester, 'hazir_liste');

    await open(tester, const Center(child: StarPath(heroId: 'arcura')));
    await shot(tester, 'hazir_detay');
    await tester.tap(find.text('KAHRAMANI AÇ'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(HeroProgress.owns('arcura'), isTrue);
    expect(HeroProgress.readyCount, 0);
    expect(GameServer.instance.data.shardsOf('arcura'), 2);
    expect(find.textContaining('açıldı!'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('kademe şartlarında yan hikaye bölümü yazar', (tester) async {
    await GameServer.instance.debugUseLocal(
      state: {
        'story': {'done': 4, 'loot': 4},
        'unlocked': ['dagHani'],
        'stars': {'dagHani': 5},
      },
    );
    await open(tester, const Center(child: StarPath(heroId: 'dagHani')));
    expect(find.text('Yan hikaye: 2. bölüm'), findsOneWidget);
    await shot(tester, 'kademe');
    await open(tester, const Center(child: StarPath(heroId: 'arcura')));
    expect(find.text('Hikaye: 1.1 bitince'), findsOneWidget);
  });

  test('katalogda her kahramanın siluet görseli var', () {
    for (final h in heroCatalog) {
      expect(h.art(1), isNotNull, reason: h.id);
    }
  });
}
