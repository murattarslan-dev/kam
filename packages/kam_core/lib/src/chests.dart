/// Sandıklar (Murat 19-20 Ara): Envanter'de durur, açılınca akçe, rastgele
/// kahraman parçası, seçmeli parça ve (değerli sandıkta) cevher verir.
///
/// - Günlük sandık: Pazar rafında günde bir ücretsiz; 300 akçe, 5 rastgele
///   + 1 seçmeli parça (denge tablosu, Murat 19 Ara 12:38).
/// - Değerli sandık: rafta 100 kristal; 1.500 akçe, 15 rastgele + 3 seçmeli
///   parça, 20 rastgele cevher.
/// - Etkinlik sandığı: etkinlik ödülü; şimdilik değerli sandıkla aynı.
///
/// Rastgele parça savaş ganimetiyle aynı kuralla düşer (rol ağırlığı, bütün
/// kahramanlar). Sandığı sunucu açar.
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

import 'loot.dart';

enum ChestKind { daily, valuable, event }

class ChestSpec {
  const ChestSpec({
    required this.akce,
    required this.shards,
    required this.choiceShards,
    this.ore = 0,
  });

  final int akce;
  final int shards;
  final int choiceShards;

  /// Rastgele elementlere dağılan cevher.
  final int ore;

  static ChestSpec of(ChestKind k) => switch (k) {
    ChestKind.daily => const ChestSpec(akce: 300, shards: 5, choiceShards: 1),
    ChestKind.valuable || ChestKind.event => const ChestSpec(
      akce: 1500,
      shards: 15,
      choiceShards: 3,
      ore: 20,
    ),
  };
}

/// Açılan sandığın içeriği. Seçmeli parçalar oyuncu kahraman seçince
/// verilir (sunucu eylemi `chest_choice`).
class ChestReward {
  const ChestReward({
    required this.kind,
    required this.akce,
    required this.shards,
    required this.ore,
    required this.choiceShards,
    required this.opened,
  });

  final ChestKind kind;
  final int akce;
  final Map<String, int> shards;
  final Map<HeroElement, int> ore;
  final int choiceShards;

  /// Bu sandıkla açılan (10 parçaya ulaşan) kahramanlar.
  final Set<String> opened;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'akce': akce,
    'shards': shards,
    'ore': {for (final e in ore.entries) e.key.name: e.value},
    'choice': choiceShards,
    'opened': opened.toList(),
  };

  factory ChestReward.fromJson(Map<String, Object?> j) => ChestReward(
    kind: ChestKind.values.asNameMap()['${j['kind']}'] ?? ChestKind.daily,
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
    choiceShards: (j['choice'] as num?)?.toInt() ?? 0,
    opened: {for (final s in j['opened'] as List? ?? const []) '$s'},
  );
}

/// Sandığın içeriğini çeker (saf; test edilebilir).
ChestReward rollChest(ChestKind kind, Random rng, List<HeroDef> pool) {
  final spec = ChestSpec.of(kind);
  final shards = <String, int>{};
  for (var i = 0; i < spec.shards; i++) {
    final h = pickShardHero(rng, pool);
    if (h != null) shards[h.id] = (shards[h.id] ?? 0) + 1;
  }
  final ore = <HeroElement, int>{};
  for (var i = 0; i < spec.ore; i++) {
    final e = HeroElement.values[rng.nextInt(HeroElement.values.length)];
    ore[e] = (ore[e] ?? 0) + 1;
  }
  return ChestReward(
    kind: kind,
    akce: spec.akce,
    shards: shards,
    ore: ore,
    choiceShards: spec.choiceShards,
    opened: const {},
  );
}
