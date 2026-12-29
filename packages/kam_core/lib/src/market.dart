/// Pazar takası ve günlük raflar (Murat 20 Ara). Saf kurallar; mal
/// hareketini [PlayerData] yapar.
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

import 'chests.dart';
import 'economy_rules.dart';

/// Oyunun bütün kahramanları, katalog sırasıyla (rafların günlük karışımı
/// bu sıraya bağlı).
const List<HeroDef> coreHeroes = Roster.all;

final Map<String, HeroDef> coreHeroById = {for (final h in coreHeroes) h.id: h};

/// [crystal] ve [chest] yalnız raflarda (fiyat ya da mal); takasa girmez.
enum TradeKind { akce, ore, shard, crystal, chest }

/// Takasta el değiştiren mal: akçe, bir elementin cevheri ya da bir
/// kahramanın parçası.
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

  /// Pazar takasına girer mi (kristal ve sandık girmez).
  bool get tradable =>
      kind == TradeKind.akce ||
      kind == TradeKind.ore ||
      kind == TradeKind.shard;

  HeroDef? get heroDef => coreHeroById[heroId];

  /// Akçe cinsinden değer (Murat 20 Ara 11:30).
  int get value => switch (kind) {
    TradeKind.akce => 1,
    TradeKind.ore => EconomyRules.tradeOreValue,
    TradeKind.shard =>
      heroDef?.role == Role.onder
          ? EconomyRules.tradeOnderShardValue
          : EconomyRules.tradeShardValue,
    // Takasta yok; sıfıra bölünmesin diye 1.
    TradeKind.crystal || TradeKind.chest => 1,
  };

  /// Sunucuya giden biçim: "akce", "ore:od", "shard:bozkurt".
  String get code => switch (kind) {
    TradeKind.akce => 'akce',
    TradeKind.ore => 'ore:${element!.name}',
    TradeKind.shard => 'shard:$heroId',
    TradeKind.crystal => 'crystal',
    TradeKind.chest => 'chest:${chest!.name}',
  };

  static TradeItem? parse(String? code) {
    if (code == null) return null;
    if (code == 'akce') return const TradeItem.akce();
    if (code == 'crystal') return const TradeItem.crystal();
    final i = code.indexOf(':');
    if (i <= 0) return null;
    final rest = code.substring(i + 1);
    switch (code.substring(0, i)) {
      case 'ore':
        for (final e in HeroElement.values) {
          if (e.name == rest) return TradeItem.ore(e);
        }
      case 'shard':
        if (coreHeroById.containsKey(rest)) return TradeItem.shard(rest);
      case 'chest':
        if (ChestKind.values.asNameMap()[rest] case final k?) {
          return TradeItem.chest(k);
        }
    }
    return null;
  }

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

enum TradeResult { ok, same, nothing, notEnough }

abstract final class TradeRules {
  /// Araştırmasız bedel.
  static double get fee => feeWith(0);

  /// Hayat Ağacı'nın düşürdüğü pay ([cut]) ile bedel, en az %10.
  static double feeWith(double cut) => (EconomyRules.tradeFee - cut).clamp(
    EconomyRules.tradeFeeMin,
    EconomyRules.tradeFee,
  );

  /// [take]'ten [amount] almak için verilmesi gereken [give] miktarı.
  static int costFor(
    TradeItem give,
    TradeItem take,
    int amount, {
    double? fee,
  }) {
    fee ??= TradeRules.fee;
    if (amount <= 0) return 0;
    final need = amount * take.value / ((1 - fee) * give.value);
    // Kayan nokta artığı bir fazlasını istemesin.
    return (need - 1e-9).ceil();
  }

  /// [owned] kadar [give] ile alınabilecek en çok [take].
  static int maxFor(TradeItem give, TradeItem take, int owned, {double? fee}) {
    fee ??= TradeRules.fee;
    if (give == take) return 0;
    var n = (owned * (1 - fee) * give.value / take.value).floor();
    while (n > 0 && costFor(give, take, n, fee: fee) > owned) {
      n--;
    }
    return n;
  }
}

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

  /// Günde en çok kaç kez alınır.
  final int limit;
}

enum ShelfResult { ok, soldOut, notEnough }

/// Raftaki parça keseleri: genel, takım ve sınıf (Murat 29 Ara).
enum PouchKind {
  any(),
  gok(team: Team.gok),
  yer(team: Team.yer),
  yeralti(team: Team.yeralti),
  onder(role: Role.onder),
  vurucu(role: Role.vurucu),
  kalkan(role: Role.kalkan),
  yardimci(role: Role.yardimci);

  const PouchKind({this.team, this.role});

  final Team? team;
  final Role? role;

  bool allows(HeroDef h) =>
      (team == null || h.team == team) && (role == null || h.role == role);

