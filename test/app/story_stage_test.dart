import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/story/chapter_script.dart';
import 'package:kam/app/story/story_player.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/app/widgets/kam_dialog.dart';

/// Konuşan karakterler diyalog kutusunun en fazla üçte biri genişliktedir ve
/// birbirini örtmez (Murat 22 Ara: Aybüke kamın arkasında kalıyordu).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final shots = Platform.environment['KAM_SHOTS'];

  // Testte ses eklentisi yok: çağrılar yanıtsız bekler, hata düşürmez.
  setUp(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) => Completer<Object?>().future,
        ),
  );

  for (final (chapter, right, size) in const [
    ('b1_2', 'aybuke', Size(320, 568)),
    ('b1_2', 'aybuke', Size(390, 844)),
    ('b1_2', 'aybuke', Size(820, 1180)),
    ('b1_1', 'arcura', Size(390, 844)),
    ('b2_9', 'alkarisi', Size(390, 844)),
  ]) {
    testWidgets('$chapter $right $size', (tester) async {
      final script = ChapterScript.parse(
        File('assets/story/$chapter.yaml').readAsStringSync(),
      );
      await tester.runAsync(() async {
        await UiAssets.load();
        for (final (f, file) in const [
          ('Cinzel', 'assets/fonts/Cinzel.ttf'),
          ('NotoSans', 'assets/fonts/NotoSans.ttf'),
        ]) {
          await (FontLoader(f)..addFont(rootBundle.load(file))).load();
        }
      });
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            locale: const Locale('tr'),
            supportedLocales: L.supportedLocales,
            localizationsDelegates: L.localizationsDelegates,
            home: StoryPlayer(script: script),
          ),
        ),
      );

      Finder side(bool left) => find.byKey(ValueKey('side-$left'));
      final target = script.cast.entries
          .where((e) => e.key == right)
          .map((e) => e.value.name.of('tr'))
          .firstOrNull;
      expect(target, isNotNull, reason: script.cast.keys.join(','));
      bool ready() =>
          side(true).evaluate().isNotEmpty &&
          side(false).evaluate().isNotEmpty &&
          find
              .descendant(
                of: find.byType(KamNamePlate),
                matching: find.text(target!),
              )
              .evaluate()
              .isNotEmpty;
      for (var i = 0; i < 300 && !ready(); i++) {
        await tester.tapAt(Offset(size.width / 2, size.height * 0.4));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(ready(), isTrue);
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate().toList()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));

      final box = tester.getRect(find.byType(KamDialogBox));
      final l = tester.getRect(side(true));
      final r = tester.getRect(side(false));
      for (final f in [l, r]) {
        expect(f.width, lessThanOrEqualTo(box.width / 3 + 0.01));
        expect(f.height, greaterThan(40));
        // Kutunun üstünde görünür.
        expect(f.top, lessThan(box.top - 40));
      }
      expect(l.overlaps(r), isFalse);

      if (shots != null) {
        await tester.runAsync(() async {
          final b =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 2);
          final data = await img.toByteData(format: ui.ImageByteFormat.png);
          File(
            '$shots/${chapter}_${right}_${size.width.toInt()}.png',
          ).writeAsBytesSync(data!.buffer.asUint8List());
        });
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 13));
    });
  }
}
