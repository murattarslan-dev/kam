/// Pazar takası (Murat 20 Ara): her şey her şeyle takas edilir (akçe, 6
/// cevher, 18 kahramanın parçası; kristal takasa girmez), verilen değerin
/// %30'u bedel olarak kesilir.
///
/// Kural ortak pakette (packages/kam_core TradeRules), takası sunucu yapar.
library;

import 'package:kam_core/kam_core.dart';

import '../heroes/hero_catalog.dart';
import '../server/game_server.dart';

export 'package:kam_core/kam_core.dart' show TradeItem, TradeKind, TradeResult;

extension TradeItemView on TradeItem {
  /// Katalogdaki kahraman (parça ise).
  HeroEntry? get hero {
    for (final h in heroCatalog) {
      if (h.id == heroId) return h;
    }
    return null;
  }

  /// Oyuncunun elindeki miktar.
  int get owned => GameServer.instance.data.ownedOf(this);
}

abstract final class Market {
  /// Hayat Ağacı'nın Pazarlık dallarıyla düşen bedel.
  static double get fee => GameServer.instance.data.tradeFee;

  static int costFor(TradeItem give, TradeItem take, int amount) =>
      TradeRules.costFor(give, take, amount, fee: fee);

  static int maxFor(TradeItem give, TradeItem take) =>
      TradeRules.maxFor(give, take, give.owned, fee: fee);

  /// Takası sunucuda yapar; açılan kahramanlar [opened]'a eklenir.
  static Future<TradeResult> trade(
    TradeItem give,
    TradeItem take,
    int amount, {
    Set<String>? opened,
  }) async {
    if (give == take) return TradeResult.same;
    if (amount <= 0) return TradeResult.nothing;
    if (give.owned < costFor(give, take, amount)) return TradeResult.notEnough;
    final r = await GameServer.instance.call('trade', {
      'give': give.code,
      'take': take.code,
      'amount': amount,
    });
    if (!r.ok) return TradeResult.notEnough;
    opened?.addAll(r.opened);
    return TradeResult.ok;
  }
}
