import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/arena/arena_screen.dart';
import 'package:kam/app/audio/sfx.dart';
import 'package:kam/app/events/event_service.dart';
import 'package:kam/app/events/events_screen.dart';
import 'package:kam/app/events/tournament_screen.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/l10n/tx.dart';
import 'package:kam/app/mail/mail_screen.dart';
import 'package:kam/app/mail/mail_service.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam_core/kam_core.dart'
    show
        ArenaOffer,
        ArenaState,
        OfferTier,
        PlayerData,
        ShelfRules,
        TourPlace,
        TourRules;

/// Etkinlikler ve turnuva ekranları telefon, katlanabilir (kapalı/açık) ve
/// tablet boyutlarında taşmadan çizilir. KAM_SHOTS=klasör verilirse her
/// boyutun ekran görüntüsünü oraya yazar (gerçek yazı tipleriyle).
void main() {
  final shots = Platform.environment['KAM_SHOTS'];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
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
      // Simgeler (test ortamında Material simge yazı tipi yüklü değil).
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

  KamEvent event({bool leagueOver = false}) => KamEvent(
    id: 'yeni_yil_2027',
    kind: 'turnuva',
    startsAt: DateTime(2026, 12, 20),
    endsAt: DateTime(2027, 1, 3, 23, 59),
    leagueEnds: leagueOver
        ? DateTime.now().subtract(const Duration(hours: 1))
        : DateTime(2027, 1, 1, 23, 59),
    legs: {
      '1-1': DateTime(2027, 1, 2, 10),
      '1-2': DateTime(2027, 1, 2, 20),
      '2-1': DateTime(2027, 1, 3, 10),
      '2-2': DateTime(2027, 1, 3, 14),
      '3-1': DateTime(2027, 1, 3, 21),
    },
  );

  final top = [
    for (var i = 1; i <= 12; i++)
      TournamentEntry(
        playerId: 'p$i',
        name: i == 3 ? 'Çok Uzun Adlı Bozkır Kamı $i' : 'Kam $i',
        points: 1500 - i * 70,
        rank: i,
        wins: 30 - i,
        losses: i,
      ),
  ];
  final names = {for (final e in top) e.playerId: e.name};
  final bracket = Bracket([
    for (final (s, a, b) in [(1, 1, 8), (2, 4, 5), (3, 2, 7), (4, 3, 6)])
      for (final leg in [1, 2])
        BracketLeg(
          round: 1,
          slot: s,
          leg: leg,
          ready: true,
          playerA: 'p$a',
          playerB: 'p$b',
          seedA: a,
          seedB: b,
          winner: leg == 1 ? 'p$a' : null,
          decidedBy: leg == 1 ? 'canli' : null,
        ),
    for (final s in [1, 2])
      for (final leg in [1, 2])
        BracketLeg(round: 2, slot: s, leg: leg, ready: false),
    const BracketLeg(round: 3, slot: 1, leg: 1, ready: false),
  ], names);

  final me = TournamentEntry(
    playerId: 'p3',
    name: names['p3']!,
    points: 12340,
    rank: 3,
    wins: 27,
    losses: 3,
    streak: 4,
    ticketsUsed: 2,
  );
  const team = ['bozkurt', 'tulpar', 'semruk', 'huma', 'merkut'];
  final offers = TourOffers(
    offers: [
      for (final (i, t) in [
        (1, OfferTier.strong),
        (2, OfferTier.above),
        (4, OfferTier.even),
        (5, OfferTier.even),
        (11, OfferTier.weak),
      ])
        TourOffer(
          id: 'p$i',
          name: i == 2 ? 'Çok Uzun Adlı Kartal Kamı Ulu' : 'Kam $i',
          tier: t,
          points: 1500 - i * 70,
          power: 100000,
          win: TourRules.defaultPoints[t]!.$1,
          loss: TourRules.defaultPoints[t]!.$2,
        ),
    ],
    ticketsLeft: 3,
    adLeft: 1,
    refreshCost: 200,
  );
  final noTickets = TourOffers(
    offers: const [],
    ticketsLeft: 0,
    adLeft: 1,
    refreshCost: 100,
  );

  // Arena sıralama savaşı (Murat 22 Ara): liste oyuncu verisinden gelir.
  Widget arena() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final data = PlayerData()
      ..shards['bozkurt'] = 10
      ..arena = (ArenaState()
        ..day = ShelfRules.dayOf(now)
        ..used = 3
        ..offers = [
          for (final (id, name, t, power) in const [
            ('p1', 'Çok Uzun Adlı Kartal Kamı Ulu', OfferTier.strong, 14250),
            (null, 'Kara Atlı', OfferTier.above, 11800),
            ('p2', 'Kam1003', OfferTier.even, 10400),
            (null, 'Demir Pençe', OfferTier.even, 9900),
            ('p3', 'Kam1004', OfferTier.weak, 8100),
          ])
            ArenaOffer(id: id, name: name, tier: t, power: power, heroes: team),
        ]);
    GameServer.instance.debugSetData(data);
    return const ArenaScreen(demoSan: 1240);
  }

  Widget prizeMail() {
    MailService.debugSet([
      for (final (i, place) in TourPlace.values.indexed)
        MailItem(
          id: 50 - i,
          kind: MailKind.system,
          data: {
            'source': 'turnuva_odul',
            'name': {'tr': 'Yeni Yıl Turnuvası', 'en': 'New Year Tournament'},
            'place': place.name,
            'rank': i + 1,
            'prize': TourRules.defaultPrizes[place]!.toJson(),
            if (i == 5) 'claimed': '2027-01-04T10:00:00Z',
          },
          at: DateTime(2027, 1, 4, 10),
        ),
    ]);
    return const MailScreen();
  }

  final screens = <String, Widget Function()>{
    'arena': arena,
    'arena_en': arena,
    'posta_odul': prizeMail,
    'etkinlikler': () => EventsScreen(demo: [event()]),
    'turnuva_lig': () => TournamentScreen(
      event: event(),
      demo: (
        me: me,
        top: top,
        team: team,
        bracket: null,
        myId: 'p3',
        offers: offers,
      ),
    ),
    'turnuva_bilet_yok': () => TournamentScreen(
      event: event(),
      demo: (
        me: me,
        top: top,
        team: team,
        bracket: null,
        myId: 'p3',
        offers: noTickets,
      ),
    ),
    'turnuva_yeni': () => TournamentScreen(
      event: event(),
      demo: (
        me: null,
        top: const [],
        team: const [],
        bracket: null,
        myId: null,
        offers: null,
      ),
    ),
    'turnuva_final': () => TournamentScreen(
      event: event(leagueOver: true),
      demo: (
        me: me,
        top: top,
        team: team,
        bracket: bracket,
        myId: 'p3',
        offers: null,
      ),
    ),
  };

  for (final s in screens.entries) {
    for (final z in sizes.entries) {
      testWidgets('${s.key} ${z.key} ${z.value}', (tester) async {
        tester.view.physicalSize = z.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final lang = s.key.endsWith('_en') ? 'en' : 'tr';
        setAppLanguage(lang);
        addTearDown(() => setAppLanguage('tr'));
        await Sfx.instance.setEnabled(false);
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildKamTheme(),
              locale: Locale(lang),
              localizationsDelegates: L.localizationsDelegates,
              supportedLocales: L.supportedLocales,
              home: s.value(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        if (s.key == 'posta_odul') {
          await tester.tap(find.text('Turnuva ödülün geldi').first);
          await tester.pump();
          expect(find.text('ÖDÜLÜ AL'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        if (shots == null) return;
        // Görseller gerçek zamanda çözülsün.
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 150)),
          );
          await tester.pump();
        }
        await _shoot(tester, key, '$shots/${s.key}_${z.key}.png');
        if (s.key.startsWith('turnuva')) {
          // Sayfanın altı (sekmeler ve içerik).
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -700),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 150)),
          );
          await tester.pump();
          await _shoot(tester, key, '$shots/${s.key}_${z.key}_alt.png');
        }
      });
    }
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
