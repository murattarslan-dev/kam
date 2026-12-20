import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/sfx.dart';
import 'package:kam/app/audio/tap_sound.dart';
import 'package:kam/app/server/game_server.dart';

/// Ortak tıklama sesi: tıklanabilir her öğe bir kez ses verir; pasif
/// düğme, düz zemin ve QuietTap alanı vermez; kendi sesini çalan öğe
/// ikinci ses almaz.
void main() {
  setUp(() async {
    await GameServer.instance.debugUseLocal(
      state: {
        'settings': {'sfxEnabled': false},
      },
    );
    await Sfx.instance.load();
    Sfx.instance.applyServerSettings();
  });

  Future<int> tapCount(WidgetTester tester, Finder f) async {
    final before = Sfx.instance.lastPlayed;
    await tester.tap(f, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    return Sfx.instance.lastPlayed - before;
  }

  testWidgets('tıklama sesi', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (c, child) => TapSounds(child: child!),
        home: Scaffold(
          body: Column(
            children: [
              GestureDetector(onTap: () {}, child: const Text('düz')),
              TextButton(onPressed: () {}, child: const Text('malzeme')),
              const TextButton(onPressed: null, child: Text('pasif')),
              const Text('zemin'),
              QuietTap(
                child: GestureDetector(
                  onTap: () {},
                  child: const Text('sessiz'),
                ),
              ),
              GestureDetector(
                onTap: () => Sfx.instance.play(SfxSound.kartSec),
                child: const Text('kendi sesi'),
              ),
            ],
          ),
        ),
      ),
    );
    expect(await tapCount(tester, find.text('düz')), 1);
    expect(await tapCount(tester, find.text('malzeme')), 1);
    expect(await tapCount(tester, find.text('pasif')), 0);
    expect(await tapCount(tester, find.text('zemin')), 0);
    expect(await tapCount(tester, find.text('sessiz')), 0);
    expect(await tapCount(tester, find.text('kendi sesi')), 1);
  });
}
