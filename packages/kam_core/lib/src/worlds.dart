/// Üç Dünya (Murat 22 Ara): hikaye bitince açılan, sonsuz ilerlemeli üç
/// mod. Tamag'a iniş, Uçmağ'a yükseliş, Bozkır yolculuğu.
///
/// - Bölümler sırayla geçilir; geçilen her bölüm eşiktir (yenilen aynı
///   bölümü yeniden dener). Günlük sınır yok.
/// - Geçilen her bölüm ganimet verir ve o hafta tekrar oynanmaz. Her hafta
///   üç dünya da başa sarar.
/// - Tamag'da yalnız Yeraltı, Uçmağ'da yalnız Gök takımı, tam canla;
///   Bozkır'da bütün kahramanlar, o anki canlarıyla.
/// - "Hızlı git": daha önce ulaşılan bölüme kadar atlar, atlanan
///   bölümlerin ganimeti toplu verilir (XP'siz).
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

import 'chests.dart';
import 'loot.dart';
import 'market.dart';
import 'player.dart';
import 'progress_rules.dart';

enum World {
  tamag(Team.yeralti),
  ucmag(Team.gok),
  bozkir(null);

  const World(this.team);

  /// Yalnız bu takım girebilir (null: hepsi).
  final Team? team;

  /// Kahramanlar o anki canlarıyla mı girer (yoksa tam canla).
  bool get remainingHp => this == World.bozkir;

  bool allows(HeroDef h) => team == null || h.team == team;
}

abstract final class WorldRules {
  /// Her kaçıncı bölüm boss bölümü.
  static const bossEvery = 10;

  /// 1. bölümün rakip seviyesi: hikayeyi bitiren ekip ~8. seviye.
  static const baseLevel = 6;

  /// 50. seviyeden sonra bölüm başına stat artışı (sonsuz).
  static const deepGrowth = 0.03;

  static const floorAkce = 50;

  /// Derinlikle artan ganimet: bölüm başına +%2, en çok 2 kat.
  static double lootFactor(int floor) => min(2, 1 + 0.02 * (floor - 1));

  static bool isBoss(int floor) => floor % bossEvery == 0;

  /// Boss bölümünün sandığı: her 50 bölümde değerli, ötekilerde günlük.
  static ChestKind? chestOf(int floor) => !isBoss(floor)
      ? null
      : floor % 50 == 0
      ? ChestKind.valuable
      : ChestKind.daily;

  /// Haftanın kimliği: Türkiye saatiyle o haftanın pazartesisi (yyyymmdd).
  static int weekOf(int nowMs) {
    final t = ShelfRules.localOf(nowMs);
    final m = DateTime.utc(t.year, t.month, t.day - (t.weekday - 1));
    return m.year * 10000 + m.month * 100 + m.day;
  }

  /// Haftanın bitmesine kalan süre.
  static Duration untilReset(int nowMs) {
    final t = ShelfRules.localOf(nowMs);
    return DateTime.utc(
      t.year,
      t.month,
      t.day - (t.weekday - 1) + 7,
    ).difference(t);
  }

  /// Tek rakipli ilk bölümler.
  static const soloFloors = 8;

  /// Rakip sayısı: ilk bölümler tek kahramanla da geçilebilir (Murat 22
  /// Ara: hikaye bitince Tamag'a yalnız Kambar girebiliyor).
  static int foeCount(int floor) => floor <= soloFloors
      ? 1
      : floor <= 12
      ? 2
      : floor <= 16
      ? 3
      : floor <= 25
      ? 4
      : 5;

  /// İlk bölümlerde rakip statı düşük başlar, 11. bölümde tam olur.
  static double easeOf(int floor) => min(1, 0.6 + 0.04 * (floor - 1));

  /// Bölümün verdiği kahraman parçası (boss'ta ayrıca Önder parçası).
  /// İlk bölümlerde bol: yeni takım çabuk kurulsun.
  static int shardsOf(int floor) => floor <= 5
      ? 3
      : floor <= soloFloors
      ? 2
      : 1;

  /// Bölümün rakip seviyesi (gösterim ve stat; 50'de durur).
  static int levelOf(int floor) => min(50, baseLevel + floor - 1);

