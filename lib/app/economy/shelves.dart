/// Pazar rafları (Murat 20 Ara): bizim akçe ya da başka malzemeyle sattığımız
/// günlük raflar. Her gün yenilenir; her rafın günlük alım sınırı var.
///
/// Raflar takastan ucuzdur (takasta %30 bedel var): oyuncu önce rafa ve oba
/// tekliflerine bakar, bulamadığını takastan alır.
///
/// Gün telefonun yerel takvim gününe göre; satın alım sayıları telefonda
/// (Wallet gibi), hesap kaydı gelince sunucuya taşınır.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../heroes/hero_catalog.dart';
import 'chests.dart';
import 'economy_rules.dart';
import 'market.dart';

/// Raftaki bir mal: [amount] tane [item], karşılığında [priceAmount] tane
/// [price]; günde en çok [limit] kez alınır.
@immutable
class ShelfOffer {
  const ShelfOffer({
    required this.id,
    required this.item,
    required this.amount,
    required this.price,
    required this.priceAmount,
    required this.limit,
  });

  final String id;
  final TradeItem item;
  final int amount;
  final TradeItem price;
  final int priceAmount;
  final int limit;
}

enum ShelfResult { ok, soldOut, notEnough }

class Shelves extends ChangeNotifier {
  Shelves._();

  static final Shelves instance = Shelves._();

  static const _dayKey = 'shelf_day';
  static const _boughtKey = 'shelf_bought';

  /// Test için saat.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  int _day = 0;
  final Map<String, int> _bought = {};
  bool _loaded = false;

  /// yyyymmdd.
  static int dayOf(DateTime t) => t.year * 10000 + t.month * 100 + t.day;

  /// Bir sonraki yenilenmeye kalan süre.
  static Duration untilRefresh() {
    final now = clock();
    final next = DateTime(now.year, now.month, now.day + 1);
    return next.difference(now);
  }

  /// Bugünün rafları (aynı gün herkes için aynı).
  static List<ShelfOffer> offersFor(int day) {
    final rng = Random(day);
    final heroes = [...heroCatalog]..shuffle(rng);
    final els = [...HeroElement.values]..shuffle(rng);
    final dayHero = heroes[0];
    final oreHero = heroes[1];
    int shardPrice(HeroEntry h) => h.role == Role.onder
        ? EconomyRules.tradeOnderShardValue
        : EconomyRules.marketShardPrice;
    return [
      // Günlük ücretsiz sandık (denge tablosu: 24 saatte bir).
      const ShelfOffer(
        id: 'chestDaily',
        item: TradeItem.chest(ChestKind.daily),
        amount: 1,
        price: TradeItem.akce(),
        priceAmount: 0,
        limit: 1,
      ),
      // Değerli sandık kristalle.
      const ShelfOffer(
        id: 'chestValuable',
        item: TradeItem.chest(ChestKind.valuable),
        amount: 1,
        price: TradeItem.crystal(),
        priceAmount: EconomyRules.crystalValuableChest,
        limit: 1,
      ),
      // Günün kahramanı: parça başına 150 akçe, günde 5 (Murat 19 Ara).
      ShelfOffer(
        id: 'hero',
        item: TradeItem.shard(dayHero.id),
        amount: 1,
        price: const TradeItem.akce(),
        priceAmount: shardPrice(dayHero),
        limit: EconomyRules.marketDailyShards,
      ),
      // İki cevher akçeyle.
      for (final (i, e) in [els[0], els[1]].indexed)
        ShelfOffer(
          id: 'ore$i',
          item: TradeItem.ore(e),
          amount: EconomyRules.shelfOreBundle,
          price: const TradeItem.akce(),
          priceAmount: EconomyRules.shelfOreBundlePrice,
          limit: EconomyRules.shelfOreLimit,
        ),
      // Bir kahramanın parçası kendi elementinin cevheriyle.
      ShelfOffer(
        id: 'oreHero',
        item: TradeItem.shard(oreHero.id),
        amount: 1,
        price: TradeItem.ore(oreHero.element),
        priceAmount: oreHero.role == Role.onder
            ? EconomyRules.shelfShardOre * 3
            : EconomyRules.shelfShardOre,
        limit: EconomyRules.shelfShardOreLimit,
      ),
      // Elde biriken cevheri akçeye çevirme.
      ShelfOffer(
        id: 'sell',
        item: const TradeItem.akce(),
        amount: EconomyRules.shelfOreBundlePrice,
        price: TradeItem.ore(els[2]),
        priceAmount: EconomyRules.shelfOreBundle,
        limit: EconomyRules.shelfOreLimit,
      ),
    ];
  }

  List<ShelfOffer> get today {
    _rollDay();
    return offersFor(_day);
  }

  int boughtOf(ShelfOffer o) {
    _rollDay();
    return _bought[o.id] ?? 0;
  }

  int leftOf(ShelfOffer o) => max(0, o.limit - boughtOf(o));

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _day = prefs.getInt(_dayKey) ?? 0;
      _bought.clear();
      for (final s in prefs.getStringList(_boughtKey) ?? const <String>[]) {
        final i = s.lastIndexOf('=');
        final v = i > 0 ? int.tryParse(s.substring(i + 1)) : null;
        if (v != null) _bought[s.substring(0, i)] = v;
      }
    } catch (_) {
      return;
    }
    _rollDay();
    notifyListeners();
  }

  void _rollDay() {
    final d = dayOf(clock());
    if (d == _day) return;
    _day = d;
    _bought.clear();
  }

  /// Raftan bir kez alır.
  Future<ShelfResult> buy(ShelfOffer o, {Set<String>? opened}) async {
    if (leftOf(o) <= 0) return ShelfResult.soldOut;
    if (o.price.owned < o.priceAmount) return ShelfResult.notEnough;
    final ok = await Market.exchange(
      o.price,
      o.priceAmount,
      o.item,
      o.amount,
      opened: opened,
    );
    if (!ok) return ShelfResult.notEnough;
    _bought[o.id] = boughtOf(o) + 1;
    notifyListeners();
    await _save();
    return ShelfResult.ok;
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_dayKey, _day);
      await prefs.setStringList(_boughtKey, [
        for (final e in _bought.entries) '${e.key}=${e.value}',
      ]);
    } catch (_) {}
  }

  @visibleForTesting
  void debugReset() {
    _day = 0;
    _bought.clear();
    _loaded = false;
  }
}
