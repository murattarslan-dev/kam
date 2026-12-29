import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/economy/shelves.dart';
import 'package:kam/app/economy/wallet.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/l10n/tx.dart';
import 'package:kam/app/screens/market_panel.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/ui_assets.dart';

/// Pazar'da kristalle raf yenileme ve parça kesesi (Murat 29 Ara).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Testte ses eklentisi yok: çağrılar yanıtsız bekler, hata düşürmez.
  setUp(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) => Completer<Object?>().future,
        ),
  );
  final shots = Platform.environment['KAM_SHOTS'];
  final t = DateTime.utc(2026, 12, 29, 10).millisecondsSinceEpoch;

  for (final (lang, w, scale) in const [
    ('tr', 390.0, 1.0),
    ('en', 320.0, 1.3),
  ]) {
    testWidgets('yenile, sonra kese al · $lang $w', (tester) async {
      await tester.runAsync(() async {
        await UiAssets.load();
        for (final (f, file) in const [
          ('Cinzel', 'assets/fonts/Cinzel.ttf'),
          ('NotoSans', 'assets/fonts/NotoSans.ttf'),
          ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
        ]) {
          await (FontLoader(f)..addFont(rootBundle.load(file))).load();
        }
        GameServer.instance.debugClock = () => t;
        await GameServer.instance.debugUseLocal(
          state: {
            'crystals': 1200,
            'story': {'done': 5, 'loot': 5},
          },
          clock: () => t,
        );
      });
      setAppLanguage(lang);
      addTearDown(() => setAppLanguage('tr'));
      tester.view.physicalSize = Size(w, 700);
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
            home: const Scaffold(
              backgroundColor: Colors.black,
              body: MarketPanel(),
            ),
          ),
        ),
      );
      Future<void> settle() async {
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(tester.takeException(), isNull);
      }

      Future<void> shot(String name) async {
        if (shots == null) return;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 500)),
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

      await settle();
      final before = Shelves.instance.today;
      final refresh = find.text(tx('Rafları yenile', 'Refresh shelves'));
      await shot('raflar');
      await tester.tap(refresh);
      await settle();
      await shot('onay');
      await tester.tap(find.text(tx('ONAYLA', 'CONFIRM')));
      await settle();
      expect(Wallet.instance.crystals, 1180);
      expect(Shelves.instance.today[2].item, isNot(before[2].item));
      expect(refresh, findsOneWidget);

      // Bildirim kartın üstünden kalksın.
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 1));
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await settle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await settle();
      await shot('keseler');
      final kind = Shelves.instance.pouches.last;
      await tester.tap(find.text('150').last);
      await settle();
      await shot('secim');
      final pick = find.textContaining(RegExp(r'^\+\d+$')).first;
      await tester.ensureVisible(pick);
      await tester.tap(pick);
      await settle();
      await tester.tap(find.text(tx('ONAYLA', 'CONFIRM')));
      await settle();
      expect(Wallet.instance.crystals, 1030);
      expect(Shelves.instance.pouchSold(kind), isTrue);
      await shot('sonra');
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 1));

      // Mağaza: günün kahramanı ve tecrübe.
      await tester.tap(find.text(tx('Mağaza', 'Store')));
      await settle();
      await shot('magaza');
      expect(Shelves.instance.shopHeroes, isNotEmpty);
      await tester.tap(find.text('240').first);
      await settle();
      await tester.tap(find.text(tx('ONAYLA', 'CONFIRM')));
      await settle();
      expect(Wallet.instance.crystals, 790);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 1));
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await settle();
      await tester.tap(find.text('160'));
      await settle();
      await shot('tecrube');
      await tester.tap(find.byIcon(Icons.arrow_right_alt).first);
      await settle();
      await shot('tecrube_onay');
      await tester.tap(find.text(tx('ONAYLA', 'CONFIRM')));
      await settle();
      expect(Wallet.instance.crystals, 630);
      await shot('magaza_sonra');
      // Bildirimin sayacı bitsin.
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
