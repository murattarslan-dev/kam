import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/story/chapter_script.dart';
import 'package:kam/app/story/story_map_data.dart';
import 'package:kam/app/story/story_player.dart';
import 'package:kam/app/ui_assets.dart';

/// Bölüm dosyaları ayrıştırılır ve Ö1 baştan sona (bağ dersi dahil)
/// oynanır; küçük ve büyük ekranda taşma olmamalı.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
  });

  test('tüm bölüm dosyaları ayrışır ve haritadaki bir bölüme ait', () {
    final ids = storyChapters.map((c) => c.id).toSet();
    final files = Directory(
      'assets/story',
    ).listSync().whereType<File>().where((f) => f.path.endsWith('.yaml'));
    expect(files, isNotEmpty);
    for (final f in files) {
      final s = ChapterScript.parse(f.readAsStringSync());
      expect(ids, contains(s.id), reason: f.path);
      expect(s.scenes, isNotEmpty);
    }
  });

  for (final size in const [Size(320, 568), Size(430, 932)]) {
    for (final locale in const [Locale('tr'), Locale('en')]) {
      testWidgets('Ö1 baştan sona $size $locale', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final script = ChapterScript.parse(
          File('assets/story/p1.yaml').readAsStringSync(),
        );
        bool? result;
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: L.supportedLocales,
            localizationsDelegates: L.localizationsDelegates,
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async =>
                    result = await StoryPlayer.open(context, script),
                child: const Text('aç'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('aç'));
        await tester.pump(const Duration(milliseconds: 700));

        final l = locale.languageCode == 'en'
            ? lookupL(const Locale('en'))
            : lookupL(const Locale('tr'));
        var guard = 0;
        while (find.text(l.chapterComplete).evaluate().isEmpty) {
          expect(guard++, lessThan(200));
          if (find.text(l.bondStep1).evaluate().isNotEmpty) {
            await tester.tapAt(
              tester.getCenter(find.byKey(const ValueKey('bond-target'))),
            );
            await tester.pump(const Duration(milliseconds: 300));
            // Erime: parmağı avuçta tut.
            final g = await tester.startGesture(
              tester.getCenter(find.byKey(const ValueKey('bond-target'))),
            );
            for (var i = 0; i < 30; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
            await g.up();
            await tester.pump(const Duration(milliseconds: 300));
            expect(find.text(l.bondStep3), findsOneWidget);
            await tester.dragFrom(
              tester.getCenter(find.byKey(const ValueKey('bond-target'))),
              const Offset(0, -120),
            );
            for (var i = 0; i < 16; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
            expect(find.text(l.bondStep4), findsOneWidget);
            // Yanlış ad, sonra doğru ad.
            await tester.tap(find.text('𐰃𐱃'));
            await tester.pump(const Duration(milliseconds: 300));
            expect(find.text(l.bondWrong), findsOneWidget);
            await tester.tap(find.text('𐰋𐰇𐰼𐰇'));
            await tester.pump(const Duration(milliseconds: 300));
            expect(find.text(l.bondDone), findsOneWidget);
            await tester.pump(const Duration(milliseconds: 1700));
            continue;
          }
          // Satırı tamamla, sonra geç.
          await tester.tapAt(Offset(size.width / 2, size.height * 0.4));
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tapAt(Offset(size.width / 2, size.height * 0.4));
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.tapAt(Offset(size.width / 2, size.height / 2));
        await tester.pump(const Duration(milliseconds: 700));
        expect(result, isTrue);
      });
    }
  }
}
