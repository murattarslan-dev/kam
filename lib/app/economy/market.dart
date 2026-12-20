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
import 'chests.dart';
import 'economy_rules.dart';
import 'wallet.dart';

/// [crystal] ve [chest] yalnız raflarda (fiyat ya da mal); takasa girmez.
enum TradeKind { akce, ore, shard, crystal, chest }

@immutable
class TradeItem {
  const TradeItem.akce()
    : kind = TradeKind.akce,
      element = null,
      heroId = null,
      chest = null;
  const TradeItem.ore(HeroElement this.element)
    : kind = TradeKind.ore,
      heroId = null,
      chest = null;
  const TradeItem.shard(String this.heroId)
    : kind = TradeKind.shard,
      element = null,
      chest = null;
  const TradeItem.crystal()
    : kind = TradeKind.crystal,
      element = null,
      heroId = null,
      chest = null;
  const TradeItem.chest(ChestKind this.chest)
    : kind = TradeKind.chest,
      element = null,
      heroId = null;

  final TradeKind kind;
  final HeroElement? element;
  final String? heroId;
  final ChestKind? chest;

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
    // Takasta yok; sıfıra bölünmesin diye 1.
    TradeKind.crystal || TradeKind.chest => 1,
  };

  /// Oyuncunun elinde olan.
  int get owned => switch (kind) {
    TradeKind.akce => Wallet.instance.akce,
    TradeKind.ore => Wallet.instance.oreOf(element!),
    TradeKind.shard => HeroShards.instance.shardsOf(heroId!),
    TradeKind.crystal => Market.crystals(),
    TradeKind.chest => Chests.instance.countOf(chest!),
  };

  @override
  bool operator ==(Object other) =>
      other is TradeItem &&
      other.kind == kind &&
      other.element == element &&
      other.heroId == heroId &&
      other.chest == chest;

  @override
  int get hashCode => Object.hash(kind, element, heroId, chest);
}

/// Takas sonucu.
enum TradeResult { ok, same, nothing, notEnough }

abstract final class Market {
  /// Kristal oturumda ([AppSession.crystals]); ana sayfa bağlar.
  static int Function() crystals = () => 0;
  static bool Function(int n) spendCrystals = (_) => false;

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
    if (giveN == 0) {
      // Ücretsiz raf (günlük sandık).
    } else if (!switch (give.kind) {
      TradeKind.akce => await Wallet.instance.spendAkce(giveN),
      TradeKind.ore => await Wallet.instance.spend(ore: {give.element!: giveN}),
      TradeKind.shard => await HeroShards.instance.spendShards(
        give.heroId!,
        giveN,
      ),
      TradeKind.crystal => spendCrystals(giveN),
      // Sandık bir şeyin bedeli olarak verilmez.
      TradeKind.chest => false,
    }) {
      return false;
    }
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
      case TradeKind.crystal:
        // Kristal yalnız satın almayla gelir; raf vermez.
        return false;
      case TradeKind.chest:
        await Chests.instance.add(take.chest!, takeN);
    }
    return true;
  }
}
