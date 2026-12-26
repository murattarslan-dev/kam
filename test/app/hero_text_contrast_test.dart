import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/sfx.dart';
import 'package:kam/app/heroes/hero_catalog.dart';
import 'package:kam/app/heroes/heroes_screen.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/arena/arena_view.dart';
import 'package:kam/sandbox/arena/sprites.dart';
import 'package:kam/sandbox/battle_hud.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam/sandbox/heroes.dart';
import 'package:kam_engine/kam_engine.dart';

/// Kahraman kartındaki ad/seviye/can ve arenadaki kalan can zemininden
/// okunur (Murat 26 Ara: Gök çerçevesinin açık plakasında ve arenada
/// okunmuyordu). Kontrast çizilen ekrandan ölçülür. KAM_SHOTS=klasör
/// verilirse ekran görüntülerini yazar.
void main() {
  final shots = Platform.environment['KAM_SHOTS'];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Testte ses eklentisi yok: çağrılar yanıtsız bekler, hata düşürmez.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) => Completer<Object?>().future,
        );
    await UiAssets.load();
    await SpriteBank.init();
    await Sfx.instance.setEnabled(false);
    for (final (family, file) in const [
      ('Cinzel', 'assets/fonts/Cinzel.ttf'),
      ('NotoSans', 'assets/fonts/NotoSans.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(file))).load();
    }
  });

  const dpr = 3.0;
  final key = GlobalKey();

  Widget app(Widget home) => RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildKamTheme(),
      locale: const Locale('tr'),
      supportedLocales: L.supportedLocales,
      localizationsDelegates: L.localizationsDelegates,
      home: home,
    ),
  );

  void phone(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(390, 844) * dpr
      ..devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
  }

  /// Ekranı çizer; verilen yazıların en düşük kontrastını döndürür.
  Future<double> worst(WidgetTester tester, String name, Finder texts) async {
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump();
    final box =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    late ByteData px;
    late int width, height;
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: dpr);
      width = image.width;
      height = image.height;
      px = (await image.toByteData())!;
      if (shots != null) {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$shots/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      }
    });
    var low = double.infinity;
    var count = 0;
    for (var i = 0; i < texts.evaluate().length; i++) {
      final r = tester.getRect(texts.at(i));
      final top = (r.top * dpr).ceil(), bottom = (r.bottom * dpr).floor();
      if (top < 0 || bottom >= height) continue;
      final lum = <double>[
        for (var y = top; y < bottom; y++)
          for (
            var x = math.max(0, (r.left * dpr).ceil());
            x < math.min(width, (r.right * dpr).floor());
            x++
          )
            Color.fromARGB(
              255,
              px.getUint8((y * width + x) * 4),
              px.getUint8((y * width + x) * 4 + 1),
              px.getUint8((y * width + x) * 4 + 2),
            ).computeLuminance(),
      ]..sort();
      final style = tester.widget<Text>(texts.at(i)).style!;
      final light = style.color!.computeLuminance() > lum[lum.length ~/ 2];
      // Zemin: yazının tersi uçtaki üçte birin sınırı (kalın harf ortancayı
      // kaydırır). Yazı: gerçekte çizilen renk.
      final back = lum[light ? lum.length ~/ 3 : lum.length * 2 ~/ 3] + 0.05;
      final ink =
          lum[light ? (lum.length * 0.97).floor() : lum.length * 3 ~/ 100] +
          0.05;
      final c = light ? ink / back : back / ink;
      if (shots != null) {
        // ignore: avoid_print
        print(
          '$name "${tester.widget<Text>(texts.at(i)).data}" '
          '${c.toStringAsFixed(1)}',
        );
      }
      low = math.min(low, c);
      count++;
    }
    expect(count, greaterThan(0));
    return low;
  }

  for (final (team, label) in const [
    (Team.gok, 'GÖK'),
    (Team.yer, 'YER'),
    (Team.yeralti, 'YERALTI'),
  ]) {
    for (final sort in const ['Seviye', 'Can']) {
      testWidgets('kart yazıları okunur: ${team.name}, $sort', (tester) async {
        phone(tester);
        await GameServer.instance.debugUseLocal(
          state: {
            'story': {'done': 40, 'loot': 40},
            'unlocked': [for (final h in heroCatalog) h.id],
          },
        );
        await tester.pumpWidget(
          app(
            const Scaffold(
              backgroundColor: KamColors.leatherDeep,
              body: HeroesTab(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text(label));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.textContaining('Sırala').first);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.text(sort).last);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        final low = await worst(
          tester,
          'kahramanlar_${team.name}_$sort',
          find.descendant(
            of: find.byType(HeroFrameCard),
            matching: find.byType(Text),
          ),
        );
        expect(low, greaterThan(4.5));
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 6));
      });
    }
  }

  testWidgets('kilitli ve gizli kart yazıları okunur', (tester) async {
    phone(tester);
    await GameServer.instance.debugUseLocal(
      state: {
        'story': {'done': 40, 'loot': 40},
        'manualOpen': true,
        'unlocked': ['tulpar'],
        'shards': {
          for (final (i, h) in heroCatalog.indexed) h.id: i.isEven ? 4 : 12,
        },
      },
    );
    await tester.pumpWidget(
      app(
        const Scaffold(
          backgroundColor: KamColors.leatherDeep,
          body: HeroesTab(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('GÖK'));
    await tester.pump(const Duration(milliseconds: 300));
    final low = await worst(
      tester,
      'kilitli',
      find.descendant(
        of: find.byType(HeroFrameCard),
        matching: find.byType(Text),
      ),
    );
    expect(low, greaterThan(4.5));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('arenada kalan can okunur', (tester) async {
    phone(tester);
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
    await tester.pumpWidget(
      app(
        BattleScreen(
          setup: BattleSetup(
            mode: BattleMode.friendly,
            seed: 7,
            firstSide: Side.a,
            a: side(['bozkurt', 'tulpar', 'semruk', 'huma', 'merkut']),
            b: side(['alKarisi', 'tepegoz', 'sahmeran', 'yelbegen', 'abra']),
          ),
          vsBot: false,
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
    final low = await worst(
      tester,
      'arena',
      find.descendant(
        of: find.byType(ArenaView),
        matching: find.byWidgetPredicate(
          (w) => w is Text && RegExp(r'^[\d.]+$').hasMatch(w.data ?? ''),
        ),
      ),
    );
    expect(low, greaterThan(4.5));
    await tester.tap(find.text('KART'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      await worst(
        tester,
        'savas_kart',
        find.descendant(
          of: find.byType(HeroFrameCard),
          matching: find.byWidgetPredicate((w) => w is Text && w.data != '▼'),
        ),
      ),
      greaterThan(4.5),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