  static int tierOf(int floor) {
    final l = levelOf(floor);
    return l >= 50
        ? 3
        : l >= 20
        ? 2
        : 1;
  }

  static int starsOf(int floor) {
    final l = levelOf(floor);
    if (l < 20) return (l - baseLevel) ~/ 3;
    if (l < 50) return min(5, (l - 20) ~/ 6);
    return min(5, (floor - (50 - baseLevel + 1)) ~/ 4);
  }

  /// 50. seviyeden sonraki sonsuz artış.
  static double deepFactor(int floor) =>
      pow(1 + deepGrowth, max(0, floor - (50 - baseLevel + 1))).toDouble();
}

/// Rakip takım: dünyaya, haftaya ve bölüme göre sabit (herkes aynı rakibi
/// görür; her hafta değişir).
List<UnitSetup> worldFoes(World w, int floor, int week) {
  final f =
      levelStatFactor(WorldRules.levelOf(floor)) * WorldRules.deepFactor(floor);
  if (WorldRules.isBoss(floor)) {
    final (def, scale) = switch (w) {
      World.tamag => (Roster.erlikEtkinlik, 0.5),
      World.ucmag => (Roster.merkutBoss, 1.3),
      World.bozkir => (Roster.tepegozBoss, 1.3),
    };
    // Boss evrimleşmez: ekibin kademe ve yıldız artışı stata işlenir.
    final grown =
        f *
        Rules.tierStatFactor(
          WorldRules.tierOf(floor),
          bonusStars: WorldRules.starsOf(floor),
        );
    return [
      UnitSetup(def: def, baseStats: def.baseStats.scaled(scale * grown)),
    ];
  }
  final rng = Random(week * 31 + floor * 7919 + w.index * 104729);
  // Tamag'ın ilk bölümleri yalnız Kambar'la geçilebilmeli: ona karşı
  // üstün elementten rakip çıkmaz, yoksa oyuncu bütün hafta takılır.
  final intro = w == World.tamag && floor <= WorldRules.soloFloors;
  final pool = [
    for (final h in coreHeroes)
      if (w.allows(h) &&
          !(intro && elementBeats[h.element] == Roster.kambar.element))
        h,
  ]..shuffle(rng);
  final count = WorldRules.foeCount(floor);
  return [
    for (final h in pool.take(count))
      UnitSetup(
        def: h,
        ownedTier: WorldRules.tierOf(floor),
        bonusStars: WorldRules.starsOf(floor),
        baseStats: h.baseStats.scaled(f),
      ),
  ];
}

BattleSetup worldSetup({
  required World world,
  required int floor,
  required int week,
  required int seed,
  required List<UnitSetup> team,
  required Set<MiracleId> miracles,
}) {
  final foes = worldFoes(world, floor, week);
  return BattleSetup(
    mode: BattleMode.practice,
    seed: seed,
    firstSide: Side.a,
    a: SideSetup(
      field: team.take(3).toList(),
      bench: team.skip(3).toList(),
      miracles: miracles,
    ),
    b: SideSetup(
      field: foes.take(3).toList(),
      bench: foes.skip(3).toList(),
      miracles: const {},
    ),
  );
}

/// Bölümün ganimeti: akçe, dünyanın takımından rastgele parça, rakiplerin
/// elementinden cevher.
Loot worldLoot(World w, int floor, int week, Random rng, PlayerData d) {
  final k = WorldRules.lootFactor(floor);
  int scaled(num n) {
    final x = n * k;
    final whole = x.floor();
    return whole + (rng.nextDouble() < x - whole ? 1 : 0);
  }

  final fx = d.researchFx;
  final pool = [
    for (final h in coreHeroes)
      if (w.allows(h)) h,
  ];
  final shards = <String, int>{};
  if (WorldRules.isBoss(floor)) {
    // Boss: sandığın yanında takımın Önder'inden bir parça (Murat 22 Ara).
    final leaders = [
      for (final h in pool)
        if (h.role == Role.onder) h.id,
    ];
    shards[leaders[rng.nextInt(leaders.length)]] = 1;
  } else {
    final n = scaled(WorldRules.shardsOf(floor));
    for (var i = 0; i < n; i++) {
      final h = pickShardHero(rng, pool);
      if (h != null) shards[h.id] = (shards[h.id] ?? 0) + 1;
    }
  }
  final ore = <HeroElement, int>{};
  for (final u in worldFoes(w, floor, week)) {
    final n = scaled((WorldRules.isBoss(floor) ? 5 : 1) * (1 + fx.oreBonus));
    ore[u.def.element] = (ore[u.def.element] ?? 0) + n;
  }
  return Loot(
    akce: (WorldRules.floorAkce * k * (1 + fx.akceBonus)).round(),
    shards: shards,
    ore: ore,
  );
}

