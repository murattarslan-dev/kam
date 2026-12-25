import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/music.dart';
import 'package:kam/app/friends/friend_service.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/mail/mail_service.dart';
import 'package:kam/app/ranking/ranking_screen.dart';
import 'package:kam/app/screens/home_screen.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/session.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/app/widgets/notice_badge.dart';
import 'package:kam_account/kam_account.dart';
import 'package:kam_core/kam_core.dart' show PlayerData;

import 'responsive_test.dart' show sampleFriends, sizes;

/// Ana sayfanın açılır menüsü (Murat 22 Ara): kapalıyken bildirim toplamı,
/// açıkken beş satır; dışarı dokununca ve geri tuşuyla kapanır.
void main() {
  setUpAll(() async {
    runZonedGuarded(Music.instance.playMenu, (_, _) {});
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
  });
  setUp(() {
    MailService.unread.value = 2;
    FriendService.state.value = sampleFriends(); // 2 gelen istek
  });
  tearDown(() {
    MailService.unread.value = 0;
    FriendService.state.value = const FriendState();
  });

  Future<void> open(WidgetTester tester, Size size, {double scale = 1}) async {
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
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: c!,
          ),
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Posta'), findsNothing);
    expect(find.text('4'), findsOneWidget);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Menü',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('Kahramanlar sekmesinde hazır kahraman rozeti', (tester) async {
    await GameServer.instance.debugUseLocal(
      state: {
        'manualOpen': true,
        'story': {'done': 5, 'loot': 5},
        'unlocked': ['dagHani', 'tulpar'],
        'shards': {'arcura': 12},
      },
    );
    addTearDown(() => GameServer.instance.debugSetData(PlayerData()));
    await open(tester, const Size(390, 844));
    await tester.tapAt(const Offset(60, 400));
    await settle(tester);
    expect(find.widgetWithText(NoticeBadge, '1'), findsOneWidget);
    await GameServer.instance.call('hero_open', {'hero': 'arcura'});
    await settle(tester);
    expect(find.widgetWithText(NoticeBadge, '1'), findsNothing);
  });

  testWidgets('dışarı dokununca kapanır', (tester) async {
    await open(tester, const Size(390, 844));
    for (final t in ['Etkinlikler', 'Sıralama', 'Posta', 'Arkadaşlar', 'Boy']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text('2'), findsNWidgets(2));
    await tester.tapAt(const Offset(60, 400));
    await settle(tester);
    expect(find.text('Posta'), findsNothing);
  });

  testWidgets('geri tuşu yalnız menüyü kapatır', (tester) async {
    await open(tester, const Size(390, 844));
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Posta'), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('satır ekranını açar', (tester) async {
    await open(tester, const Size(390, 844));
    await tester.tap(find.text('Sıralama'));
    await settle(tester);
    expect(find.byType(RankingScreen), findsOneWidget);
  });

  for (final s in sizes.entries) {
    testWidgets('açık menü taşmaz · ${s.key}', (tester) async {
      await open(tester, s.value, scale: 1.3);
      expect(tester.takeException(), isNull);
    });
  }
}
