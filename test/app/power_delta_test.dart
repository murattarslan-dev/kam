import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/heroes/hero_collection.dart';
import 'package:kam/app/widgets/power_delta.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HeroCollection.instance.debugReset();
  });

  testWidgets('güç artınca ortada yeşil +fark belirip kaybolur', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: PowerDeltaLayer(child: SizedBox.expand())),
    );
    // Yükleme sırasındaki artış gösterilmez.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('+'), findsNothing);

    // Bildirim sahte saatte kurulan zamanlayıcıyı başlatsın diye beklenmez.
    HeroCollection.instance.grant('bozkurt').ignore();
    await tester.pump(PowerDeltaLayer.gather);
    await tester.pump(const Duration(milliseconds: 100));
    final shown = find.textContaining('+');
    expect(shown, findsOneWidget);
    expect(tester.widget<Text>(shown).style?.color, const Color(0xFF6FD08C));

    await tester.pump(PowerDeltaLayer.show);
    await tester.pump();
    expect(find.textContaining('+'), findsNothing);
  });
}
