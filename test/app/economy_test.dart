import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/economy/economy_rules.dart';
import 'package:kam/app/economy/loot.dart';
import 'package:kam/app/economy/toz_gear.dart';
import 'package:kam/app/economy/wallet.dart';
import 'package:kam/app/heroes/hero_collection.dart';
import 'package:kam/app/heroes/hero_health.dart';
import 'package:kam/app/heroes/hero_shards.dart';
import 'package:kam/app/heroes/kam_level.dart';
import 'package:kam/sandbox/heroes.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    HeroShards.instance.debugReset();
    Wallet.instance.debugReset();
    HeroCollection.instance.debugReset();
    await HeroShards.instance.load();
    await Wallet.instance.load();
  });

  test('yıldız bedelleri: 5×10, 5×20, 5×30 parça (toplam 300)', () {
    var total = 0;
    for (var s = 1; s <= EconomyRules.maxStars; s++) {
      total += EconomyRules.starShardCost(s);
    }
    expect(total, 300);
    expect(EconomyRules.starShardCost(5), 10);
    expect(EconomyRules.starShardCost(6), 20);
    expect(EconomyRules.starShardCost(11), 30);
  });

  test('kademe statı yıldızdan: 2. kademe +%20, 3. +%40, ek yıldız +%4', () {
    expect(Rules.tierStatFactor(1), 1);
    expect(Rules.tierStatFactor(2), closeTo(1.2, 1e-9));
    expect(Rules.tierStatFactor(3), closeTo(1.4, 1e-9));
    expect(Rules.tierStatFactor(3, bonusStars: 5), closeTo(1.6, 1e-9));
    expect(Rules.tierStatFactor(2, bonusStars: 5), closeTo(1.2, 1e-9));
  });

  test('kademe için yıldız + seviye + kam kapısı birlikte', () {
    expect(ownedTierFor(heroLevel: 50, kamLevel: 99, stars: 4), 1);
    expect(ownedTierFor(heroLevel: 50, kamLevel: 99, stars: 5), 2);
    expect(ownedTierFor(heroLevel: 19, kamLevel: 99, stars: 5), 1);
    expect(ownedTierFor(heroLevel: 50, kamLevel: 99, stars: 10), 3);
    expect(ownedTierFor(heroLevel: 49, kamLevel: 99, stars: 15), 2);
  });

  test('10 parça kahramanı açar, artan parça elde kalır', () async {
    final opened = HeroShards.instance.add({
      'bozkurt': 7,
    }, owned: HeroCollection.instance.owns);
    expect(opened, isEmpty);
    expect(HeroCollection.instance.owns('bozkurt'), isFalse);
    final opened2 = HeroShards.instance.add({
      'bozkurt': 5,
    }, owned: HeroCollection.instance.owns);
    expect(opened2, {'bozkurt'});
    expect(HeroCollection.instance.owns('bozkurt'), isTrue);
    expect(HeroShards.instance.shardsOf('bozkurt'), 2);
  });

  test('yıldız parça + akçe harcar, kademe yolu sırayla açılır', () async {
    final s = HeroShards.instance;
    s.add({'bozkurt': 10 + 60}, owned: (_) => false);
    await Wallet.instance.addAkce(100000);
    for (var i = 0; i < 5; i++) {
      expect(await s.fillStar('bozkurt', ownedTier: 1), isTrue);
    }
    expect(s.starsOf('bozkurt'), 5);
    expect(s.shardsOf('bozkurt'), 10);
    // 6. yıldız 3. kademe yolu: 2. kademe gerekir.
    expect(s.blockFor('bozkurt', ownedTier: 1), StarBlock.tierLocked);
    expect(s.blockFor('bozkurt', ownedTier: 2), StarBlock.shards);
    expect(
      Wallet.instance.akce,
      100000 -
          [1, 2, 3, 4, 5].fold(0, (a, i) => a + EconomyRules.starAkceCost(i)),
    );
  });

  test('kademe koşullar dolunca düğmeyle atlanır', () async {
    final s = HeroShards.instance;
    await s.debugSetStars('bozkurt', 5);
    expect(s.promotedOf('bozkurt'), 1);
    await s.promote('bozkurt', 2);
    expect(s.promotedOf('bozkurt'), 2);
    await s.promote('bozkurt', 1);
    expect(s.promotedOf('bozkurt'), 2);
  });

  test('parça rolü ağırlıkla seçilir: Önder nadir', () {
    final pool = [for (final h in sandboxHeroes) h.def];
    final rng = Random(7);
    final byRole = <Role, int>{};
    const n = 20000;
    for (var i = 0; i < n; i++) {
      final h = pickShardHero(rng, pool)!;
      byRole[h.role] = (byRole[h.role] ?? 0) + 1;
    }
    expect(byRole[Role.onder]! / n, closeTo(0.10, 0.02));
    expect(byRole[Role.vurucu]! / n, closeTo(0.30, 0.03));
  });

  test('ganimet: galibiyet daha çok, cevher yenilenin elementinden', () {
    final pool = [for (final h in sandboxHeroes) h.def];
    final win = rollLoot(
      rng: Random(1),
      won: true,
      pool: pool,
      defeated: [HeroElement.od, HeroElement.od, HeroElement.yel],
    );
    expect(win.shards.values.fold(0, (a, b) => a + b), EconomyRules.winShards);
    expect(win.akce, EconomyRules.winAkce);
    expect(win.ore.keys.toSet(), {HeroElement.od, HeroElement.yel});
    expect(win.ore[HeroElement.od]!, inInclusiveRange(2, 4));
    final loss = rollLoot(
      rng: Random(1),
      won: false,
      pool: pool,
      defeated: [HeroElement.od],
    );
    expect(loss.akce, EconomyRules.lossAkce);
    expect(loss.ore, isEmpty);
    final pvp = rollLoot(
      rng: Random(1),
      won: true,
      pool: pool,
      defeated: [HeroElement.od],
      pvp: true,
    );
    expect(pvp.akce, 150);
  });

  test('yıldız akçe bedelleri denge tablosuyla', () {
    int sum(int a, int b) => [
      for (var i = a; i <= b; i++) EconomyRules.starAkceCost(i),
    ].fold(0, (x, y) => x + y);
    expect(sum(1, 5), 2000);
    expect(sum(6, 10), 6000);
    expect(sum(11, 15), 15000);
    expect(EconomyRules.researchAkce(0), 500);
  });

  test('kristalle can doldurma dolacak can kadar', () {
    final h = HeroHealth.instance;
    var t = 1000000;
    h.now = () => t;
    h.fillAll();
    expect(h.healCost({'bozkurt': 300000}), 0);
    h.afterBattle({'bozkurt': (ratio: 0.5, maxHp: 300000)});
    // 150.000 eksik can, dakikada 150.000 dolum: 1 kristal.
    expect(h.healCost({'bozkurt': 300000}), 1);
    h.afterBattle({
      'bozkurt': (ratio: 0.1, maxHp: 300000),
      'tepegoz': (ratio: 0.1, maxHp: 300000),
    });
    // 540.000 eksik: 4 kristal; zaman geçtikçe azalır.
    expect(h.healCost({'bozkurt': 300000, 'tepegoz': 300000}), 4);
    t += 60 * 1000;
    expect(h.healCost({'bozkurt': 300000, 'tepegoz': 300000}), 2);
    h.fillAll();
  });

  group('takılan Töz', () {
    setUp(() {
      Wallet.instance.debugReset();
      TozForge.instance.debugReset();
    });

    test('üretim bedeli düşer, yetmezse üretilmez', () async {
      final r = gearById['gear_koz_yuregi']!;
      expect(await TozForge.instance.craft(r), isFalse);
      await Wallet.instance.addAkce(1500);
      await Wallet.instance.addOre({HeroElement.od: 25});
      expect(await TozForge.instance.craft(r), isTrue);
      expect(TozForge.instance.copiesOf(r.id), 1);
      expect(Wallet.instance.akce, 500);
      expect(Wallet.instance.oreOf(HeroElement.od), 5);
    });

    test('yalnız uyan kahramana, kademe kadar yuvaya, tek kopya', () async {
      final f = TozForge.instance;
      await Wallet.instance.addAkce(100000);
      await Wallet.instance.addOre({
        for (final e in HeroElement.values) e: 500,
      });
      final od = gearById['gear_koz_yuregi']!;
      final yer = gearById['gear_toprak_sesi']!;
      final ates = sandboxHeroes
          .firstWhere((h) => h.def.element == HeroElement.od)
          .def;
      final notOd = sandboxHeroes
          .firstWhere((h) => h.def.element != HeroElement.od)
          .def;
      await f.craft(od);
      expect(f.canEquip(notOd, od, ownedTier: 3), isFalse);
      expect(await f.equip(ates, od, ownedTier: 1), isTrue);
      // Aynı tarif ikinci kez takılmaz, boşta kopya da kalmadı.
      expect(f.canEquip(ates, od, ownedTier: 3), isFalse);
      expect(f.freeOf(od.id), 0);
      // 1. kademede tek yuva dolu.
      if (ates.team == Team.yer) {
        await f.craft(yer);
        expect(f.canEquip(ates, yer, ownedTier: 1), isFalse);
        expect(f.canEquip(ates, yer, ownedTier: 2), isTrue);
      }
      final s = f.applyStats(
        const Stats(hp: 1000, attack: 100, defense: 10),
        ates.id,
        1,
      );
      expect(s.attack, 106);
      await f.unequip(ates.id, od.id);
      expect(f.freeOf(od.id), 1);
    });

    test("takım Töz'ü savaşta 3. Töz olur", () async {
      final f = TozForge.instance;
      await Wallet.instance.addAkce(100000);
      await Wallet.instance.addOre({
        for (final e in HeroElement.values) e: 500,
      });
      final gok = gearById['gear_gok_oku']!;
      final h = sandboxHeroes.firstWhere((h) => h.def.team == Team.gok).def;
      await f.craft(gok);
      await f.equip(h, gok, ownedTier: 1);
      expect(f.gearOf(h.id, 1).manual?.id, 'gear_gok_oku');
    });
  });
}
