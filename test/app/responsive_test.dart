import 'package:kam_core/kam_core.dart' show PlayerData;
import 'package:kam/app/server/game_server.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/music.dart';
import 'package:kam/app/chat/chat_screen.dart';
import 'package:kam/app/chat/chat_service.dart';
import 'package:kam/app/friends/friend_service.dart';
import 'package:kam/app/friends/friends_screen.dart';
import 'package:kam/app/heroes/hero_catalog.dart';
import 'package:kam/app/heroes/hero_detail_screen.dart';
import 'package:kam/app/heroes/heroes_screen.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/mail/mail_screen.dart';
import 'package:kam/app/mail/mail_service.dart';
import 'package:kam/app/push/notice_settings.dart';
import 'package:kam/app/ranking/power_ranking.dart';
import 'package:kam/app/ranking/ranking_screen.dart';
import 'package:kam/app/screens/coming_soon_screen.dart';
import 'package:kam/app/screens/credits_screen.dart';
import 'package:kam/app/screens/home_screen.dart';
import 'package:kam/app/screens/profile_screen.dart';
import 'package:kam/app/screens/settings_screen.dart';
import 'package:kam/app/screens/splash_screen.dart';
import 'package:kam/app/session.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam_account/kam_account.dart';

/// Ekranları küçük/büyük telefon ve tablet boyutlarında, büyük yazıyla ve
/// iki dilde açar; taşma (overflow) olursa test düşer.
const sizes = <String, Size>{
  'küçük telefon 320x568': Size(320, 568),
  'telefon 360x640': Size(360, 640),
  'telefon 390x844': Size(390, 844),
  'büyük telefon 430x932': Size(430, 932),
  'tablet 768x1024': Size(768, 1024),
  'büyük tablet 1024x1366': Size(1024, 1366),
  'yatay telefon 844x390': Size(844, 390),
  // Katlanabilirler (Murat 17 Ara): Flip açık uzun-dar, Fold kapalı dar,
  // Fold açık kareye yakın; yatay tablet.
  'Flip açık 360x880': Size(360, 880),
  'Fold kapalı 344x882': Size(344, 882),
  'Fold açık 690x750': Size(690, 750),
  'yatay tablet 1366x1024': Size(1366, 1024),
};

AppSession _session() => AppSession(
  config: const AccountConfig(
    supabaseUrl: '',
    supabasePublishableKey: '',
    googleWebClientId: '',
  ),
)..displayName = 'Uzun Bir Oyuncu Adı Burada';

Widget _wrap(Widget child, Locale locale, double textScale) => AppScope(
  session: _session(),
  child: MaterialApp(
    locale: locale,
    supportedLocales: L.supportedLocales,
    localizationsDelegates: L.localizationsDelegates,
    builder: (context, c) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: c!,
    ),
    home: child,
  ),
);