  /// Bu keseden çıkan parça sayısı.
  int shardsOf(HeroDef h) => switch ((this == any, h.role == Role.onder)) {
    (true, true) => EconomyRules.pouchOnderShards,
    (true, false) => EconomyRules.pouchShards,
    (false, true) => EconomyRules.groupPouchOnderShards,
    (false, false) => EconomyRules.groupPouchShards,
  };
}

/// Kristal Mağazası'nın kahraman tecrübesi paketleri (Murat 29 Ara, deneme).
enum XpPack {
  small(10000, 40),
  medium(50000, 160),
  large(200000, 500);

  const XpPack(this.xp, this.price);

  final int xp;
  final int price;
}

abstract final class ShelfRules {
  /// Raflar Türkiye saatiyle gece yarısı yenilenir (UTC+3, yaz saati yok).
  static const utcOffset = Duration(hours: 3);

  static DateTime localOf(int nowMs) =>
      DateTime.fromMillisecondsSinceEpoch(nowMs, isUtc: true).add(utcOffset);

  /// Günün kimliği (yyyymmdd).
  static int dayOf(int nowMs) {
    final t = localOf(nowMs);
    return t.year * 10000 + t.month * 100 + t.day;
  }

  /// Haftanın kimliği: Türkiye saatiyle o haftanın pazartesisi (yyyymmdd).
  static int weekOf(int nowMs) {
    final t = localOf(nowMs);
    final m = DateTime.utc(t.year, t.month, t.day - (t.weekday - 1));
    return m.year * 10000 + m.month * 100 + m.day;
  }

  /// Günün sıra sayısı (mağazanın kahramanları her gün üçer kayar).
  static int dayNumber(int nowMs) =>
      localOf(nowMs).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

  /// Mağaza paketinin verdiği parça.
  static int shopShardsOf(HeroDef h) => h.role == Role.onder
      ? EconomyRules.shopPackOnderShards
      : EconomyRules.shopPackShards;

  /// Kese çeşitlerinin o yenilemedeki karışık sırası; raf bundan baştan alır.
  static List<PouchKind> pouchOrder(int day, {int refresh = 0}) =>
      [...PouchKind.values]..shuffle(Random(1000000000 + _seed(day, refresh)));

  /// Tohum 2^31'in altında kalır (web ve VM aynı sonucu versin).
  static int _seed(int day, int n) => (day % 1000000) * 1000 + n % 1000;

  /// [refresh] sırasındaki iki kahraman (günün kahramanı, cevherle satılan).
  /// Herkes bir kez çıkmadan kimse yinelenmez; yeni turun ilk ikisi de önceki
  /// turun son ikisinden farklıdır.
  static (HeroDef, HeroDef) _heroesOf(int day, int refresh) {
    final per = coreHeroes.length ~/ 2;
    var order = [...coreHeroes]..shuffle(Random(day));
    for (var e = 1; e <= refresh ~/ per; e++) {
      final last = order.sublist(2 * per - 2);
      final next = [...coreHeroes]..shuffle(Random(_seed(day, e)));
      order = [...next.where((h) => !last.contains(h)), ...last];
    }
    final i = 2 * (refresh % per);
    return (order[i], order[i + 1]);
  }

  /// [refresh] sırasındaki üç element; ikişerli turlarda altısı da çıkar.
  static List<HeroElement> _elementsOf(int day, int refresh) {
    final e = refresh ~/ 2;
    final rng = Random(e == 0 ? day : _seed(day, e));
    // İlk tur, günün kahraman karışımıyla aynı zardan sürer (eski raflar).
    if (e == 0) [...coreHeroes].shuffle(rng);
    final els = [...HeroElement.values]..shuffle(rng);
    return els.sublist(3 * (refresh % 2), 3 * (refresh % 2) + 3);
  }

  /// Kristalle yenilenince değişen raflar (sandıklar değişmez).
  static bool rotates(String offerId) => !offerId.startsWith('chest');

  /// Sonraki yenilemeye kalan süre.
  static Duration untilRefresh(int nowMs) {
    final t = localOf(nowMs);
    final next = DateTime.utc(t.year, t.month, t.day + 1);
    return next.difference(t);
  }

  /// Günün rafları (her gün değişen karışım; sunucu ve istemci aynı).
  /// [refresh]: o gün kristalle kaçıncı yenileme (sınırsız).
  static List<ShelfOffer> offersFor(int day, {int refresh = 0}) {
    final (dayHero, oreHero) = _heroesOf(day, refresh);
    final els = _elementsOf(day, refresh);
    int shardPrice(HeroDef h) => h.role == Role.onder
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
      for (final (i, e) in els.take(2).indexed)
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
}
