import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/heroes/hero_bond.dart';
import 'package:kam/app/heroes/kam_level.dart';
import 'package:kam_core/kam_core.dart' show BattleUnitResult, PlayerData;
import 'package:kam_engine/kam_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Kam seviyesi', () {
    test('basamaklar doğrusal, sonu yok', () {
      expect(kamXpToNext(1), 3000);
      expect(kamXpToNext(2), 3600);
      expect(kamXpForLevel(3), 6600);
      expect(kamLevelForXp(6599), 2);
      expect(kamLevelForXp(6600), 3);
      expect(kamLevelForXp(kamXpForLevel(500)), 500);
    });

    test('kademe kapısı: kahraman ve kam seviyesi birlikte', () {
      expect(ownedTierFor(heroLevel: 20, kamLevel: 19), 1);
      expect(ownedTierFor(heroLevel: 20, kamLevel: 20), 2);
      expect(ownedTierFor(heroLevel: 50, kamLevel: 49), 2);
      expect(ownedTierFor(heroLevel: 50, kamLevel: 50), 3);
      expect(ownedTierFor(heroLevel: 5, kamLevel: 300), 1);
    });

    test('mertebeler ve yıldızlar', () {
      expect(mertebeFor(1).name, 'Er');
      expect(mertebeFor(24).name, 'Alp');
      expect(mertebeFor(25).name, 'Batur');
      expect(mertebeFor(400).name, 'Ulu Kam');
      expect(mertebeStars(229), 0);
      expect(mertebeStars(280), 1);
      expect(nextMertebe(1)!.name, 'Alp');
      expect(nextMertebe(230), isNull);
    });

    test('kam takım havuzunun beşte birini alır', () {
      expect(kamGainFromPool(6000), 1200);
    });
  });

  group('Uyum', () {
    test('mizaç: sadık yavaş düşer ve 30 tabanı var, asi iki kat', () {
      expect(applyBondDelta(50, -10, Temperament.dengeli), 40);
      expect(applyBondDelta(50, -10, Temperament.sadik), 45);
      expect(applyBondDelta(32, -10, Temperament.sadik), 30);
      expect(applyBondDelta(25, -10, Temperament.sadik), 25);
      expect(applyBondDelta(50, -10, Temperament.asi), 30);
      expect(applyBondDelta(5, -10, Temperament.asi), 0);
      expect(applyBondDelta(99, 3, Temperament.asi), 100);
    });

    test('etkiler: 30 altı söz dinlememe, 70 üstü stat', () {
      expect(disobeyChanceFor(30), 0);
      expect(disobeyChanceFor(29.999), closeTo(0.05, 1e-3));
      expect(disobeyChanceFor(0), closeTo(0.35, 1e-9));
      expect(bondStatFactor(70), 1);
      expect(bondStatFactor(100), closeTo(1.10, 1e-9));
    });

    test('savaş: sahaya çıkan +2 (+1 galibiyet), yedek düşmez; '
        'götürülmeyen günde 1 düşer', () {
      final d = PlayerData()
        ..ensureBond(['merkut', 'abra', 'huma', 'tulpar'], 0);
      final r = d.applyBattle(
        team: const [
          BattleUnitResult(
            heroId: 'merkut',
            score: 100,
            fought: true,
            alive: true,
            hpRatio: 1,
          ),
          BattleUnitResult(
            heroId: 'abra',
            score: 0,
            fought: false,
            alive: true,
            hpRatio: 1,
          ),
        ],
        won: true,
        defeated: const [],
        pvp: false,
        rng: Random(1),
        now: 0,
      );
      expect(
        (r.heroes['merkut']!.bondBefore, r.heroes['merkut']!.bondAfter),
        (50, 53),
      );
      expect(
        (r.heroes['abra']!.bondBefore, r.heroes['abra']!.bondAfter),
        (50, 50),
      );
      const t = 3 * Duration.millisecondsPerDay;
      expect(d.bondOf('merkut', t), closeTo(50, 1e-9)); // dengeli
      expect(d.bondOf('tulpar', t), closeTo(44, 1e-9)); // asi
      expect(d.bondOf('huma', t), closeTo(48.5, 1e-9)); // sadık
    });
  });

  group('Can', () {
    test('kalan canla çıkar, saniyede 2500 dolar', () {
      final d = PlayerData()..health['a'] = (50000, 0);
      expect(d.hpOf('a', 100000, 0), 50000);
      expect(d.hpOf('a', 100000, 4000), 60000);
      expect(d.timeToFull('a', 100000, 4000), const Duration(seconds: 16));
      expect(d.hpOf('a', 100000, 60000), 100000);
    });

    test('ölen 1 sn sonra 2500 canla dirilir; reklam doldurur', () {
      final d = PlayerData()..granted.add('bozkurt');
      d.applyBattle(
        team: const [
          BattleUnitResult(
            heroId: 'bozkurt',
            score: 0,
            fought: true,
            alive: false,
            hpRatio: 0,
          ),
        ],
        won: false,
        defeated: const [],
        pvp: false,
        rng: Random(1),
        now: 0,
      );
      final m = d.maxHp(Roster.bozkurt, 0);
      expect(d.hpOf('bozkurt', m, 0), 0);
      expect(d.hpOf('bozkurt', m, 1000), 2500);
      expect(d.hpOf('bozkurt', m, 2000), 5000);
      d.health.remove('bozkurt');
      expect(d.hpOf('bozkurt', m, 2000), m);
    });
  });
}
