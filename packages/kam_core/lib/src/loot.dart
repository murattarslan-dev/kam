/// Savaş sonu ganimeti (Murat 19 Ara): her savaş (PvP dahil) rastgele
/// kahraman parçası, akçe ve yenilen rakiplerin elementinden cevher verir.
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

import 'economy_rules.dart';

class Loot {
  const Loot({this.shards = const {}, this.akce = 0, this.ore = const {}});

  /// Kahraman kimliği → parça.
  final Map<String, int> shards;
  final int akce;
  final Map<HeroElement, int> ore;

  bool get isEmpty => shards.isEmpty && akce == 0 && ore.isEmpty;

  Map<String, Object?> toJson() => {
    'akce': akce,
    'shards': shards,
    'ore': {for (final e in ore.entries) e.key.name: e.value},
  };

  factory Loot.fromJson(Map<String, Object?> j) => Loot(
    akce: (j['akce'] as num?)?.toInt() ?? 0,
    shards: {
      for (final e in (j['shards'] as Map? ?? const {}).entries)
        '${e.key}': (e.value as num).toInt(),
    },
    ore: {
      for (final e in (j['ore'] as Map? ?? const {}).entries)
        if (HeroElement.values.asNameMap()['${e.key}'] case final el?)
          el: (e.value as num).toInt(),
    },
  );
}

/// Ganimeti çeker. [pool]: parçası düşebilecek bütün kahramanlar (sahip
/// olunmayanlar dahil); [defeated]: savaşta ölen rakip kahramanların
/// elementleri (cevher yalnız galibiyette); [pvp]: akçe ve cevher ×1,5.
Loot rollLoot({
  required Random rng,
  required bool won,
  required List<HeroDef> pool,
  required List<HeroElement> defeated,
  bool pvp = false,
  double akceBonus = 0,
  double oreBonus = 0,
}) {
  final f = pvp ? EconomyRules.pvpFactor : 1.0;
  // Küçük sayılarda yuvarlama ek payı yutmasın: kesirli kısım olasılıkla.
  int boosted(int n, double b) {
    if (b <= 0 || n <= 0) return n;
    final x = n * (1 + b);
    final whole = x.floor();
    return whole + (rng.nextDouble() < x - whole ? 1 : 0);
  }

  final shards = <String, int>{};
  final count = won ? EconomyRules.winShards : EconomyRules.lossShards;
  for (var i = 0; i < count; i++) {
    final h = pickShardHero(rng, pool);
    if (h != null) shards[h.id] = (shards[h.id] ?? 0) + 1;
  }
  final ore = <HeroElement, int>{};
  if (won) {
    for (final e in defeated) {
      final n =
          EconomyRules.oreMin +
          rng.nextInt(EconomyRules.oreMax - EconomyRules.oreMin + 1);
      ore[e] = (ore[e] ?? 0) + n;
    }
    if (pvp) ore.updateAll((_, v) => (v * f).round());
    if (oreBonus > 0) ore.updateAll((_, v) => boosted(v, oreBonus));
  }
  return Loot(
    shards: shards,
    akce:
        (((won ? EconomyRules.winAkce : EconomyRules.lossAkce) * f) *
                (1 + akceBonus))
            .round(),
    ore: ore,
  );
}

/// [pickShardHero] ile bir parçanın hangi olasılıkla hangi kahramandan
/// geldiği (toplam 1). Oyunda gösterilen oranlar buradan gelir.
Map<HeroDef, double> shardOdds(List<HeroDef> pool) {
  final count = <Role, int>{};
  for (final h in pool) {
    count[h.role] = (count[h.role] ?? 0) + 1;
  }
  final total = count.keys.fold<int>(
    0,
    (s, r) => s + EconomyRules.roleWeight(r),
  );
  return {
    for (final h in pool)
      h: EconomyRules.roleWeight(h.role) / total / count[h.role]!,
  };
}

/// Önce rol ağırlığıyla bir rol, sonra o rolden eşit olasılıkla bir kahraman
/// seçer (havuzda olmayan rol atlanır).
HeroDef? pickShardHero(Random rng, List<HeroDef> pool) {
  final byRole = <Role, List<HeroDef>>{};
  for (final h in pool) {
    (byRole[h.role] ??= []).add(h);
  }
  if (byRole.isEmpty) return null;
  final roles = byRole.keys.toList()..sort((a, b) => a.index - b.index);
  final total = roles.fold<int>(0, (s, r) => s + EconomyRules.roleWeight(r));
  var x = rng.nextInt(total);
  for (final r in roles) {
    x -= EconomyRules.roleWeight(r);
    if (x < 0) {
      final list = byRole[r]!;
      return list[rng.nextInt(list.length)];
    }
  }
  return null;
}
