import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/economy/chests.dart';
import 'package:kam/app/economy/market.dart';
import 'package:kam/app/economy/shelves.dart';
import 'package:kam/app/economy/wallet.dart';
import 'package:kam/app/heroes/hero_collection.dart';
import 'package:kam/app/heroes/hero_shards.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    HeroShards.instance.debugReset();
    Wallet.instance.debugReset();
    HeroCollection.instance.debugReset();
    Market.researchCut = 0;
    Shelves.instance.debugReset();
    Chests.instance.debugReset();
    Shelves.clock = () => DateTime(2026, 12, 20, 13);
    await HeroShards.instance.load();
    await Wallet.instance.load();
  });

  const akce = TradeItem.akce();
  const od = TradeItem.ore(HeroElement.od);
  const sub = TradeItem.ore(HeroElement.sub);

  test('bedel %30: 7 Od cevheri 300 akçe, 1 Sub cevheri 2 Od', () {
    expect(Market.fee, closeTo(0.30, 1e-9));
    expect(Market.costFor(akce, od, 7), 300);
    expect(Market.costFor(od, sub, 1), 2);
    expect(Market.costFor(od, akce, 21), 1);
  });

  test('araştırma bedeli azaltır, en çok %10\'a', () {
    Market.researchCut = 0.10;
    expect(Market.fee, closeTo(0.20, 1e-9));
    expect(Market.costFor(akce, od, 8), 300);
    Market.researchCut = 0.5;
    expect(Market.fee, closeTo(0.10, 1e-9));
  });

  test('takas akçeyi düşer, cevheri ekler; yetmezse dokunmaz', () async {
    await Wallet.instance.addAkce(1000);
    expect(Market.maxFor(akce, od), 23);
    expect(await Market.trade(akce, od, 7), TradeResult.ok);
    expect(Wallet.instance.akce, 700);
    expect(Wallet.instance.oreOf(HeroElement.od), 7);
    expect(await Market.trade(akce, od, 100), TradeResult.notEnough);
    expect(Wallet.instance.akce, 700);
    expect(await Market.trade(od, od, 1), TradeResult.same);
  });

  test('parça alınca 10\'da kahraman açılır; parça verilebilir', () async {
    await Wallet.instance.addAkce(100000);
    final opened = <String>{};
    final shard = TradeItem.shard('tepegoz');
    expect(await Market.trade(akce, shard, 12, opened: opened), TradeResult.ok);
    expect(opened, {'tepegoz'});
    expect(HeroShards.instance.shardsOf('tepegoz'), 2);
    expect(await Market.trade(shard, akce, 100), TradeResult.ok);
    expect(HeroShards.instance.shardsOf('tepegoz'), 1);
  });

  test(
    'raflar: gün içinde sabit, sınır dolunca tükenir, ertesi gün yenilenir',
    () async {
      await Shelves.instance.load();
      await Wallet.instance.addAkce(100000);
      final day1 = Shelves.instance.today;
      expect(day1.length, 7);
      final hero = day1.firstWhere((o) => o.id == 'hero');
      expect(hero.price, const TradeItem.akce());
      for (var i = 0; i < hero.limit; i++) {
        expect(await Shelves.instance.buy(hero), ShelfResult.ok);
      }
      expect(await Shelves.instance.buy(hero), ShelfResult.soldOut);
      expect(HeroShards.instance.shardsOf(hero.item.heroId!), 5);
      Shelves.clock = () => DateTime(2026, 12, 21, 9);
      final next = Shelves.instance.today.firstWhere((o) => o.id == 'hero');
      expect(Shelves.instance.leftOf(next), next.limit);
    },
  );

  test('günlük sandık ücretsiz, günde bir; açınca akçe ve 5+1 parça', () async {
    await Shelves.instance.load();
    await Chests.instance.load();
    final daily = Shelves.instance.today.firstWhere(
      (o) => o.id == 'chestDaily',
    );
    expect(await Shelves.instance.buy(daily), ShelfResult.ok);
    expect(await Shelves.instance.buy(daily), ShelfResult.soldOut);
    expect(Chests.instance.countOf(ChestKind.daily), 1);
    final r = await Chests.instance.open(ChestKind.daily, rng: Random(3));
    expect(r, isNotNull);
    expect(Chests.instance.countOf(ChestKind.daily), 0);
    expect(Wallet.instance.akce, 300);
    expect(r!.shards.values.fold(0, (a, b) => a + b), 5);
    expect(r.choiceShards, 1);
    Chests.instance.grantChoice('tepegoz', r.choiceShards);
    expect(
      HeroShards.instance.shardsOf('tepegoz'),
      (r.shards['tepegoz'] ?? 0) + 1,
    );
    expect(await Chests.instance.open(ChestKind.daily), isNull);
  });

  test('değerli sandık kristalsiz alınamaz, kristalle alınır', () async {
    await Shelves.instance.load();
    final v = Shelves.instance.today.firstWhere((o) => o.id == 'chestValuable');
    var crystals = 0;
    Market.crystals = () => crystals;
    Market.spendCrystals = (n) {
      if (n > crystals) return false;
      crystals -= n;
      return true;
    };
    expect(await Shelves.instance.buy(v), ShelfResult.notEnough);
    crystals = 150;
    expect(await Shelves.instance.buy(v), ShelfResult.ok);
    expect(crystals, 50);
    expect(Chests.instance.countOf(ChestKind.valuable), 1);
  });

  test('raf takastan ucuz: 10 cevher rafta 250, takasta daha pahalı', () {
    expect(Market.costFor(akce, od, 10), greaterThan(250));
  });
}
