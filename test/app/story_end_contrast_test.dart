import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/story/chapter_script.dart';
import 'package:kam/app/story/story_player.dart';
import 'package:kam/app/story/story_progress.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/app/widgets/kam_widgets.dart';
import 'package:kam_core/kam_core.dart';

/// Bölüm sonu yazıları her bölümün son sahnesinin görseli üzerinde okunur
/// (testçi, 28 Ara: Önsöz 3'te karlı zeminde okunmuyordu). Kontrast çizilen
/// ekrandan ölçülür. KAM_SHOTS=klasör verilirse ekran görüntülerini yazar.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final shots = Platform.environment['KAM_SHOTS'];
  const dpr = 2.0;
  const size = Size(390, 844);

  setUpAll(() async {
    // Testte ses eklentisi yok: çağrılar yanıtsız bekler, hata düşürmez.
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

  // Aynı görselle biten bölümler bir kez ölçülür.
  final ends = <String, String>{};
  for (final f
      in Directory('assets/story').listSync().whereType<File>().toList()
        ..sort((a, b) => a.path.compareTo(b.path))) {
    if (!f.path.endsWith('.yaml')) continue;
    final script = ChapterScript.parse(f.readAsStringSync());
    final bg = script.scenes.last.backgrounds.where(
      (b) => File(b).existsSync(),
    );
    if (bg.isNotEmpty) ends.putIfAbsent(bg.first, () => script.id);
  }

  for (final MapEntry(key: bg, value: id) in ends.entries) {
    for (final failed in [false, if (id == 'p3') true]) {
      testWidgets('bölüm sonu okunur: $id${failed ? ' kaydedilemedi' : ''}', (
        tester,
      ) async {
        tester.view
          ..physicalSize = size * dpr
          ..devicePixelRatio = dpr;
        addTearDown(tester.view.reset);
        await GameServer.instance.debugUseLocal(state: {});
        final key = GlobalKey();
        final script = ChapterScript.parse(
          'id: $id\ncast: {}\nscenes:\n  - id: son\n'
          '    bg: ${bg.split('/').last}\n'
          '    lines:\n      - {tr: Bitti., en: Done.}\n',
        );
        final chapter = storyChapterIds.indexOf('b1_9');
        await GameServer.instance.debugUseLocal(
          state: {
            'story': {'done': chapter, 'loot': chapter},
          },
        );
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildKamTheme(),
              locale: const Locale('tr'),
              supportedLocales: L.supportedLocales,
              localizationsDelegates: L.localizationsDelegates,
              home: StoryPlayer(
                script: script,
                hasNext: true,
                onFinished: () async => failed
                    ? (ok: false, reward: null)
                    : await StoryProgress.instance.finishChapter(chapter),
              ),
            ),
          ),
        );
        final title = find.text('Bölüm tamamlandı');
        for (var i = 0; i < 6 && title.evaluate().isEmpty; i++) {
          await tester.tapAt(const Offset(195, 200));
          await tester.pump(const Duration(seconds: 1));
        }
        expect(title, findsOneWidget);
        await tester.runAsync(() async {
          for (final e in find.byType(Image).evaluate().toList()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        await tester.pump(const Duration(seconds: 1));

        final box =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        late ByteData px;
        late int width;
        await tester.runAsync(() async {
          final image = await box.toImage(pixelRatio: dpr);
          width = image.width;
          px = (await image.toByteData())!;
          if (shots != null) {
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$shots/$id${failed ? '_hata' : ''}.png')
              ..createSync(recursive: true)
              ..writeAsBytesSync(png!.buffer.asUint8List());
          }
        });

        final inButton = find.descendant(
          of: find.byType(KamButton),
          matching: find.byType(Text),
        );
        final texts = find.descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Text),
        );
        final skip = inButton.evaluate().toSet();
        var count = 0;
        for (final e in texts.evaluate()) {
          if (skip.contains(e)) continue;
          final text = e.widget as Text;
          final r = tester.getRect(find.byWidget(text));
          final lum = <double>[
            for (var y = (r.top * dpr).ceil(); y < r.bottom * dpr - 1; y += 2)
              for (var x = (r.left * dpr).ceil(); x < r.right * dpr - 1; x++)
                Color.fromARGB(
                  255,
                  px.getUint8((y * width + x) * 4),
                  px.getUint8((y * width + x) * 4 + 1),
                  px.getUint8((y * width + x) * 4 + 2),
                ).computeLuminance(),
          ]..sort();
          // Yazılar açık renk. Zemin, yazı satırının açık üçte ikisinin
          // sınırı; yazı, tanımlı rengi.
          final back = lum[lum.length * 2 ~/ 3];
          final ink = text.style!.color!.computeLuminance();
          final c = (math.max(ink, back) + 0.05) / (math.min(ink, back) + 0.05);
          if (shots != null) {
            // ignore: avoid_print
            print('$id "${text.data}" ${c.toStringAsFixed(1)}');
          }
          expect(c, greaterThan(4.5), reason: '$id: "${text.data}"');
          count++;
        }
        expect(count, greaterThan(1));
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      });
    }
  }
}
