import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/heroes/hero_xp.dart';

void main() {
  test('yarısı eşit (girmeyen yedek dahil), yarısı katkı payına göre', () {
    final g = allocateXp([
      const XpEntrant(heroId: 'a', score: 300000, level: 5),
      const XpEntrant(heroId: 'b', score: 100000, level: 5),
      const XpEntrant(heroId: 'c', score: 0, level: 5),
      const XpEntrant(heroId: 'd', score: 0, level: 5),
      const XpEntrant(heroId: 'e', score: -200, level: 5),
    ], pool: 300);
    expect(g['a']!.equal, 30);
    expect(g['c']!.equal, 30);
    expect(g['a']!.contribution, 113);
    expect(g['b']!.contribution, 38);
    expect(g['c']!.contribution, 0);
    expect(g['e']!.total, 30); // eksi puan 0 sayılır
    expect(g.values.every((x) => x.catchUp == 0), isTrue);
  });

  test('ortalamanın altındaki seviyeye seviye başına +%10, en fazla %50', () {
    final g = allocateXp([
      const XpEntrant(heroId: 'hi', score: 0, level: 20),
      const XpEntrant(heroId: 'lo', score: 0, level: 2),
      const XpEntrant(heroId: 'mid', score: 0, level: 9),
    ], pool: 300);
    // ortalama 10,33: lo 8 seviye altta → tavan %50; mid 1 seviye → %10.
    expect(g['lo']!.catchUp, 50);
    expect(g['mid']!.catchUp, 10);
    expect(g['hi']!.catchUp, 0);
  });

  test('havuz takımın toplam katkı puanı kadar (eksi 0 sayılır)', () {
    final g = allocateXp([
      const XpEntrant(heroId: 'a', score: 300000, level: 1),
      const XpEntrant(heroId: 'b', score: 100000, level: 1),
      const XpEntrant(heroId: 'c', score: -50000, level: 1),
      const XpEntrant(heroId: 'd', score: 0, level: 1),
    ]);
    expect(g.values.fold(0, (a, x) => a + x.total), 7000);
    expect(g['d']!.total, 875);
    expect(g['a']!.total, 875 + 2625);
  });

  test('seviye eğrisi: 5000, sonra ×1,095; 50. seviyede durur', () {
    expect(xpToNext(1), 5000);
    expect(xpToNext(2), 5475);
    expect(levelForXp(4999), 1);
    expect(levelForXp(5000), 2);
    expect(levelForXp(10475), 3);
    expect(xpForLevel(3), 10475);
    expect(xpToNext(XpRules.maxLevel), 0);
    expect(levelForXp(1 << 40), XpRules.maxLevel);
    expect(levelProgress(1 << 40), 1);
  });

  test('kademe eşikleri: 20. seviye 2. kademe, 50. seviye 3. kademe', () {
    expect(tierForLevel(1), 1);
    expect(tierForLevel(19), 1);
    expect(tierForLevel(20), 2);
    expect(tierForLevel(49), 2);
    expect(tierForLevel(50), 3);
  });

  test('seviye statlara +%2 (50. seviye ×1,98)', () {
    expect(levelStatFactor(1), 1.0);
    expect(levelStatFactor(6), closeTo(1.10, 1e-9));
    expect(levelStatFactor(50), closeTo(1.98, 1e-9));
    expect(levelStatFactor(80), closeTo(1.98, 1e-9));
  });
}