Loot _sum(Loot a, Loot b) => Loot(
  akce: a.akce + b.akce,
  shards: {
    for (final k in {...a.shards.keys, ...b.shards.keys})
      k: (a.shards[k] ?? 0) + (b.shards[k] ?? 0),
  },
  ore: {
    for (final k in {...a.ore.keys, ...b.ore.keys})
      k: (a.ore[k] ?? 0) + (b.ore[k] ?? 0),
  },
);

extension WorldProgress on PlayerData {
  /// Bu hafta geçilen bölüm sayısı.
  int worldDone(World w, int now) =>
      worldWeek == WorldRules.weekOf(now) ? (worldFloors[w.name] ?? 0) : 0;

  /// Sıradaki bölüm.
  int worldFloor(World w, int now) => worldDone(w, now) + 1;

  /// Bugüne dek geçilen en ileri bölüm.
  int worldRecord(World w) => worldBest[w.name] ?? 0;

  /// "Hızlı git"in götüreceği bölüm; atlanacak bölüm yoksa null.
  int? worldSkipTo(World w, int now) =>
      worldRecord(w) > worldDone(w, now) ? worldRecord(w) + 1 : null;

  void checkWorldsOpen() {
    if (!storyComplete) throw const GameRuleError('world_locked');
  }

  void _advance(World w, int floor, int now) {
    final week = WorldRules.weekOf(now);
    if (worldWeek != week) {
      worldWeek = week;
      worldFloors.clear();
    }
    worldFloors[w.name] = floor;
    worldBest[w.name] = max(worldRecord(w), floor);
  }

  (Loot, List<ChestKind>) _grant(World w, int from, int to, int now, Random r) {
    final week = WorldRules.weekOf(now);
    var loot = const Loot();
    final won = <ChestKind>[];
    for (var f = from; f <= to; f++) {
      loot = _sum(loot, worldLoot(w, f, week, r, this));
      if (WorldRules.chestOf(f) case final c?) won.add(c);
    }
    akce += loot.akce;
    addOre(loot.ore);
    for (final c in won) {
      chests[c] = (chests[c] ?? 0) + 1;
    }
    return (loot, won);
  }

  /// Bölüm geçildi: ganimet verilir, ilerleme yazılır. Savaş sürerken
  /// hafta döndüyse eski haftanın bölümü yeni haftayı ilerletmez.
  (Loot, List<ChestKind>, Set<String>) finishFloor(
    World w,
    int floor,
    int week,
    int now,
    Random rng,
  ) {
    final (loot, won) = _grant(w, floor, floor, now, rng);
    if (week == WorldRules.weekOf(now)) {
      _advance(w, floor, now);
    } else {
      worldBest[w.name] = max(worldRecord(w), floor);
    }
    return (loot, won, addShards(loot.shards));
  }

  /// "Hızlı git": [worldRecord]'a kadar atlar, atlananların ganimetini
  /// toplu verir (XP yok).
  Map<String, Object?> skipWorld(World w, int now, Random rng) {
    checkWorldsOpen();
    if (worldSkipTo(w, now) == null) throw const GameRuleError('no_skip');
    final from = worldFloor(w, now), to = worldRecord(w);
    final (loot, won) = _grant(w, from, to, now, rng);
    _advance(w, to, now);
    return {
      'from': from,
      'to': to,
      'loot': loot.toJson(),
      'chests': [for (final c in won) c.name],
      'opened': addShards(loot.shards).toList(),
    };
  }
}
