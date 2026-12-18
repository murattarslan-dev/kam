import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/sandbox/bot_profiles.dart';
import 'package:kam_engine/kam_engine.dart';

void main() {
  testWidgets('rakip kurma: hazır seçilir, çubuk oynayınca Özel olur', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    BotChoice? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildKamTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  result = await showBotPicker(context, BotChoice.fallback),
              child: const Text('aç'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Kaldırılan hazırlar yok.
    expect(find.text('MUCİZECİ'), findsNothing);
    expect(BotPreset.values, hasLength(4));

    await tester.tap(find.text('AKINCI'));
    await tester.pump();
    expect(find.textContaining('AKINCI · USTA'), findsOneWidget);

    // Çift dokunuş ilk çubuğu ortaya alır: Akıncı artık Özel.
    final label = find.text('Evrimci');
    await tester.dragUntilVisible(
      label,
      find.byType(ListView),
      const Offset(0, -80),
    );
    await tester.pumpAndSettle();
    // Oluk etiketin hemen altında; ortası ekranın ortası.
    final track = Offset(160, tester.getRect(label).bottom + 20);
    await tester.tapAt(track);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(track);
    await tester.pumpAndSettle();
    expect(find.textContaining('ÖZEL · USTA'), findsOneWidget);

    await tester.tap(find.textContaining('ÖZEL · USTA'));
    await tester.pumpAndSettle();
    expect(result?.preset, isNull);
    expect(result?.personality.evolveVsSave, 0);
    expect(result?.personality.healVsAttack, 1);
  });
}
