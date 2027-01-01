import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/music.dart';
import 'package:kam/app/economy/billing.dart';
import 'package:kam/app/economy/crystal_store.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/l10n/tx.dart';
import 'package:kam/app/screens/crystal_shop.dart';
import 'package:kam/app/screens/home_screen.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/session.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/app/widgets/nine_slice.dart';
import 'package:kam_account/kam_account.dart';
import 'package:kam_core/kam_core.dart';

/// Mağazadaki fiyatlar (Murat onayı, 22 Ara).
const _prices = {
  'kristal_1': '₺49,99',
  'kristal_2': '₺229,99',
  'kristal_3': '₺449,99',
  'kristal_4': '₺899,99',
};

class FakeBilling implements Billing {
  final events_ = StreamController<StoreEvent>.broadcast();
  final consumed = <String>[];
  final open = <StoreEvent>[];
  bool sells = true;

  @override
  String get store => 'apple';

  @override
  Stream<StoreEvent> get events => events_.stream;
  @override
  Future<List<StoreProduct>> products(Set<String> ids) async => [
    if (sells)
      // Play ürünleri istenen sırayla vermeyebilir.
      for (final id in ids.toList().reversed)
        StoreProduct(id: id, price: _prices[id]!),
  ];
  @override
  Future<bool> buy(String id, String accountId) async => true;
  @override
  Future<void> consume(StoreEvent e) async => consumed.add(e.data);
  @override
  Future<void> recheck() async => open.forEach(events_.add);
}

/// iap_* eylemlerini Edge işlevi gibi cevaplar (imza "ok" ise geçerli).
class FakeServer implements GameBackend {
  FakeServer({this.saleOpen = true});

  final bool saleOpen;
  final seen = <String>{};
  var state = PlayerData();
  bool down = false;

  @override
  Future<Map<String, Object?>> send(
    String action,
    Map<String, Object?> a,
  ) async {
    if (action == 'iap_status') {
      return {
        'result': {'open': saleOpen},
      };
    }
    if (action == 'iap_claim') {
      if (down) throw const SocketException('yok');
      expect(a['store'], 'apple');
      if (a['data'] == 'iade') return {'error': 'refunded'};
      if (a['signature'] != 'ok') return {'error': 'bad_signature'};
      final fresh = seen.add('${a['data']}');
      final out = handleAction(
        state: state.toJson(),
        action: 'iap_grant',
        args: {'product': 'kristal_1', 'quantity': 1},
        now: 0,
        seed: 1,
      );
      if (fresh) state = out.data;
      return {
        'state': state.toJson(),
        'result': {'crystals': fresh ? 100 : 0},
      };
    }
    return {'state': state.toJson(), 'result': <String, Object?>{}};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final store = CrystalStore.instance;
  late FakeBilling billing;
  late FakeServer server;

  Future<void> begin({bool saleOpen = true, bool sells = true}) async {
    store.debugReset();
    billing = FakeBilling()..sells = sells;
    server = FakeServer(saleOpen: saleOpen);
    await GameServer.instance.attach(server);
  }

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  const paid = StoreEvent(StoreEventKind.paid, data: 'a', signature: 'ok');

  void resume() {
    final b = TestWidgetsFlutterBinding.instance;
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      b.handleAppLifecycleStateChanged(s);
    }
  }

  test('gecikmeli ödeme arka planda onaylanınca öne gelişte alınır', () async {
    await begin();
    await store.start('u', billing: billing);
    final news = <(CrystalNews, int)>[];
    final sub = store.news.listen(news.add);
    const waiting = StoreEvent(StoreEventKind.pending, data: 'a');
    billing.events_.add(waiting);
    await settle();
    billing.open.add(waiting);
    resume();
    await settle();
    // Haber bir kez; bekleyen ödeme kristal vermez.
    expect(news, [(CrystalNews.pending, 0)]);
    expect(server.state.crystals, 0);
    billing.open[0] = paid;
    resume();
    await settle();
    expect(news.last, (CrystalNews.received, 100));
    expect(server.state.crystals, 100);
    expect(billing.consumed, ['a']);
    await sub.cancel();
  });

  test('mağazada ürün yoksa ya da sunucu kapalıysa satış görünmez', () async {
    await begin(sells: false);
    await store.start('u', billing: billing);
    expect(store.open, isFalse);
    await begin(saleOpen: false);
    await store.start('u', billing: billing);
    expect(store.open, isFalse);
  });

  test('satış kapalıyken de önceden ödenmiş alımın kristali gelir', () async {
    await begin(saleOpen: false);
    billing.open.add(paid);
    await store.start('u', billing: billing);
    await settle();
    expect(store.open, isFalse);
    expect(server.state.crystals, 100);
    expect(billing.consumed, ['a']);
  });

  test('her paket mağazadaki kendi fiyatını alır', () async {
    await begin();
    await store.start('u', billing: billing);
    expect({for (final o in store.offers) o.pack.id: o.price}, _prices);
  });

  test('deneme sürümünde paketler görünür ama alınmaz', () async {
    await begin(sells: false);
    await store.start('u', billing: billing, preview: true);
    expect({for (final o in store.offers) o.pack.id: o.price}, _prices);
    await store.buy(store.offers.first);
    expect(store.buying, isNull);
    expect(GameServer.instance.data.crystals, 0);
    // Satış açıldıysa gerçek fiyat ve gerçek satın alma gelir.
    await begin();
    await store.start('u', billing: billing, preview: true);
    expect(store.offers.any((o) => o.preview), isFalse);
  });

