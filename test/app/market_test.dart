import 'package:flutter_test/flutter_test.dart';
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
      expect(day1.length, 5);
      final hero = day1.first;
      expect(hero.price, const TradeItem.akce());
      for (var i = 0; i < hero.limit; i++) {
        expect(await Shelves.instance.buy(hero), ShelfResult.ok);
      }
      expect(await Shelves.instance.buy(hero), ShelfResult.soldOut);
      expect(HeroShards.instance.shardsOf(hero.item.heroId!), 5);
      Shelves.clock = () => DateTime(2026, 12, 21, 9);
      expect(
        Shelves.instance.leftOf(Shelves.instance.today.first),
        Shelves.instance.today.first.limit,
      );
    },
  );

  test('raf takastan ucuz: 10 cevher rafta 250, takasta daha pahalı', () {
    expect(Market.costFor(akce, od, 10), greaterThan(250));
  });
}
