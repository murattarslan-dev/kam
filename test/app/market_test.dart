import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/economy/market.dart';
import 'package:kam/app/economy/shelves.dart';
import 'package:kam/app/economy/wallet.dart';
import 'package:kam/app/heroes/hero_shards.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam_core/kam_core.dart' show TradeRules, storyChapterIds;
import 'package:kam_engine/kam_engine.dart';

/// Pazar ekranının yüzleri sunucu eylemleriyle çalışır; testte aynı
/// kurallar bellekte (LocalGameBackend) koşar.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var t = DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch;

  Future<void> start({int akce = 0, List<String> research = const []}) async {
    t = DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch;
    GameServer.instance.debugClock = () => t;
    await GameServer.instance.debugUseLocal(
      state: {
        'akce': akce,
        'research': research,
        // Bölüm ganimetleri alınmış: envanter boş başlar.
        'story': {
          'done': storyChapterIds.length,
          'loot': storyChapterIds.length,
        },
      },
      clock: () => t,
    );
  }

  const akce = TradeItem.akce();
  const od = TradeItem.ore(HeroElement.od);
  const sub = TradeItem.ore(HeroElement.sub);

  test('bedel %30: 7 Od cevheri 300 akçe, 1 Sub cevheri 2 Od', () async {
    await start();
    expect(Market.fee, closeTo(0.30, 1e-9));
    expect(Market.costFor(akce, od, 7), 300);
    expect(Market.costFor(od, sub, 1), 2);
    expect(Market.costFor(od, akce, 21), 1);
  });

  test('Hayat Ağacı Pazarlık dalları bedeli %10\'a indirir', () async {
    await start(research: ['govde_pazar_1']);
    expect(Market.fee, closeTo(0.20, 1e-9));
    expect(Market.costFor(akce, od, 8), 300);
    await start(research: ['govde_pazar_1', 'govde_pazar_2']);
    expect(Market.fee, closeTo(0.10, 1e-9));
    expect(TradeRules.feeWith(0.5), closeTo(0.10, 1e-9));
  });

  test('takas akçeyi düşer, cevheri ekler; yetmezse dokunmaz', () async {
    await start(akce: 1000);
    expect(Market.maxFor(akce, od), 23);
    expect(await Market.trade(akce, od, 7), TradeResult.ok);
    expect(Wallet.instance.akce, 700);
    expect(Wallet.instance.oreOf(HeroElement.od), 7);
    expect(await Market.trade(akce, od, 100), TradeResult.notEnough);
    expect(Wallet.instance.akce, 700);
    expect(await Market.trade(od, od, 1), TradeResult.same);
  });

  test(
    'yan hikayesi gelmeyen kahramanın parçası birikir, takas edilir',
    () async {
      await start(akce: 100000);
      final opened = <String>{};
      const shard = TradeItem.shard('tepegoz');
      expect(
        await Market.trade(akce, shard, 12, opened: opened),
        TradeResult.ok,
      );
      expect(opened, isEmpty);
      expect(HeroShards.instance.shardsOf('tepegoz'), 12);
      expect(await Market.trade(shard, akce, 100), TradeResult.ok);
      expect(HeroShards.instance.shardsOf('tepegoz'), 11);
    },
  );

  test(
    'raflar: gün içinde sabit, sınır dolunca tükenir, ertesi gün yenilenir',
    () async {
      await start(akce: 100000);
      final day1 = Shelves.instance.today;
      expect(day1.length, 7);
      final hero = day1.firstWhere((o) => o.id == 'hero');
      expect(hero.price, const TradeItem.akce());
      for (var i = 0; i < hero.limit; i++) {
        expect(await Shelves.instance.buy(hero), ShelfResult.ok);
      }
      expect(await Shelves.instance.buy(hero), ShelfResult.soldOut);
      expect(HeroShards.instance.shardsOf(hero.item.heroId!), 5);
      t = DateTime.utc(2026, 12, 21, 9).millisecondsSinceEpoch;
      final next = Shelves.instance.today.firstWhere((o) => o.id == 'hero');
      expect(Shelves.instance.leftOf(next), next.limit);
    },
  );

  test('raf takastan ucuz: 10 cevher rafta 250, takasta daha pahalı', () {
    expect(Market.costFor(akce, od, 10), greaterThan(250));
  });
}
