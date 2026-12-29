import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam_core/kam_core.dart' show PlayerData;
import 'package:kam/app/chat/chat_screen.dart';
import 'package:kam/app/chat/chat_service.dart';
import 'package:kam/app/economy/market.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/oba/boy_banners.dart';
import 'package:kam/app/oba/oba_market.dart';
import 'package:kam/app/oba/oba_screen.dart';
import 'package:kam/app/oba/oba_service.dart';
import 'package:kam/app/ranking/power_ranking.dart';
import 'package:kam/app/ranking/ranking_screen.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/app/widgets/kam_widgets.dart';
import 'package:kam_engine/kam_engine.dart';

/// Oba ekranları (obasız, obada lider/üye, oba pazarı, oba sohbeti) telefon,
/// katlanabilir ve tablet boyutlarında taşmadan çizilir. KAM_SHOTS=klasör
/// verilirse ekran görüntüleri oraya yazılır (gerçek yazı tipleriyle).
void main() {
  final shots = Platform.environment['KAM_SHOTS'];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Dokunma sesi: test ortamında ses eklentisi yok.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) async => <String, dynamic>{},
        );
    await UiAssets.load();
    if (shots != null) {
      for (final (family, file) in const [
        ('Cinzel', 'assets/fonts/Cinzel.ttf'),
        ('NotoSans', 'assets/fonts/NotoSans.ttf'),
        ('NotoSansOldTurkic', 'assets/fonts/NotoSansOldTurkic.ttf'),
      ]) {
        final loader = FontLoader(family)..addFont(rootBundle.load(file));
        await loader.load();
      }
      final icons = File(
        '${Platform.environment['FLUTTER_ROOT'] ?? '/tmp/flutter'}'
        '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      if (icons.existsSync()) {
        final loader = FontLoader(
          'MaterialIcons',
        )..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
        await loader.load();
      }
    }
    GameServer.instance.debugSetData(
      PlayerData.fromJson({
        'akce': 2450,
        // Boy ve sohbet Önsöz bitince açılır.
        'story': {'done': 4},
        'ore': {for (final e in HeroElement.values) e.name: 40},
      }),
    );
  });

  const sizes = {
    'kucuk_telefon': Size(320, 568),
    'telefon': Size(390, 844),
    'fold_dis': Size(344, 882),
    'fold_acik_dikey': Size(690, 829),
    'fold_acik_yatay': Size(829, 690),
    'flip': Size(412, 1006),
    'tablet_dikey': Size(800, 1280),
    'tablet_yatay': Size(1280, 800),
  };

  const oba = Oba(
    id: 1,
    name: 'Gök Börüler',
    motto: 'Bozkırda tek yürek, tek ses.',
    banner: 'bozkurt',
    joinMode: ObaJoinMode.basvuru,
    minPower: 5000,
    leaderId: 'p1',
    memberCount: 6,
  );
  final members = [
    for (var i = 1; i <= 6; i++)
      ObaMember(
        playerId: 'p$i',
        name: i == 4 ? 'Çok Uzun Adlı Bozkır Kamı $i' : 'Kam $i',
        power: 40000 - i * 3100,
        san: 940 + i * 37,
        role: i == 1
            ? ObaRole.lider
            : i <= 3
            ? ObaRole.yardimci
            : ObaRole.uye,
        joinedAt: DateTime(2026, 12, 20),
      ),
  ];
  final apps = [
    for (var i = 7; i <= 8; i++)
      ObaRequest(
        id: i,
        obaId: 1,
        obaName: oba.name,
        playerId: 'p$i',
        playerName: 'Başvuran $i',
        power: 12000 + i,
        isInvite: false,
      ),
  ];
  final offers = [
    ObaOffer(
      id: 1,
      sellerId: 'p2',
      sellerName: 'Kam 2',
      give: const TradeItem.shard('tulpar'),
      giveQty: 6,
      want: const TradeItem.akce(),
      wantQty: 800,
      at: DateTime(2026, 12, 20),
    ),
    ObaOffer(
      id: 2,
      sellerId: 'p3',
      sellerName: 'Kam 3',
      give: const TradeItem.ore(HeroElement.od),
      giveQty: 25,
      want: const TradeItem.ore(HeroElement.yel),
      wantQty: 20,
      at: DateTime(2026, 12, 20),
    ),
    ObaOffer(
      id: 3,
      sellerId: 'p1',
      sellerName: 'Kam 1',
      give: const TradeItem.akce(),
      giveQty: 500,
      want: const TradeItem.shard('semruk'),
      wantQty: 3,
      at: DateTime(2026, 12, 20),
    ),
  ];
  final leaderState = ObaState(
    loaded: true,
    oba: oba,
    myRole: ObaRole.lider,
    members: members,
    applications: apps,
    offers: offers,
  );
  final noOba = ObaState(
    loaded: true,
    invites: [
      const ObaRequest(
        id: 9,
        obaId: 2,
        obaName: 'Ak Kuşlar',
        playerId: 'p1',
        playerName: '',
        power: 0,
        isInvite: true,
      ),
    ],
  );
  final hits = [
    oba,
    const Oba(
      id: 2,
      name: 'Ak Kuşlar',
      motto: '',
      banner: 'huma',
      joinMode: ObaJoinMode.acik,
      minPower: 0,
      leaderId: 'x',
      memberCount: 30,
    ),
    const Oba(
      id: 3,
      name: 'Yeraltı Ateşi',
      motto: '',
      banner: 'sahmeran',
      joinMode: ObaJoinMode.davet,
      minPower: 0,
      leaderId: 'y',
      memberCount: 12,
    ),
  ];
  final messages = [
    ChatMessage(
      id: 1,
      playerId: '',
      name: '',
      body: 'Kam 1 obayı kurdu.',
      at: DateTime(2026, 12, 20, 10),
    ),
    ChatMessage(
      id: 2,
      playerId: 'p2',
      name: 'Kam 2',
      body: 'Tulpar parçası olan var mı?',
      at: DateTime(2026, 12, 20, 10, 5),
    ),
    ChatMessage(
      id: 3,
      playerId: 'p1',
      name: 'Kam 1',
      body: 'Pazara koydum, bak.',
      at: DateTime(2026, 12, 20, 10, 6),
    ),
  ];

  Widget market() => const Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        KamBackdrop(asset: UiAsset.profileBackground),
        SafeArea(child: ObaMarketView()),
      ],
    ),
  );

  ClanRankingData clanRanks(RankBy by) => ClanRankingData(
    by: by,
    available: true,
    mine: ClanRankEntry(rank: 128, oba: oba, power: 838200, san: 416),
    top: [
      for (var i = 0; i < 6; i++)
        ClanRankEntry(
          rank: i + 1,
          oba: hits[i % 3],
          power: 987654321 ~/ (i + 1),
          san: 4200 ~/ (i + 1),
        ),
    ],
  );
  Widget ranks(Widget body) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        const KamBackdrop(asset: UiAsset.profileBackground),
        SafeArea(
          child: ListView(padding: const EdgeInsets.all(12), children: [body]),
        ),
      ],
    ),
  );

  final screens = <String, (ObaState, Widget Function())>{
    'obasiz': (noOba, () => ObaScreen(demoHits: hits)),
    'oba_lider': (leaderState, () => const ObaScreen(demoHits: [])),
    'siralama_boylar': (
      leaderState,
      () => ranks(ClanRankingBody(data: clanRanks(RankBy.power))),
    ),
    'siralama_boylar_san': (
      leaderState,
      () => ranks(ClanRankingBody(data: clanRanks(RankBy.san))),
    ),
    'siralama_boyum': (
      leaderState,
      () => ranks(
        RankingBody(
          header: oba.name,
          data: PowerRanking.rankMembers(members, myId: 'p1', by: RankBy.san),
        ),
      ),
    ),
    'siralama_boysuz': (
      const ObaState(loaded: true),
      () => const RankingScreen(scope: RankScope.myClan),
    ),
    'oba_pazari': (leaderState, market),
    'oba_pazari_obasiz': (const ObaState(loaded: true), market),
    'oba_sohbet': (leaderState, () => const ChatScreen(oba: true)),
    'sohbet_oba_obasiz': (
      const ObaState(loaded: true),
      () => const ChatScreen(oba: true),
    ),
    'sohbet_ozel_liste': (
      leaderState,
      () => const ChatScreen(tab: ChatTab.ozel),
    ),
  };

  for (final s in screens.entries) {
    for (final z in sizes.entries) {
      testWidgets('${s.key} ${z.key} ${z.value}', (tester) async {
        tester.view.physicalSize = z.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        ObaService.debugSet(s.value.$1, me: 'p1', messages: messages);
        ChatService.debugMyId = 'p1';
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildKamTheme(),
              locale: const Locale('tr'),
              localizationsDelegates: L.localizationsDelegates,
              supportedLocales: L.supportedLocales,
              home: s.value.$2(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        if (shots == null) return;
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 150)),
          );
          await tester.pump();
        }
        await _shoot(tester, key, '$shots/${s.key}_${z.key}.png');
      });
    }
  }

  // Pencereler: oba kur ve teklif koy.
  for (final z in sizes.entries) {
    testWidgets('pencereler ${z.key}', (tester) async {
      tester.view.physicalSize = z.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      ObaService.debugSet(leaderState, me: 'p1');
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildKamTheme(),
            locale: const Locale('tr'),
            localizationsDelegates: L.localizationsDelegates,
            supportedLocales: L.supportedLocales,
            home: market(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.textContaining('TEKLİF KOY'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (shots != null) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump();
        await _shoot(tester, key, '$shots/teklif_${z.key}.png');
      }
    });
  }
  // Boy ayarları: lider adı, kısa adı ve 24 boy sancağını görür.
  for (final z in sizes.entries) {
    testWidgets('boy ayarlari ${z.key}', (tester) async {
      tester.view.physicalSize = z.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      ObaService.debugSet(leaderState, me: 'p1');
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildKamTheme(),
            locale: const Locale('tr'),
            localizationsDelegates: L.localizationsDelegates,
            supportedLocales: L.supportedLocales,
            home: const ObaScreen(demoHits: []),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.textContaining('AYARLAR').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('BOY ADI'), findsOneWidget);
      expect(find.textContaining('KISA AD'), findsOneWidget);
      // Sancakların altında ad yazmaz (Murat 29 Ara).
      expect(find.text('Kayı'), findsNothing);
      expect(find.byType(BoySancakView), findsAtLeastNWidgets(24));
      if (shots != null) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump();
        await _shoot(tester, key, '$shots/ayarlar_${z.key}.png');
      }
    });
  }
}

Future<void> _shoot(WidgetTester tester, GlobalKey key, String path) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}
