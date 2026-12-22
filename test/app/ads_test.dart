import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/ads/ad_backend_api.dart';
import 'package:kam/app/ads/ads.dart';
import 'package:kam/app/economy/chests.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/l10n/tx.dart';
import 'package:kam/app/screens/market_panel.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/ui_assets.dart';

class _NoContext extends Fake implements BuildContext {}

class FakeAds implements AdBackend {
  bool allowed = true;
  bool? reward = true;
  int shown = 0;

  @override
  Future<bool> start() async => allowed;
  @override
  Future<bool?> showRewarded(BuildContext context) async => reward;
  @override
  void loadInterstitial() {}
  @override
  Future<bool> showInterstitial() async {
    shown++;
    return true;
  }

  @override
  Future<bool> needsPrivacyOptions() async => false;
  @override
  Future<void> showPrivacyOptions() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final shots = Platform.environment['KAM_SHOTS'];
  final ads = Ads.instance;
  var t = DateTime.utc(2026, 12, 22, 10).millisecondsSinceEpoch;
  late FakeAds fake;

  Future<void> begin({
    int done = 10,
    int bought = 0,
    bool allowed = true,
  }) async {
    GameServer.instance.debugClock = () => t;
    await GameServer.instance.debugUseLocal(
      state: {
        'crystalsBought': bought,
        'story': {'done': done, 'loot': done},
      },
      clock: () => t,
    );
    ads.debugReset();
    fake = FakeAds()..allowed = allowed;
    await ads.start(backend: fake);
  }

  test('bölüm arası: ilk 3 bölümde ve kristal alana yok, 10 dk ara', () async {
    await begin(done: 3);
    await ads.afterChapter();
    expect(fake.shown, 0);
    await begin(bought: 100);
    await ads.afterChapter();
    expect(fake.shown, 0);
    await begin(done: 4);
    await ads.afterChapter();
    await ads.afterChapter();
    expect(fake.shown, 1);
    t += Ads.gap.inMilliseconds;
    await ads.afterChapter();
    expect(fake.shown, 2);
  });

  test('ödüllü reklamdan hemen sonra bölüm arası çıkmaz', () async {
    await begin();
    expect(await ads.rewarded(_NoContext()), AdResult.earned);
    await ads.afterChapter();
    expect(fake.shown, 0);
  });

  test('yarıda bırakılan, bulunamayan ve izinsiz reklam', () async {
    await begin();
    fake.reward = false;
    expect(await ads.rewarded(_NoContext()), AdResult.skipped);
    fake.reward = null;
    expect(await ads.rewarded(_NoContext()), AdResult.unavailable);
    await begin(allowed: false);
    expect(ads.ready, isFalse);
    expect(await ads.rewarded(_NoContext()), AdResult.unavailable);
    await ads.afterChapter();
    expect(fake.shown, 0);
  });

  test('reklam sandığı günde bir, gece yarısı yenilenir', () async {
    await begin();
    final chests = Chests.instance;
    expect(await chests.takeAdChest(), isTrue);
    expect(await chests.takeAdChest(), isFalse);
    expect(chests.countOf(ChestKind.daily), 1);
    expect(chests.adLeft, 0);
    t += const Duration(days: 1).inMilliseconds;
    expect(chests.adLeft, 1);
  });

  for (final (lang, w, scale) in const [
    ('tr', 390.0, 1.0),
    ('en', 320.0, 1.3),
  ]) {
    testWidgets('günlük sandık alınınca reklam düğmesi · $lang $w', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await UiAssets.load();
        for (final (f, file) in const [
          ('Cinzel', 'assets/fonts/Cinzel.ttf'),
          ('NotoSans', 'assets/fonts/NotoSans.ttf'),
        ]) {
          await (FontLoader(f)..addFont(rootBundle.load(file))).load();
        }
        await begin();
        await GameServer.instance.call('shelf_buy', {'offer': 'chestDaily'});
      });
      setAppLanguage(lang);
      addTearDown(() => setAppLanguage('tr'));
      tester.view.physicalSize = Size(w, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: RepaintBoundary(key: key, child: child),
          ),
          home: const Scaffold(
            backgroundColor: Colors.black,
            body: MarketPanel(),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byIcon(Icons.ondemand_video), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (shots != null) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 500)),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.runAsync(() async {
          final o =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final b = await (await o.toImage(
            pixelRatio: 2,
          )).toByteData(format: ui.ImageByteFormat.png);
          File(
            '$shots/reklam_$lang.png',
          ).writeAsBytesSync(b!.buffer.asUint8List());
        });
      }
    });
  }
}