void main() {
  // Sohbet, boy ve sıralama Önsöz bitince açılır.
  setUpAll(() => GameServer.instance.debugSetData(PlayerData()..storyDone = 4));
  // Ana menü müzik listesi tekil bir zamanlayıcı başlatır; testin sahte
  // zamanında başlarsa ilk ana sayfa testi "Timer still pending" ile düşer.
  // Burada gerçek zamanda başlatılır (testte ses eklentisi yok, hatası yutulur).
  setUpAll(() {
    runZonedGuarded(Music.instance.playMenu, (_, _) {});
  });

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
  });

  final screens = <String, Widget Function()>{
    'açılış': () => const SplashScreen(),
    'ana sayfa': () => const HomeScreen(),
    'profil': () => const ProfileScreen(),
    'ayarlar': () => const SettingsScreen(),
    'bildirim ayarları': () => const NoticeSettingsScreen(),
    'emeği geçenler': () => const CreditsScreen(),
    'lisanslar': () => const LicensesScreen(),
    'kahramanlar': () => const Scaffold(body: HeroesTab()),
    'kahraman detay (Bozkurt)': () => HeroDetailScreen(heroes: heroCatalog),
    'kahraman detay (geçici)': () =>
        HeroDetailScreen(heroes: heroCatalog, initial: 7),
    'sıralama (bağlantısız)': () => const RankingScreen(),
    'sıralama (liste)': () => Scaffold(
      body: ListView(
        children: [
          RankingBody(
            data: RankingData(
              available: true,
              me: const RankEntry(
                rank: 1234,
                id: 'me',
                name: 'Ulu Kam Akbörü Han',
                power: 12345678,
              ),
              top: [
                for (var i = 1; i <= 12; i++)
                  RankEntry(
                    rank: i,
                    id: '$i',
                    name: i.isEven
                        ? 'Kam${1000 + i}'
                        : 'Yirmi dört harflik bir ad',
                    power: 987654321 ~/ i,
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
    'sohbet (boş)': () {
      ChatService.messages.value = const [];
      return const ChatScreen();
    },
    'sohbet (mesajlar)': () {
      ChatService.messages.value = [
        for (var i = 0; i < 14; i++)
          ChatMessage(
            id: i,
            playerId: 'p${i ~/ 2}',
            name: i.isEven ? 'Yirmi dört harflik bir ad' : 'Kam${1000 + i}',
            body: i % 5 == 4
                ? ':stk:insan_${i % 8 + 1}:'
                : i % 3 == 0
                ? 'Selam kamlar! ' * 14
                : 'Bugün Şahmeran bölümünü geçen var mı?',
            at: DateTime(2026, 12, 19, 14, i),
          ),
      ];
      return const ChatScreen();
    },
    'arkadaşlar (boş)': () {
      FriendService.state.value = const FriendState(loaded: true);
      FriendService.blocked.value = const {};
      return const FriendsScreen();
    },
    'arkadaşlar (dolu)': () {
      FriendService.state.value = sampleFriends();
      FriendService.blocked.value = const {'x1': 'Yirmi dört harflik bir ad'};
      return const FriendsScreen();
    },
    'oyuncu profili (arkadaş)': () {
      FriendService.state.value = sampleFriends();
      return const PlayerProfileScreen(playerId: 'f1', name: 'Kam1001');
    },
    'oyuncu profili (gelen istek)': () {
      FriendService.state.value = sampleFriends();
      return const PlayerProfileScreen(playerId: 'i1', name: 'Kam2001');
    },
    'özel sohbet': () =>
        const ChatScreen(peerId: 'f1', peerName: 'Yirmi dört harflik bir ad'),
    'posta': () {
      MailService.debugSet(sampleMail());
      return const MailScreen();
    },
    'yakında': () => const ComingSoonScreen(
      title: 'Kahramanlar',
      asset: UiAsset.iconHeroes,
      icon: Icons.pets,
    ),
  };

  for (final size in sizes.entries) {
    for (final screen in screens.entries) {
      for (final locale in const [Locale('tr'), Locale('en')]) {
        for (final scale in const [1.0, 1.3]) {
          testWidgets(
            '${screen.key} · ${size.key} · ${locale.languageCode} · yazı x$scale',
            (tester) async {
              tester.view.physicalSize = size.value;
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.reset);
              await tester.pumpWidget(_wrap(screen.value(), locale, scale));
              await tester.pump(const Duration(seconds: 3));
              await tester.pump(const Duration(seconds: 1));
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }
    // Çıkartma penceresi (Murat 21 Ara): sohbetteki düğmeden açılır.
    testWidgets('çıkartma penceresi · ${size.key} · yazı x1.3', (tester) async {
      tester.view.physicalSize = size.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      ChatService.messages.value = const [];
      await tester.pumpWidget(
        _wrap(const ChatScreen(), const Locale('tr'), 1.3),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byIcon(Icons.emoji_emotions_outlined));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Yol Arkadaşları'), findsOneWidget);
      // Kilitli kristal setine geçilince satın alma düğmesi görünür.
      await tester.tap(find.bySemanticsLabel('Tepegöz'));
      await tester.pump();
      expect(find.textContaining('120'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    // Ana sayfanın her sekmesi (alt menü sabit, içerik değişir).
    for (final tab in const ['Kahramanlar', 'Arena', 'Pazar', 'Envanter']) {
      testWidgets('sekme $tab · ${size.key} · yazı x1.3', (tester) async {
        tester.view.physicalSize = size.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _wrap(const HomeScreen(), const Locale('tr'), 1.3),
        );
        await tester.pump(const Duration(seconds: 1));
        // Sekmeler yazısız: erişilebilirlik etiketinden bulunur.
        await tester.tap(
          find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == tab,
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      });
    }
  }
}

/// Örnek arkadaş listesi: 6 arkadaş, 2 gelen, 1 giden istek.
FriendState sampleFriends() => FriendService.buildState(
  'me',
  [
    for (var i = 1; i <= 6; i++)
      {
        'id': i,
        'requester': i.isEven ? 'me' : 'f$i',
        'addressee': i.isEven ? 'f$i' : 'me',
        'status': 'arkadas',
        'updated_at': '2026-12-20T10:00:00Z',
      },
    for (var i = 1; i <= 2; i++)
      {
        'id': 10 + i,
        'requester': 'i$i',
        'addressee': 'me',
        'status': 'bekliyor',
        'updated_at': '2026-12-20T10:0$i:00Z',
      },
    {
      'id': 20,
      'requester': 'me',
      'addressee': 'o1',
      'status': 'bekliyor',
      'updated_at': '2026-12-20T10:00:00Z',
    },
  ],
  {
    for (final id in ['f1', 'f2', 'f3', 'f4', 'f5', 'f6', 'i1', 'i2', 'o1'])
      id: {
        'id': id,
        'display_name': id == 'f2' ? 'Yirmi dört harflik bir ad' : 'Kam $id',
        'war_power': 123456789,
      },
  },
);

/// Her türden örnek posta (uzun adlar dahil).
List<MailItem> sampleMail() => [
  MailItem(
    id: 1,
    kind: MailKind.purchase,
    data: const {'product_id': 'kristal_1', 'store': 'google'},
    at: DateTime(2026, 12, 18, 9, 5),
  ),
  for (var i = 0; i < 6; i++)
    MailItem(
      id: 10 + i,
      kind: MailKind.pvp,
      data: {
        'battle_kind': i.isEven ? 'pvp' : 'dostluk',
        'opponent_id': 'p$i',
        'opponent_name': i.isEven ? 'Yirmi dört harflik bir ad' : 'Kam1003',
        'outcome': const ['win', 'loss', 'draw', 'desync', 'loss', 'win'][i],
        if (i.isEven) 'san': i == 0 ? 16 : -14,
        'moves': 40 + i,
      },
      at: DateTime(2026, 12, 20, 10, i),
      readAt: i > 2 ? DateTime(2026, 12, 20, 11) : null,
    ),
  MailItem(
    id: 30,
    kind: MailKind.system,
    data: {
      'title': 'Nevruz etkinliği başladı',
      'body': 'Bozkır yeşeriyor. ' * 8,
    },
    at: DateTime(2026, 12, 20, 12),
  ),
];
