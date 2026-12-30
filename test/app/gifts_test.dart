import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/sfx.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/screens/profile_screen.dart';
import 'package:kam/app/screens/settings_screen.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/session.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/app/widgets/kam_widgets.dart';
import 'package:kam_account/kam_account.dart';
import 'package:kam_core/kam_core.dart';

/// Edge işlevinin hediye kodu ve bağlama eylemlerini bellekte cevaplar.
class _FakeServer implements GameBackend {
  Map<String, Object?> state = PlayerData().toJson();
  final used = <String>{};

  @override
  Future<Map<String, Object?>> send(
    String action,
    Map<String, Object?> args,
  ) async {
    var rule = action;
    var a = args;
    if (action == 'code_redeem') {
      if (args['code'] != 'TEPEGOZ111') return {'error': 'bad_code'};
      if (!used.add('TEPEGOZ111')) return {'error': 'used'};
      rule = 'prize_grant';
      a = {
        'prize': {
          'heroes': {'tepegoz': 10},
        },
      };
    } else if (action == 'link_reward') {
      a = {'linked': true};
    }
    final out = handleAction(
      state: state,
      action: rule,
      args: a,
      now: 0,
      seed: 1,
    );
    if (out.error != null) return {'error': out.error};
    state = out.data.toJson();
    return {'state': state, 'result': out.result, 'now': 0};
  }
}

class _Session extends AppSession {
  _Session(this.linked)
    : super(
        config: const AccountConfig(
          supabaseUrl: '',
          supabasePublishableKey: '',
          googleWebClientId: 'x',
        ),
      ) {
    displayName = 'Kam1000';
  }

  final bool linked;

  @override
  bool get isGuest => !linked;

  @override
  Set<LinkProvider> get linkedProviders => {if (linked) LinkProvider.google};
}

/// KAM_SHOTS=klasör verilirse ekran görüntülerini yazar.
void main() {
  final shots = Platform.environment['KAM_SHOTS'];
  final key = GlobalKey();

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

  Future<void> open(
    WidgetTester tester, {
    required bool linked,
    Widget home = const ProfileScreen(),
  }) async {
    tester.view.physicalSize = const Size(824, 2012);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await GameServer.instance.attach(_FakeServer());
    addTearDown(GameServer.instance.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: AppScope(
          session: _Session(linked),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildKamTheme(),
            locale: const Locale('tr'),
            localizationsDelegates: L.localizationsDelegates,
            supportedLocales: L.supportedLocales,
            home: home,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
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
      File('$shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  Future<void> redeem(
    WidgetTester tester,
    String code, {
    bool reward = false,
  }) async {
    final button = find.text('KOD GİR');
    await tester.scrollUntilVisible(
      button,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(EditableText), code);
    await tester.pump();
    if (reward) await shot(tester, 'kod_gir');
    await tester.tap(find.text('KULLAN'));
    // Hata notu birkaç saniyede kapanır, ödül açılışı 2,4 sn sürer.
    for (var i = 0; i < (reward ? 40 : 12); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('kod: parçalar gelir, ikinci kez kullanılamaz', (tester) async {
    await open(tester, linked: false);
    await redeem(tester, 'YANLIS');
    expect(find.text('Böyle bir kod yok.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));

    await redeem(tester, 'TEPEGOZ111', reward: true);
    expect(GameServer.instance.data.shardsOf('tepegoz'), 10);
    expect(GameServer.instance.data.owns('tepegoz'), isFalse);
    expect(find.text('+10'), findsOneWidget);
    expect(find.textContaining('Tepegöz'), findsWidgets);
    await shot(tester, 'kod_odul');
    await tester.tap(find.text('TAMAM'));
    await tester.pump(const Duration(seconds: 1));

    await redeem(tester, 'TEPEGOZ111');
    expect(find.text('Bu kodu zaten kullandın.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('bağlı hesap ödülünü bir kez alır', (tester) async {
    await open(tester, linked: true);
    final claim = find.textContaining('ÖDÜLÜNÜ AL');
    await tester.scrollUntilVisible(
      claim,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(claim);
    await tester.pump();
    await shot(tester, 'bagli_hesap');
    await tester.tap(claim);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(GameServer.instance.data.crystals, linkPrize.crystals);
    await tester.tap(find.text('TAMAM'));
    await tester.pump(const Duration(seconds: 1));
    expect(claim, findsNothing);
    await close(tester);
  });

  testWidgets('misafire bağlama ödülü düğmede gösterilir', (tester) async {
    await open(tester, linked: false);
    final button = find.text('GOOGLE İLE BAĞLA');
    await tester.scrollUntilVisible(
      button,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(button);
    await tester.pump();
    expect(
      find.descendant(
        of: find.widgetWithText(KamButton, 'GOOGLE İLE BAĞLA'),
        matching: find.text('+${linkPrize.crystals}'),
      ),
      findsOneWidget,
    );
    await shot(tester, 'misafir');
    await close(tester);
  });

  testWidgets('iOS uygulamasında kod girişi yok', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await open(tester, linked: false);
    await tester.scrollUntilVisible(
      find.text('GOOGLE İLE BAĞLA'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('KOD GİR'), findsNothing);
    await close(tester);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('hesap silme profilde değil, ayarların en altında', (
    tester,
  ) async {
    await open(tester, linked: true);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -5000));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Gizlilik politikası'), findsOneWidget);
    expect(find.text('Hesabı sil'), findsNothing);
    await shot(tester, 'profil_alt');
    await close(tester);

    await open(tester, linked: true, home: const SettingsScreen());
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Hesabı sil').hitTestable(), findsNothing);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -5000));
    await tester.pump(const Duration(seconds: 1));
    final delete = find.text('Hesabı sil');
    expect(delete.hitTestable(), findsOneWidget);
    await shot(tester, 'ayarlar_alt');

    // Tek dokunuş silmez, önce sorar.
    await tester.tap(delete);
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Bu işlem geri alınamaz.'), findsOneWidget);
    await shot(tester, 'onay');
    await close(tester);
  });
}
