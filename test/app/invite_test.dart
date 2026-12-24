import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/sfx.dart';
import 'package:kam/app/friends/invite_screen.dart';
import 'package:kam/app/friends/invite_service.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/l10n/tx.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam_core/kam_core.dart' show PlayerData;

/// Davet ekranı her boyutta taşmadan çizilir; ödül düğmesi yalnız ulaşılan
/// ve alınmamış basamakta görünür; yoldaş hediyesi önsözü bekler. KAM_SHOTS=klasör ekran görüntüsü yazar.
void main() {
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
  tearDown(() => setAppLanguage('tr'));

  final info = InviteInfo.fromJson({
    'code': 'QZN3KQ',
    'count': 5,
    'can_use': true,
    'invited': [
      {'id': 'a', 'name': 'Ayaz', 'chapters': 4, 'linked': true},
      {'id': 'b', 'name': 'Aybüke', 'chapters': 2, 'linked': false},
      {'id': 'c', 'name': 'Kartal', 'chapters': 4, 'linked': false},
    ],
  });

  const sizes = {
    'kucuk_telefon': Size(320, 568),
    'telefon': Size(412, 1006),
    'fold': Size(690, 829),
    'tablet': Size(1280, 800),
  };

  for (final lang in ['tr', 'en']) {
    for (final z in sizes.entries) {
      testWidgets('davet $lang ${z.key}', (tester) async {
        setAppLanguage(lang);
        tester.view.physicalSize = Size(z.value.width, 2000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        GameServer.instance.debugSetData(
          PlayerData.fromJson({
            'story': {'done': 2, 'loot': 2},
            'invites': [1],
          }),
        );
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
              home: InviteScreen(demo: info),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        // 1 alındı; 3 ve 5 alınabilir.
        expect(find.text(tx('Al', 'Claim')), findsNWidgets(2));
        expect(find.byIcon(Icons.check), findsOneWidget);
        expect(find.text(tx('Sayıldı', 'Counted')), findsOneWidget);
        expect(find.text(tx('Önsöz 2/4', 'Prologue 2/4')), findsNWidgets(2));
        if (shots == null) return;
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 150)),
          );
          await tester.pump();
        }
        await tester.runAsync(() async {
          final box =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await box.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$shots/davet_${lang}_${z.key}.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
        });
      });
    }
  }
}
