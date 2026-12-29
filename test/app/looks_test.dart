import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/economy/wallet.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/l10n/tx.dart';
import 'package:kam/app/oba/boy_banners.dart';
import 'package:kam/app/profile/looks.dart';
import 'package:kam/app/profile/player_avatar.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam_core/kam_core.dart' show LookKind, looks;

/// Çerçeve ve unvan: görseller pakette, alınca takılır, herkese görünür.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) => Completer<Object?>().future,
        ),
  );
  final shots = Platform.environment['KAM_SHOTS'];

  test('bütün görseller pakette', () async {
    await UiAssets.load();
    for (final l in looks) {
      expect(lookPath(l.id, l.kind), isNotNull, reason: l.id);
    }
    for (final b in boySancaklari) {
      expect(
        UiAssets.instance.hasPath('assets/ui/look/banner_${b.id}.webp'),
        isTrue,
        reason: b.id,
      );
    }
    expect(lookPath('title_kurt', LookKind.frame), isNull);
    expect(lookPath('yok', LookKind.frame), isNull);
  });

  for (final (lang, w, scale) in const [
    ('tr', 390.0, 1.0),
    ('en', 320.0, 1.3),
  ]) {
    testWidgets('çerçeve al, unvan al, çıkar · $lang $w', (tester) async {
      await tester.runAsync(() async {
        await UiAssets.load();
        for (final (f, file) in const [
          ('Cinzel', 'assets/fonts/Cinzel.ttf'),
          ('NotoSans', 'assets/fonts/NotoSans.ttf'),
        ]) {
          await (FontLoader(f)..addFont(rootBundle.load(file))).load();
        }
        await GameServer.instance.debugUseLocal(state: {'crystals': 200});
      });
      setAppLanguage(lang);
      addTearDown(() => setAppLanguage('tr'));
      PlayerAvatars.debugLook('ben', noLook, me: true);
      PlayerAvatars.debugLook('o', (frame: 'frame_tuy', title: 'title_kemik'));
      tester.view.physicalSize = Size(w, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            theme: ThemeData(fontFamily: 'NotoSans'),
            locale: Locale(lang),
            localizationsDelegates: L.localizationsDelegates,
            supportedLocales: L.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              backgroundColor: const Color(0xFF1C1410),
              body: Builder(
                builder: (context) => Column(
                  children: [
                    for (final id in const ['ben', 'o'])
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            PlayerAvatar(playerId: id, name: id, size: 38),
                            const SizedBox(width: 10),
                            PlayerTitle(playerId: id, width: 150),
                          ],
                        ),
                      ),
                    TextButton(
                      onPressed: () => showLookPicker(context, 'Kam'),
                      child: const Text('AC'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      Future<void> settle() async {
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(tester.takeException(), isNull);
      }

      Future<void> shot(String name) async {
        if (shots == null) return;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 600)),
        );
        await settle();
        await tester.runAsync(() async {
          final o =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final b = await (await o.toImage(
            pixelRatio: 2,
          )).toByteData(format: ui.ImageByteFormat.png);
          File(
            '$shots/${name}_$lang.png',
          ).writeAsBytesSync(b!.buffer.asUint8List());
        });
      }

      Future<void> tapOn(Finder f) async {
        await tester.ensureVisible(f);
        await settle();
        await tester.tap(f);
        await settle();
      }

      final confirm = find.text(tx('ONAYLA', 'CONFIRM'));
      await settle();
      expect(find.byType(TitlePlate), findsOneWidget);
      await tester.tap(find.text('AC'));
      await settle();
      await shot('gorunus');
      await tapOn(find.text(tx('Altın Geyik', 'Golden Deer')));
      await tester.tap(confirm);
      await settle();
      expect(Wallet.instance.crystals, 120);
      await tapOn(find.text(tx('Bozkır Kurdu', 'Steppe Wolf')));
      await tester.tap(confirm);
      await settle();
      expect(Wallet.instance.crystals, 60);
      await shot('gorunus_takili');
      expect(PlayerAvatars.lookOf('ben'), (
        frame: 'frame_geyik',
        title: 'title_kurt',
      ));
      // Sade görünüşe dönmek bedelsiz, sahiplik kalır.
      await tapOn(find.text(tx('Sade', 'Plain')).first);
      expect(PlayerAvatars.lookOf('ben').frame, isNull);
      expect(GameServer.instance.data.looks, contains('frame_geyik'));
      expect(Wallet.instance.crystals, 60);
      await tester.tapAt(const Offset(10, 10));
      await settle();
      await shot('gorunus_sonra');
    });
  }
}
