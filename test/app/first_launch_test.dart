import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/music.dart';
import 'package:kam/app/kam_app.dart';
import 'package:kam/app/screens/home_screen.dart';
import 'package:kam/app/server/battle_room.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/session.dart';
import 'package:kam/app/story/story_player.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam/sandbox/status_info.dart';
import 'package:kam_account/kam_account.dart';

/// Hesap açılmış gibi hazır olan oturum.
class _ReadySession extends AppSession {
  _ReadySession()
    : super(
        config: const AccountConfig(
          supabaseUrl: '',
          supabasePublishableKey: '',
          googleWebClientId: '',
        ),
      ) {
    locale = const Locale('tr');
    displayName = 'Kam1';
  }

  /// Google'la girince geçilecek hesabın verisi; null: kayıtlı oyun yok.
  Map<String, Object?>? existing;
  int links = 0;

  @override
  bool get canLinkGoogle => true;

  @override
  Future<LinkResult> link(
    LinkProvider provider,
    Future<bool> Function() confirmSwitch, {
    GoogleButtonPrompt? googlePrompt,
  }) async {
    links++;
    final state = existing;
    if (state == null) return const Linked();
    expect(await confirmSwitch(), isTrue);
    // Geçiş sırasında oyun verisi sıfırlanır; açılış yeniden okur.
    GameServer.instance.reset();
    return const AlreadyLinkedElsewhere(
      ProviderCredential(provider: LinkProvider.google, idToken: ''),
    );
  }

  @override
  Future<void> start() async {
    if (links > 0 && existing != null) {
      await GameServer.instance.debugUseLocal(state: existing);
    }
    step = BootStep.ready;
    notifyListeners();
  }
}

/// Oyunun ilk açılışı Önsöz 1. bölümdür ve bitmeden çıkılamaz (Murat
/// 24 Ara).
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) => Completer<Object?>().future,
        );
    // Reklam eklentisi de yok (ana sayfa reklamı hazırlar).
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(
          'plugins.flutter.io/google_mobile_ads/ump',
          (_) => Completer<ByteData?>().future,
        );
    await UiAssets.load();
  });
  setUp(() {
    // Önceki testin sahte zamanında yüklenen dosyalar yeniden okunsun.
    rootBundle.clear();
    SeenStatuses.debugSet({});
    addTearDown(() => SeenStatuses.debugSet(null));
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<_ReadySession> launch(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    final session = _ReadySession();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(KamApp(session: session));
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    return session;
  }

  Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    // Menü müziğinin zamanlayıcısı testten sonraya kalmasın.
    unawaited(Music.instance.playOrSilence(null));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  }

  final storyClose = find.byTooltip('Hikayeden çık');

  /// Ekrana dokunarak [until] görünene dek satırları geçer.
  Future<void> tapUntil(WidgetTester tester, Finder until) async {
    for (var i = 0; i < 200 && until.evaluate().isEmpty; i++) {
      await tester.tapAt(const Offset(195, 330));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await settle(tester);
    expect(until, findsOneWidget);
  }

  void popBattle(WidgetTester tester, bool won) =>
      Navigator.of(tester.element(find.byType(BattleScreen))).pop(won);

  testWidgets('yeni oyuncu 1. bölüme girer, bitirmeden çıkamaz', (
    tester,
  ) async {
    await GameServer.instance.debugUseLocal();
    await launch(tester);
    expect(find.byType(StoryPlayer), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(storyClose, findsNothing);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(StoryPlayer), findsOneWidget);

    // Yenilgi bölümü kapatmaz: savaş yeniden açılır.
    await tapUntil(tester, find.byType(BattleScreen));
    popBattle(tester, false);
    await settle(tester);
    expect(find.byType(BattleScreen), findsNothing);
    await tester.tap(find.text('YENİDEN DENE'));
    await settle(tester);
    expect(find.byType(BattleScreen), findsOneWidget);
    expect(GameServer.instance.data.storyDone, 0);

    popBattle(tester, true);
    await settle(tester);
    await tapUntil(tester, find.text('SONRAKİ BÖLÜM'));
    expect(GameServer.instance.data.storyDone, 1);
    expect(storyClose, findsOneWidget);
    await tester.tap(storyClose);
    await settle(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(StoryPlayer), findsNothing);
    await close(tester);
  });

  testWidgets('yarım kalan ilk savaş sorulmadan sürer', (tester) async {
    await GameServer.instance.debugUseLocal();
    await tester.runAsync(
      () => BattleRoom.start({'kind': 'story', 'story': 'p1_yilki'}),
    );
    await launch(tester);
    expect(find.text('Yarım kalan savaş'), findsNothing);
    expect(find.byType(BattleScreen), findsOneWidget);
    expect(GameServer.instance.localBattles, hasLength(1));
    await close(tester);
  });

  testWidgets('1. bölümü bitirmiş oyuncu doğrudan ana sayfaya geçer', (
    tester,
  ) async {
    await GameServer.instance.debugUseLocal(
      state: {
        'story': {'done': 1, 'loot': 1},
      },
    );
    await launch(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(StoryPlayer), findsNothing);
    await close(tester);
  });

  testWidgets('Hesabım var: kayıtlı oyuna geçince ana sayfa açılır', (
    tester,
  ) async {
    await GameServer.instance.debugUseLocal();
    final session = await launch(tester, size: const Size(320, 568));
    session.existing = {
      'story': {'done': 5, 'loot': 5},
    };
    await tester.tap(find.text('Hesabım var'));
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(GameServer.instance.data.storyDone, 5);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(StoryPlayer), findsNothing);
    await close(tester);
  });

  testWidgets('Hesabım var: kayıtlı oyun yoksa bölüm sürer', (tester) async {
    await GameServer.instance.debugUseLocal();
    final session = await launch(tester);
    await tester.tap(find.text('Hesabım var'));
    await settle(tester);
    expect(session.links, 1);
    expect(find.textContaining('kayıtlı oyun yok'), findsOneWidget);
    expect(find.byType(StoryPlayer), findsOneWidget);
    expect(storyClose, findsNothing);
    await close(tester);
  });
}
