import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/story/story_map.dart';
import 'package:kam/app/story/story_map_data.dart';
import 'package:kam/app/story/story_player.dart';
import 'package:kam/app/story/story_progress.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam_core/kam_core.dart' show storyChapterIds;

/// Yan hikaye pinleri ve oynanışı (Murat 24 Ara). SHOTS klasörü verilirse
/// ekran görüntüsü de yazar.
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
  // Testte ses eklentisi yok: çağrılar yanıtsız bekler, hata düşürmez.
  setUp(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) => Completer<Object?>().future,
        ),
  );
  final shots = Platform.environment['SHOTS'];

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      final b = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot')),
      );
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> openMap(
    WidgetTester tester,
    String afterChapter, {
    Map<String, int> side = const {},
  }) async {
    final n = storyChapterIds.indexOf(afterChapter) + 1;
    await GameServer.instance.debugUseLocal(
      state: {
        'story': {'done': n, 'loot': n, 'lootV': 2, 'side': side},
      },
    );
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
          home: const Scaffold(body: StoryMap()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Set<String> pins() => {
    for (final s in sideStories)
      if (StoryProgress.instance.sidePin(s) != null) s.id,
  };

  testWidgets('pinler koşula göre çıkar ve kaybolur', (tester) async {
    await openMap(tester, 'b1_4');
    expect(pins(), {'itbarak', 'dagHani', 'tulpar', 'kambar'});
    expect(find.bySemanticsLabel('Tulpar yan hikayesi'), findsWidgets);
    await shot(tester, 'harita');
    await openMap(tester, 'b1_4', side: {'tulpar': 1, 'itbarak': 1});
    expect(pins(), {'dagHani', 'arcura', 'kambar'});
    await openMap(tester, 'b3_2', side: {'tulpar': 1});
    expect(pins(), {
      'itbarak',
      'dagHani',
      'arcura',
      'abra',
      'kambar',
      'huma',
      'sahmeran',
      'alKarisi',
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Tamag ve Ergenekon sürerken pinler kilitli durur', (
    tester,
  ) async {
    Set<String> locked() => {
      for (final s in sideStories)
        if (StoryProgress.instance.sideLocked(s)) s.id,
    };
    const tamag = {'dagHani', 'tulpar', 'kambar'};
    await openMap(tester, 'b1_6', side: {'itbarak': 1});
    expect(pins(), tamag);
    expect(locked(), tamag);
    await openMap(tester, 'b1_9', side: {'itbarak': 1});
    expect(pins(), tamag);
    expect(locked(), tamag);
    await shot(tester, 'kilitli');
    // Kilitli pin için kenar oku yok: her pin haritada bir kez.
    final pin = find.bySemanticsLabel('Tulpar yan hikayesi, kilitli');
    expect(pin, findsOneWidget);
    expect(find.bySemanticsLabel('Tulpar yan hikayesi'), findsNothing);
    tester
        .widget<GestureDetector>(
          find.descendant(of: pin, matching: find.byType(GestureDetector)),
        )
        .onTap!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text("Tamag'dan dönünce"), findsOneWidget);
    expect(find.text('OYNA'), findsNothing);
    await shot(tester, 'kilitli_yazi');

    await openMap(tester, 'b1_10', side: {'itbarak': 1});
    expect(locked(), isEmpty);
    expect(pins(), containsAll(tamag));

    // 2.7'nin sonunda delikanlı koşar; Şahmeran'ın bölümünde o yoktur.
    await openMap(tester, 'b2_7', side: {'itbarak': 1});
    expect(locked(), {...tamag, 'huma'});
    expect(pins(), {...tamag, 'huma', 'sahmeran'});
    expect(
      sideLockNote(StoryProgress.instance.current),
      "Kutlu Dağ'dan dönünce",
    );

    await openMap(tester, 'b3_8', side: {'tulpar': 1});
    expect(locked(), {
      'itbarak',
      'dagHani',
      'arcura',
      'abra',
      'kambar',
      'huma',
      'sahmeran',
      'alKarisi',
    });
    expect(
      sideLockNote(StoryProgress.instance.current),
      "Ergenekon'dan çıkınca",
    );
    expect(pins(), isNot(contains('bozkurt')));
    await openMap(tester, 'b3_9', side: {'tulpar': 1});
    expect(locked(), isEmpty);
    // Bozkurt'un pini Ergenekon'dan çıkınca belirir.
    expect(pins(), contains('bozkurt'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  });

  testWidgets('bölüm oynanır, 3 parça verir, pin kalkar', (tester) async {
    await openMap(tester, 'b1_4');
    final dag = sideStories.firstWhere((s) => s.id == 'dagHani');
    final context = tester.element(find.byType(StoryMap));
    showSideStorySheet(context, dag);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Sınır taşı · 1/3. bölüm'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await shot(tester, 'kart');
    await tester.tap(find.text('OYNA'));
    for (
      var i = 0;
      i < 20 && find.byType(StoryPlayer).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(StoryPlayer), findsOneWidget);
    final l = lookupL(const Locale('tr'));
    var guard = 0;
    while (find.text(l.chapterComplete).evaluate().isEmpty) {
      expect(guard++, lessThan(200), reason: _visible(tester));
      if (guard == 6) await shot(tester, 'sahne');
      if (find.byType(BattleScreen).evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 800));
        await shot(tester, 'savas');
        tester.state<NavigatorState>(find.byType(Navigator).first).pop(true);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        continue;
      }
      // Dağ iyesi kilitli; kalan yerleri önerilen takım doldurur.
      final fight = find.text('SAVAŞA BAŞLA');
      if (fight.evaluate().isNotEmpty) {
        await tester.tap(fight);
      } else {
        await tester.tapAt(const Offset(195, 340));
      }
      // Savaş odası ve dosyalar gerçek zamanda açılır.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await shot(tester, 'ganimet');
    expect(GameServer.instance.data.sideDone('dagHani'), 1);
    expect(GameServer.instance.data.shardsOf('dagHani'), 3);
    expect(pins(), isNot(contains('dagHani')));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  });
}

String _visible(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(find.byType(Text))) ?t.data,
].join(' | ');