  test('ödenen paket kristali verir ve kapatılır; tekrarı vermez', () async {
    await begin();
    await store.start('u', billing: billing);
    expect(store.offers.length, crystalPacks.length);
    final news = <(CrystalNews, int)>[];
    final sub = store.news.listen(news.add);
    await store.buy(store.offers.first);
    expect(store.buying, 'kristal_1');
    billing.events_.add(paid);
    await settle();
    expect(GameServer.instance.data.crystals, 100);
    expect(billing.consumed, ['a']);
    expect(store.buying, isNull);
    billing.events_.add(paid);
    await settle();
    expect(GameServer.instance.data.crystals, 100);
    expect(billing.consumed, ['a', 'a']);
    expect(news, [(CrystalNews.received, 100)]);
    await sub.cancel();
  });

  test('bağlantı kopunca kapatılmaz, sonraki açılışta verilir', () async {
    await begin();
    await store.start('u', billing: billing);
    server.down = true;
    billing.events_.add(paid);
    await settle();
    expect(billing.consumed, isEmpty);
    expect(GameServer.instance.data.crystals, 0);
    server.down = false;
    store.debugReset();
    billing.open.add(paid);
    await store.start('u', billing: billing);
    await settle();
    expect(GameServer.instance.data.crystals, 100);
    expect(billing.consumed, ['a']);
  });

  test('parası geri verilmiş alım kristal vermez ama kapatılır', () async {
    await begin();
    await store.start('u', billing: billing);
    billing.events_.add(
      const StoreEvent(StoreEventKind.paid, data: 'iade', signature: 'ok'),
    );
    await settle();
    expect(GameServer.instance.data.crystals, 0);
    expect(billing.consumed, ['iade']);
  });

  test('imzasız ya da bekleyen satın alma kristal vermez', () async {
    await begin();
    await store.start('u', billing: billing);
    billing.events_
      ..add(const StoreEvent(StoreEventKind.pending))
      ..add(const StoreEvent(StoreEventKind.paid, data: 'x', signature: 'no'));
    await settle();
    expect(GameServer.instance.data.crystals, 0);
    expect(billing.consumed, isEmpty);
  });

  group('ekran', () {
    final shots = Platform.environment['KAM_SHOTS'];
    // Ana menü müziği gerçek zamanda başlasın (bkz. responsive_test).
    setUpAll(() {
      runZonedGuarded(Music.instance.playMenu, (_, _) {});
    });
    setUpAll(() async {
      await UiAssets.load();
      for (final (family, file) in const [
        ('Cinzel', 'assets/fonts/Cinzel.ttf'),
        ('NotoSans', 'assets/fonts/NotoSans.ttf'),
      ]) {
        await (FontLoader(family)..addFont(rootBundle.load(file))).load();
      }
    });

    for (final (lang, w, scale) in const [
      ('tr', 390.0, 1.0),
      ('en', 320.0, 1.3),
    ]) {
      testWidgets('+ ile Kristal bölümü, sandık olasılıkları · $lang $w', (
        tester,
      ) async {
        await GameServer.instance.debugUseLocal();
        setAppLanguage(lang);
        addTearDown(() => setAppLanguage('tr'));
        store.debugSetOffers([
          for (final p in crystalPacks) CrystalOffer(p, _prices[p.id]!),
        ]);
        addTearDown(store.debugReset);
        tester.view.physicalSize = Size(w, 760);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        await tester.pumpWidget(
          AppScope(
            session: AppSession(
              config: const AccountConfig(
                supabaseUrl: '',
                supabasePublishableKey: '',
                googleWebClientId: '',
              ),
            ),
            child: MaterialApp(
              theme: buildKamTheme(),
              locale: Locale(lang),
              localizationsDelegates: L.localizationsDelegates,
              supportedLocales: L.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: RepaintBoundary(key: key, child: child),
              ),
              home: const HomeScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        Future<void> shot(String name) async {
          await tester.pump(const Duration(milliseconds: 500));
          if (shots == null) return;
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 400));
          });
          await tester.pump(const Duration(milliseconds: 400));
          await tester.runAsync(() async {
            final o =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final img = await o.toImage(pixelRatio: 2);
            final b = await img.toByteData(format: ui.ImageByteFormat.png);
            File(
              '$shots/${name}_$lang.png',
            ).writeAsBytesSync(b!.buffer.asUint8List());
          });
        }

        await tester.tap(
          find.bySemanticsLabel(RegExp('Kristal al|Buy crystals')).first,
        );
        await shot('kristal');
        // Her fiyat kendi paketinin satırında.
        final list = find
            .ancestor(
              of: find.text(crystalPackName(crystalPacks.first)),
              matching: find.byType(Scrollable),
            )
            .first;
        for (final p in crystalPacks) {
          await tester.scrollUntilVisible(
            find.text(crystalPackName(p)),
            60,
            scrollable: list,
          );
          final row = find.ancestor(
            of: find.text(crystalPackName(p)),
            matching: find.byType(NineSlice),
          );
          expect(
            find.descendant(of: row.first, matching: find.text(_prices[p.id]!)),
            findsOneWidget,
          );
        }
        await tester.tap(find.text(lang == 'tr' ? 'Raflar' : 'Shelves'));
        await shot('raflar');
        await tester.tap(
          find
              .text(
                lang == 'tr' ? 'İçerik ve olasılıklar' : 'Contents and odds',
              )
              .last,
        );
        await shot('olasilik');
        expect(find.textContaining('10'), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
