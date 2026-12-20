import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/economy/inventory_sync.dart';
import 'package:kam/app/economy/market.dart';
import 'package:kam/app/oba/oba_service.dart';
import 'package:kam_engine/kam_engine.dart';

void main() {
  test('fark ve toplam: bekleyen yerel değişiklik sunucu toplamına eklenir', () {
    const base = InvSnapshot(akce: 100, ore: {'od': 5}, shards: {'tulpar': 3});
    const local = InvSnapshot(akce: 160, ore: {'od': 2}, shards: {'tulpar': 3});
    final d = local.minus(base);
    expect(d.akce, 60);
    expect(d.ore, {'od': -3});
    expect(d.shards, isEmpty);
    // Bu arada biri oba pazarından 40 akçe ödedi: sunucu 140.
    const server = InvSnapshot(akce: 140, ore: {'od': 5}, shards: {'tulpar': 3});
    final next = server.plus(d);
    expect(next.akce, 200);
    expect(next.ore['od'], 2);
    expect(const InvSnapshot().isZero, isTrue);
  });

  test('takas kalemi sunucu anahtarına gider ve geri gelir', () {
    for (final i in [
      const TradeItem.akce(),
      const TradeItem.ore(HeroElement.temur),
      const TradeItem.shard('alKarisi'),
    ]) {
      final (k, id) = tradeItemKey(i);
      expect(tradeItemFromKey(k, id), i);
    }
    expect(tradeItemFromKey('kristal', ''), isNull);
  });
}
