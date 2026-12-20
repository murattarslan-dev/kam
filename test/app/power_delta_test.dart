import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam_core/kam_core.dart' show PlayerData;
import 'package:kam/app/widgets/power_delta.dart';

void main() {
  setUp(() async {
    await GameServer.instance.debugUseLocal();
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
    // Sunucudan yeni veri gelir (ör. 10 parça birikip kahraman açıldı).
    GameServer.instance.debugSetData(
      PlayerData.fromJson({
        'granted': ['bozkurt'],
      }),
    );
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
