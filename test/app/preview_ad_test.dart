import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/ads/ads.dart';
import 'package:kam/app/ads/preview_ad.dart';
import 'package:kam/app/audio/music.dart';
import 'package:kam/app/audio/sfx.dart';
import 'package:kam/app/economy/crystal_store.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/l10n/tx.dart';
import 'package:kam/app/screens/crystal_shop.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/story/chapter_script.dart';
import 'package:kam/app/story/story_player.dart';
import 'package:kam/app/story/story_progress.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/app/widgets/kam_widgets.dart';
import 'package:kam_core/kam_core.dart';

final _chapter = storyChapterIds.indexOf('b1_9');

/// Yer tutucu reklam uçtan uca: bölüm biter, reklam izlenir, ganimet bir kez
/// ikiye katlanır (yerel kurallarla).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final shots = Platform.environment['KAM_SHOTS'];
  final key = GlobalKey();

  // Testte ses eklentisi yok.
  setUpAll(() {
    runZonedGuarded(() {
      Music.instance.playMenu();
      Sfx.instance.play(SfxSound.akce);
    }, (_, _) {});
  });

  Future<void> load(WidgetTester tester, Size size) async {
    await tester.runAsync(() async {
      await UiAssets.load();
      for (final (f, file) in const [
        ('Cinzel', 'assets/fonts/Cinzel.ttf'),
        ('NotoSans', 'assets/fonts/NotoSans.ttf'),
      ]) {
        await (FontLoader(f)..addFont(rootBundle.load(file))).load();
      }
      // En kalabalık ganimet: b1_9 (akçe, altı cevher, parça).
      await GameServer.instance.debugUseLocal(
        state: {
          'story': {'done': _chapter, 'loot': _chapter},
        },
      );
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() => setAppLanguage('tr'));
    Ads.instance.debugReset();
    await Ads.instance.start(backend: PreviewAds());
    addTearDown(Ads.instance.debugReset);
  }

  Widget app(String lang, double scale, Widget home) => MaterialApp(
    locale: Locale(lang),
    localizationsDelegates: L.localizationsDelegates,
    supportedLocales: L.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: RepaintBoundary(key: key, child: child),
    ),
    home: home,
  );

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.runAsync(() async {
      final o =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final b = await (await o.toImage(
        pixelRatio: 2,
      )).toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(b!.buffer.asUint8List());
    });
  }

  for (final (lang, size, scale) in const [
    ('tr', Size(390, 760), 1.0),
    ('en', Size(320, 568), 1.3),
    ('tr', Size(760, 390), 1.0),
  ]) {
    testWidgets('bölüm ödülü reklamla bir kez katlanır · $lang $size', (
      tester,
    ) async {
      await load(tester, size);
      setAppLanguage(lang);
      final script = ChapterScript.parse(
        'id: b1_9\ncast: {}\nscenes:\n  - id: son\n    lines:\n'
        '      - {tr: Bitti., en: Done.}\n',
      );
      final progress = StoryProgress.instance;
      await tester.pumpWidget(
        app(
          lang,
          scale,
          StoryPlayer(
            script: script,
            hasNext: true,
            onFinished: () => progress.finishChapter(_chapter),
            onDouble: () => progress.doubleChapter(_chapter),
          ),
        ),
      );
      for (var i = 0; i < 6 && progress.done == _chapter; i++) {
        await tester.tapAt(Offset(size.width / 2, size.height * 0.6));
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pump(const Duration(seconds: 1));
      final button = find.widgetWithIcon(KamButton, Icons.ondemand_video);
      expect(button, findsOneWidget);
      expect(tester.takeException(), isNull);
      await shot(tester, 'bolum_${lang}_${size.width.toInt()}');
      final before = GameServer.instance.data.akce;

      // Yarıda kapatınca ödül yok.
      await tester.ensureVisible(button);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(find.byType(PreviewAdScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await shot(tester, 'reklam_${lang}_${size.width.toInt()}');
      await tester.tap(
        find.descendant(
          of: find.byType(PreviewAdScreen),
          matching: find.byType(KamCloseButton),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(GameServer.instance.data.akce, before);
      expect(button, findsOneWidget);

      // Sonuna kadar izlenince ganimet bir kez daha gelir.
      await tester.pump(const Duration(seconds: 3));
      await tester.ensureVisible(button);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(PreviewAdScreen.length);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await shot(tester, 'reklamsonu_${lang}_${size.width.toInt()}');
      await tester.tap(
        find.descendant(
          of: find.byType(PreviewAdScreen),
          matching: find.byType(KamButton),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(GameServer.instance.data.akce, before + EconomyRules.chapterAkce);
      expect(button, findsNothing);
      expect(find.textContaining('×2'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await shot(tester, 'katlandi_${lang}_${size.width.toInt()}');
    });
  }

  testWidgets('önizlemede satın alma düğmesi satışın kapalı olduğunu söyler', (
    tester,
  ) async {
    await load(tester, const Size(390, 760));
    CrystalStore.instance.debugSetOffers([
      for (final p in crystalPacks) CrystalOffer(p, '₺49,99', preview: true),
    ]);
    addTearDown(CrystalStore.instance.debugReset);
    await tester.pumpWidget(
      app('tr', 1, const Scaffold(body: CrystalShopView())),
    );
    await tester.pump();
    expect(find.textContaining('fiyatlar örnektir'), findsOneWidget);
    await tester.tap(find.text('₺49,99').first);
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Ödeme alınmadı'), findsOneWidget);
    expect(GameServer.instance.data.crystals, 0);
    expect(tester.takeException(), isNull);
    await shot(tester, 'satis');
  });
}
