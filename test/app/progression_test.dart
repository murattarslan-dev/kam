import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/heroes/hero_bond.dart';
import 'package:kam/app/heroes/hero_health.dart';
import 'package:kam/app/heroes/kam_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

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
      final b = HeroBond.instance;
      var t = 0;
      b.now = () => t;
      b.ensure(['x', 'y', 'idle', 'tulpar']);
      final r = b.afterBattle(team: ['x', 'y'], fought: {'x'}, won: true);
      expect(r['x'], (50, 53));
      expect(r['y'], (50, 50));
      t = 3 * Duration.millisecondsPerDay;
      expect(b.scoreOf('idle'), closeTo(47, 1e-9));
      expect(b.scoreOf('tulpar'), closeTo(44, 1e-9)); // asi
      expect(b.scoreOf('x'), closeTo(50, 1e-9));
    });
  });

  group('Can', () {
    test('kalan canla çıkar, saniyede 2500 dolar', () {
      final h = HeroHealth.instance;
      var t = 0;
      h.now = () => t;
      h.afterBattle({'a': (ratio: 0.5, maxHp: 100000)});
      expect(h.hpOf('a', 100000), 50000);
      t = 4000;
      expect(h.hpOf('a', 100000), 60000);
      expect(h.timeToFull('a', 100000), const Duration(seconds: 16));
      t = 60000;
      expect(h.hpOf('a', 100000), 100000);
    });

    test('ölen 1 sn sonra 2500 canla dirilir; reklam/kristal doldurur', () {
      final h = HeroHealth.instance;
      var t = 0;
      h.now = () => t;
      h.afterBattle({
        'd': (ratio: 0, maxHp: 100000),
        'e': (ratio: 0.1, maxHp: 100000),
      });
      expect(h.hpOf('d', 100000), 0);
      t = 1000;
      expect(h.hpOf('d', 100000), 2500);
      t = 2000;
      expect(h.hpOf('d', 100000), 5000);
      h.fill('d');
      expect(h.hpOf('d', 100000), 100000);
      h.fillAll();
      expect(h.hpOf('e', 100000), 100000);
    });
  });
}
