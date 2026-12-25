import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/screens/credits_screen.dart';

void main() {
  Future<ScrollPosition> open(WidgetTester t, {bool still = false}) async {
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: L.localizationsDelegates,
        supportedLocales: L.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: child!,
        ),
        home: const CreditsScreen(),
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
}
