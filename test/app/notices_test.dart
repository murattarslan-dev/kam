import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/sfx.dart';
import 'package:kam/app/chat/chat_service.dart';
import 'package:kam/app/chat/chat_unread.dart';
import 'package:kam/app/friends/dm_service.dart';
import 'package:kam/app/friends/friend_service.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/oba/oba_service.dart';
import 'package:kam/app/push/notice_prefs.dart';
import 'package:kam/app/push/notice_settings.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/app/widgets/kam_widgets.dart';

ChatMessage _msg(int id, {String from = 'p1'}) => ChatMessage(
  id: id,
  playerId: from,
  name: 'Kam$id',
  body: 'Selam',
  at: DateTime(2026, 12, 24),
);

/// Sohbet rozetleri ve bildirim ayarları (Murat 24 Ara). KAM_SHOTS=klasör
/// verilirse ekran görüntüsü yazar.
void main() {
  final shots = Platform.environment['KAM_SHOTS'];
  final unread = ChatUnread.instance;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
    await Sfx.instance.setEnabled(false);
    for (final (family, file) in const [
      ('Cinzel', 'assets/fonts/Cinzel.ttf'),
      ('NotoSans', 'assets/fonts/NotoSans.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(file))).load();
    }
  });

  // Sohbet Önsöz bitince açılır.
  setUp(
    () => GameServer.instance.debugUseLocal(
      state: {
        'story': {'done': 4},
      },
    ),
  );
  tearDown(() {
    unread.show(null);
    ChatService.messages.value = const [];
    ObaService.chat.value = const [];
    DmService.unread.value = const {};
    FriendService.blocked.value = const {};
    GameServer.instance.reset();
  });

  test('genel sohbet: eski mesaj sayılmaz, yeni sayılır, açınca biter', () {
    ChatService.messages.value = [_msg(1), _msg(2)];
    expect(unread.of(ChatBadge.general), 0);

    ChatService.messages.value = [_msg(1), _msg(2), _msg(3), _msg(4)];
    expect(unread.of(ChatBadge.general), 2);
    expect(unread.total, 2);

    unread.show(ChatBadge.general);
    expect(unread.of(ChatBadge.general), 0);
    // Açıkken gelen de görülmüştür.
    ChatService.messages.value = [..._list(1, 5)];
    unread.show(null);
    expect(unread.of(ChatBadge.general), 0);
  });

  test('boy sohbeti: sistem satırı ve engellenen sayılmaz', () {
    ObaService.chat.value = [_msg(100)];
    ObaService.chat.value = [
      _msg(100),
      _msg(101, from: ''),
      _msg(102, from: 'kotu'),
      _msg(103),
    ];
    expect(unread.of(ChatBadge.clan), 2);
    FriendService.blocked.value = const {'kotu': 'Kötü'};
    expect(unread.of(ChatBadge.clan), 1);
  });

  test('kapatılan rozet sayılmaz, ötekiler sayılır', () async {
    ChatService.messages.value = [_msg(200)];
    // Önceki testten kalan işaret: 200'e kadar görüldü sayılsın.
    unread
      ..show(ChatBadge.general)
      ..show(null);
    ChatService.messages.value = [_msg(200), _msg(201)];
    DmService.unread.value = const {'a': 2, 'b': 1};
    expect(unread.total, 4);

    await NoticePrefs.setBadge(ChatBadge.general, false);
    expect(unread.of(ChatBadge.general), 0);
    expect(unread.total, 3);
    await NoticePrefs.setBadge(ChatBadge.private, false);
    expect(unread.total, 0);
    await NoticePrefs.setBadge(ChatBadge.general, true);
    expect(unread.total, 1);
  });

  testWidgets('ayar ekranı: her tür ayrı kapanır', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(824, 2060);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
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
          home: const NoticeSettingsScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(
      find.byType(KamToggle),
      findsNWidgets(PushKind.values.length + ChatBadge.values.length),
    );
    // Sıra: önce telefon bildirimleri, sonra rozetler.
    final clanChat = find.byType(KamToggle).at(PushKind.clanChat.index);
    await tester.tap(clanChat);
    await tester.pump(const Duration(seconds: 1));
    expect(NoticePrefs.push(PushKind.clanChat), isFalse);
    expect(NoticePrefs.push(PushKind.private), isTrue);
    expect(NoticePrefs.badge(ChatBadge.clan), isTrue);

    final general = find.byType(KamToggle).at(PushKind.values.length);
    await tester.ensureVisible(general);
    await tester.tap(general);
    await tester.pump(const Duration(seconds: 1));
    expect(NoticePrefs.badge(ChatBadge.general), isFalse);

    if (shots != null) {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await box.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$shots/bildirim_ayarlari.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}

List<ChatMessage> _list(int from, int to) => [
  for (var i = from; i <= to; i++) _msg(i),
];
