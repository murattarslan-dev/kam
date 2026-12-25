import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/credit_supporters.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/screens/credits_screen.dart';

void main() {
  Future<ScrollPosition> open(
    WidgetTester t, {
    bool still = false,
    List<CreditSupporter> supporters = const [],
    Future<Map<String, String>> Function(List<String> ids)? fetchNames,
  }) async {
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: L.localizationsDelegates,
        supportedLocales: L.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: child!,
        ),
        home: CreditsScreen(
          key: UniqueKey(),
          supporters: supporters,
          fetchNames: fetchNames ?? (_) async => const {},
        ),
      ),
    );
    await t.pump();
    return t.state<ScrollableState>(find.byType(Scrollable).first).position;
  }

  testWidgets('jenerik kendiliğinden akar, dokununca durur, sonra sürer', (
    t,
  ) async {
    final pos = await open(t);
    Future<void> run(int seconds) async {
      for (var i = 0; i < seconds * 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await run(6);
    expect(pos.pixels, greaterThan(50));

    final finger = await t.startGesture(const Offset(300, 400));
    final held = pos.pixels;
    await run(5);
    expect(pos.pixels, held);

    await finger.up();
    await run(2);
    expect(pos.pixels, held);
    await run(4);
    expect(pos.pixels, greaterThan(held));
  });

  testWidgets('hareketi azalt açıksa durur', (t) async {
    final pos = await open(t, still: true);
    await t.pump(const Duration(seconds: 10));
    expect(pos.pixels, 0);
  });

  testWidgets('geri bildirim verenler yalnız liste doluyken görünür', (
    t,
  ) async {
    const tuner = CreditSupporter(
      name: 'Deneme',
      tr: 'Bir hatayı buldu.',
      en: 'Found a bug.',
    );
    // Sayfa uzun; hepsi kurulsun diye yüksek ekran.
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(800, 6000);
    addTearDown(t.view.reset);
    await open(t, still: true);
    expect(find.text('Mehmet Ali Börekçi'), findsOneWidget);
    expect(find.text('Deneme'), findsNothing);
    await open(t, still: true, supporters: [tuner]);
    expect(find.text('Deneme'), findsOneWidget);
  });

  testWidgets('oyuncunun güncel adı görünür, okunamazsa kayıtlı adı', (
    t,
  ) async {
    const player = CreditSupporter(
      name: 'Eski Ad',
      playerId: 'p1',
      tr: 'Bir hatayı buldu.',
      en: 'Found a bug.',
    );
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(800, 6000);
    addTearDown(t.view.reset);

    Future<void> check(
      Future<Map<String, String>> Function(List<String>) fetch,
      String expected,
    ) async {
      await open(t, still: true, supporters: [player], fetchNames: fetch);
      await t.pump();
      expect(find.text(expected), findsOneWidget);
    }

    await check((ids) async => {ids.single: 'Yeni Ad'}, 'Yeni Ad');
    await check((_) async => const {}, 'Eski Ad');
    await check((_) async => throw Exception('bağlantı yok'), 'Eski Ad');
  });
}
