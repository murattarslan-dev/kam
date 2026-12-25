import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/music.dart';
import 'package:kam/app/chat/chat_screen.dart';
import 'package:kam/app/chat/chat_service.dart';
import 'package:kam/app/chat/chat_unread.dart';
import 'package:kam/app/friends/dm_service.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/oba/oba_market.dart';
import 'package:kam/app/oba/oba_screen.dart';
import 'package:kam/app/oba/oba_service.dart';
import 'package:kam/app/ranking/power_ranking.dart';
import 'package:kam/app/ranking/ranking_screen.dart';
import 'package:kam/app/screens/home_screen.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/session.dart';
import 'package:kam/app/story/story_map_data.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/app/widgets/prologue_lock.dart';
import 'package:kam_account/kam_account.dart';
import 'package:kam_core/kam_core.dart' show PlayerData, prologueChapters;

import 'responsive_test.dart' show sizes;

/// Önsöz'ü bitirmeyen oyuncu sohbette, boylarda ve sıralamada yer almaz
/// (Murat 25 Ara).
void main() {
  setUpAll(() async {
    runZonedGuarded(Music.instance.playMenu, (_, _) {});
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
  });

  void chapters(int done) =>
      GameServer.instance.debugSetData(PlayerData()..storyDone = done);
  setUp(() => chapters(prologueChapters - 1));
  tearDown(() => chapters(0));

  Future<void> pump(WidgetTester tester, Widget child, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
          locale: const Locale('tr'),
          supportedLocales: L.supportedLocales,
          localizationsDelegates: L.localizationsDelegates,
          builder: (context, c) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: c!,
          ),
          home: child,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  test('sayı Önsöz\'ün bölümleriyle aynı', () {
    expect(storyChapters.where((c) => c.book == 0).length, prologueChapters);
  });

  final screens = <String, Widget Function()>{
    'sohbet': () => const ChatScreen(),
    'özel sohbet': () => const ChatScreen(peerId: 'f1', peerName: 'Kam'),
    'boy': () => const ObaScreen(demoHits: []),
    'boy pazarı': () => const Scaffold(body: ObaMarketView()),
    'sıralama': () => const RankingScreen(),
  };
  for (final s in screens.entries) {
    for (final z in sizes.entries) {
      testWidgets('${s.key} kapalı · ${z.key}', (tester) async {
        await pump(tester, s.value(), z.value);
        expect(find.byType(PrologueLockNote), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
    testWidgets('${s.key} Önsöz bitince açık', (tester) async {
      chapters(prologueChapters);
      await pump(tester, s.value(), const Size(390, 844));
      expect(find.byType(PrologueLockNote), findsNothing);
    });
  }

  for (final z in sizes.entries) {
    testWidgets('ana sayfada mesajlar görünmez · ${z.key}', (tester) async {
      ChatService.messages.value = [
        ChatMessage(
          id: 1,
          playerId: 'p2',
          name: 'Kam2',
          body: 'Selam',
          at: DateTime(2026, 12, 25),
        ),
      ];
      addTearDown(() => ChatService.messages.value = const []);
      await pump(tester, const HomeScreen(), z.value);
      expect(find.text(prologueLockText()), findsOneWidget);
      expect(find.textContaining('Selam'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  test('okunmamış rozeti Önsöz bitince çıkar', () {
    DmService.unread.value = {'f1': 3};
    addTearDown(() => DmService.unread.value = const {});
    expect(ChatUnread.instance.total, 0);
    chapters(prologueChapters);
    expect(ChatUnread.instance.total, 3);
  });

  test('Önsöz\'ü bitirmeyen üye boy sıralamasında ve toplamında yok', () {
    ObaMember m(String id, bool done) => ObaMember(
      playerId: id,
      name: id,
      power: 100,
      san: 1010,
      role: ObaRole.uye,
      joinedAt: DateTime(2026, 12),
      prologueDone: done,
    );
    final members = [m('a', true), m('b', false)];
    final st = ObaState(members: members);
    expect((st.power, st.san), (100, 10));
    final r = PowerRanking.rankMembers(members, myId: 'b');
    expect([for (final e in r.top) e.id], ['a']);
    expect(r.me, isNull);
  });
}
