/// Pazar takası (Murat 20 Ara): oyuncu her şeyi her şeyle belli bir bedelle
/// takas eder; araştırmalar bu bedeli azaltır.
///
/// Takas edilebilenler: akçe, altı cevher ve bütün kahramanların elde duran
/// parçaları. Kristal takasa girmez (gerçek parayla alınır). Her şeyin akçe
/// cinsinden bir değeri var ([TradeItem.value]); oyuncu istediği miktarı
/// seçer, verilecek miktar değer oranı ve Pazar bedeliyle bulunur.
///
/// Şimdilik telefonda (Wallet, HeroShards gibi); hesap kaydı gelince
/// sunucuya taşınır.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';

import '../heroes/hero_catalog.dart';
import '../heroes/hero_progress.dart';
import '../heroes/hero_shards.dart';
import 'economy_rules.dart';
import 'wallet.dart';

enum TradeKind { akce, ore, shard }

@immutable
class TradeItem {
  const TradeItem.akce() : kind = TradeKind.akce, element = null, heroId = null;
  const TradeItem.ore(HeroElement this.element)
    : kind = TradeKind.ore,
      heroId = null;
  const TradeItem.shard(String this.heroId)
    : kind = TradeKind.shard,
      element = null;

  final TradeKind kind;
  final HeroElement? element;
  final String? heroId;

  HeroEntry? get hero {
    for (final h in heroCatalog) {
      if (h.id == heroId) return h;
    }
    return null;
  }

  /// Bir tanesinin akçe değeri.
  int get value => switch (kind) {
    TradeKind.akce => 1,
    TradeKind.ore => EconomyRules.tradeOreValue,
    TradeKind.shard =>
      hero?.role == Role.onder
          ? EconomyRules.tradeOnderShardValue
          : EconomyRules.tradeShardValue,
  };

  /// Oyuncunun elinde olan.
  int get owned => switch (kind) {
    TradeKind.akce => Wallet.instance.akce,
    TradeKind.ore => Wallet.instance.oreOf(element!),
    TradeKind.shard => HeroShards.instance.shardsOf(heroId!),
  };

  @override
  bool operator ==(Object other) =>
      other is TradeItem &&
      other.kind == kind &&
      other.element == element &&
      other.heroId == heroId;

  @override
  int get hashCode => Object.hash(kind, element, heroId);
}

/// Takas sonucu.
enum TradeResult { ok, same, nothing, notEnough }

abstract final class Market {
  /// Araştırmalardan gelen indirim (0-1 arası oran puanı). Araştırma ağı
  /// gelince buradan okunacak; şimdilik yok.
  static double researchCut = 0;

  /// Geçerli Pazar bedeli (verilen değerin payı).
  static double get fee => (EconomyRules.tradeFee - researchCut).clamp(
    EconomyRules.tradeFeeMin,
    EconomyRules.tradeFee,
  );

  /// [amount] tane [take] almak için verilmesi gereken [give] adedi.
  static int costFor(TradeItem give, TradeItem take, int amount) {
    if (amount <= 0) return 0;
    final need = amount * take.value / ((1 - fee) * give.value);
    // Kayan nokta artığı bir fazlasını istemesin.
    return (need - 1e-9).ceil();
  }

  /// Eldeki [give] ile alınabilecek en çok [take].
  static int maxFor(TradeItem give, TradeItem take) {
    if (give == take) return 0;
    var n = (give.owned * (1 - fee) * give.value / take.value).floor();
    while (n > 0 && costFor(give, take, n) > give.owned) {
      n--;
    }
    return n;
  }

  /// Takası yapar. Açılan kahramanlar (10 parçaya ulaşan) [opened]'a eklenir.
  static Future<TradeResult> trade(
    TradeItem give,
    TradeItem take,
    int amount, {
    Set<String>? opened,
  }) async {
    if (give == take) return TradeResult.same;
    if (amount <= 0) return TradeResult.nothing;
    final cost = costFor(give, take, amount);
    if (give.owned < cost) return TradeResult.notEnough;
    if (!await exchange(give, cost, take, amount, opened: opened)) {
      return TradeResult.notEnough;
    }
    return TradeResult.ok;
  }

  /// [giveN] tane [give] verip [takeN] tane [take] alır (raflar da kullanır).
  /// Yetmezse hiçbir şey değişmez.
  static Future<bool> exchange(
    TradeItem give,
    int giveN,
    TradeItem take,
    int takeN, {
    Set<String>? opened,
  }) async {
    if (give.owned < giveN) return false;
    final spent = switch (give.kind) {
      TradeKind.akce => await Wallet.instance.spendAkce(giveN),
      TradeKind.ore => await Wallet.instance.spend(ore: {give.element!: giveN}),
      TradeKind.shard => await HeroShards.instance.spendShards(
        give.heroId!,
        giveN,
      ),
    };
    if (!spent) return false;
    switch (take.kind) {
      case TradeKind.akce:
        await Wallet.instance.addAkce(takeN);
      case TradeKind.ore:
        await Wallet.instance.addOre({take.element!: takeN});
      case TradeKind.shard:
        final o = HeroShards.instance.add({
          take.heroId!: takeN,
        }, owned: HeroProgress.owns);
        opened?.addAll(o);
    }
    return true;
  }
}
