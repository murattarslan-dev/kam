import 'package:kam_core/kam_core.dart' show PlayerData;
import 'package:kam/app/server/game_server.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/sfx.dart';
import 'package:kam/app/chat/chat_screen.dart';
import 'package:kam/app/friends/friend_service.dart';
import 'package:kam/app/friends/friends_screen.dart';
import 'package:kam/app/friends/invite_screen.dart';
import 'package:kam/app/friends/invite_service.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/oba/oba_screen.dart';
import 'package:kam/app/oba/oba_service.dart';
import 'package:kam/app/screens/profile_screen.dart';
import 'package:kam/app/screens/settings_screen.dart';
import 'package:kam/app/session.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam_account/kam_account.dart';

/// Oyuncunun yazdığı yazı her alanda zemininden okunur (22 Ara: geri
/// bildirim kutusu parşömende beyaz üstüne beyaz yazıyordu). Alanlara yazı
/// yazılır, çizilen ekrandan zeminin rengi ölçülür. KAM_SHOTS=klasör
/// verilirse ekran görüntülerini yazar.
void main() {
  // Sohbet, boy ve sıralama Önsöz bitince açılır.
  setUpAll(() => GameServer.instance.debugSetData(PlayerData()..storyDone = 4));
  final shots = Platform.environment['KAM_SHOTS'];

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

  const oba = Oba(
    id: 1,
    name: 'Gök Börüler',
    motto: 'Bozkırda tek yürek.',
    banner: 'bozkurt',
    joinMode: ObaJoinMode.basvuru,
    minPower: 5000,
    leaderId: 'p1',
    memberCount: 1,
  );
  final leader = ObaState(
    loaded: true,
    oba: oba,
    myRole: ObaRole.lider,
    members: [
      ObaMember(
        playerId: 'p1',
        name: 'Kam 1',
        power: 40000,
        role: ObaRole.lider,
        joinedAt: DateTime(2026, 12, 20),
      ),
    ],
  );
  Widget obaScreen(ObaState s) {
    ObaService.debugSet(s, me: 'p1');
    return const ObaScreen(demoHits: [oba]);
  }

  // Ekran → (açılışı, alanı açan düğme, beklenen alan sayısı).
  final cases = <String, (Widget Function(), Finder?, int)>{
    'geri_bildirim': (
      () => const SettingsScreen(),
      find.text('Geri bildirim gönder'),
      1,
    ),
    'ad_degistir': (
      () => const ProfileScreen(),
      find.byTooltip('Adı değiştir'),
      1,
    ),
    'hediye_kodu': (() => const ProfileScreen(), find.text('KOD GİR'), 1),
    'arkadas_ara': (
      () {
        FriendService.state.value = const FriendState(loaded: true);
        return const FriendsScreen();
      },
      null,
      1,
    ),
    'davet_kodu': (
      () => const InviteScreen(demo: InviteInfo(code: 'QZN3KQ', canUse: true)),
      null,
      1,
    ),
    'sohbet': (() => const ChatScreen(peerId: 'f1', peerName: 'Kam'), null, 1),
    'boy_ara': (() => obaScreen(const ObaState(loaded: true)), null, 1),
    'boy_ayarlari': (
      () => obaScreen(leader),
      find.textContaining('AYARLAR'),
      4,
    ),
    'boy_postasi': (() => obaScreen(leader), find.textContaining('POSTASI'), 2),
    'boya_davet': (() => obaScreen(leader), find.textContaining('DAVET'), 1),
  };

  for (final c in cases.entries) {
    testWidgets('${c.key}: yazılan yazı okunur', (tester) async {
      tester.view.physicalSize = const Size(412, 1006);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      final (screen, open, count) = c.value;
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: AppScope(
            session: AppSession(
              config: const AccountConfig(
                supabaseUrl: '',
                supabasePublishableKey: '',
                googleWebClientId: '',
              ),
            )..displayName = 'Kam1000',
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildKamTheme(),
              locale: const Locale('tr'),
              localizationsDelegates: L.localizationsDelegates,
              supportedLocales: L.supportedLocales,
              home: screen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      if (open != null) {
        await tester.ensureVisible(open.first);
        await tester.pump();
        await tester.tap(open.first);
        await tester.pump(const Duration(seconds: 1));
      }
      final fields = find.byType(EditableText);
      expect(fields, findsNWidgets(count));
      for (var i = 0; i < count; i++) {
        final number =
            tester.widget<EditableText>(fields.at(i)).keyboardType ==
            TextInputType.number;
        await tester.enterText(fields.at(i), number ? '5000' : 'Yazı');
      }
      // Görseller gerçek zamanda çözülür.
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }

      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      late ByteData px;
      late int width;
      await tester.runAsync(() async {
        final image = await box.toImage();
        width = image.width;
        px = (await image.toByteData())!;
        if (shots != null) {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$shots/${c.key}.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
        }
      });
      for (var i = 0; i < count; i++) {
        final field = tester.widget<EditableText>(fields.at(i));
        final r = tester.getRect(fields.at(i));
        // Zemin: alandaki piksellerin ortanca parlaklığı (yazı azınlıkta).
        final lum = <double>[
          for (var y = r.top.ceil(); y < r.bottom.floor(); y++)
            for (var x = r.left.ceil(); x < r.right.floor(); x++)
              Color.fromARGB(
                255,
                px.getUint8((y * width + x) * 4),
                px.getUint8((y * width + x) * 4 + 1),
                px.getUint8((y * width + x) * 4 + 2),
              ).computeLuminance(),
        ]..sort();
        final back = lum[lum.length ~/ 2];
        final ink = field.style.color!.computeLuminance();
        final (hi, lo) = ink > back ? (ink, back) : (back, ink);
        expect(
          (hi + 0.05) / (lo + 0.05),
          greaterThan(4.5),
          reason: '${c.key} $i. alanda yazı zemine karışıyor',
        );
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
