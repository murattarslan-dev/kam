import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam/sandbox/heroes.dart';
import 'package:kam_engine/kam_engine.dart';

/// Savaş ekranı telefonlarda, katlanabilirlerde (kapalı/açık) ve
/// tabletlerde taşmadan açılır; kart görünümü ve hedef şeridi de sığar.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
  });

  const sizes = {
    'küçük telefon': Size(320, 568),
    'telefon': Size(390, 844),
    'Fold dış ekran': Size(344, 882),
    'Fold açık dikey': Size(690, 829),
    'Fold açık yatay': Size(829, 690),
    'Flip': Size(412, 1006),
    'tablet dikey': Size(800, 1280),
    'tablet yatay': Size(1280, 800),
  };

  BattleSetup setup() {
    SideSetup side(List<String> ids) => SideSetup(
      field: [
        for (final id in ids.take(3))
          UnitSetup(def: currentDef(id), ownedTier: 2),
      ],
      bench: [
        for (final id in ids.skip(3))
          UnitSetup(def: currentDef(id), ownedTier: 2),
      ],
      miracles: MiracleId.values.toSet(),
    );
    return BattleSetup(
      mode: BattleMode.friendly,
      seed: 7,
      firstSide: Side.a,
      a: side(['bozkurt', 'tulpar', 'semruk', 'huma', 'merkut']),
      b: side(['alKarisi', 'tepegoz', 'sahmeran', 'yelbegen', 'abra']),
    );
  }

  for (final e in sizes.entries) {
    testWidgets('savaş ekranı ${e.key} ${e.value}', (tester) async {
      tester.view.physicalSize = e.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: BattleScreen(setup: setup(), vsBot: false)),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Kart'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.textContaining('TULPAR').first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.textContaining('AL KARISI').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('SALDIR'), findsOneWidget);
      await tester.tap(find.text('Arena'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      // Ekrandan çıkarken açık zamanlayıcı kalmasın.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }
}
