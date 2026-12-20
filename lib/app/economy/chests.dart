/// Sandıklar (Murat 19-20 Ara): Envanter'de durur, açılınca akçe, rastgele
/// kahraman parçası, seçmeli parça ve (değerli sandıkta) cevher verir.
///
/// - Günlük sandık: Pazar rafında günde bir ücretsiz; 300 akçe, 5 rastgele
///   + 1 seçmeli parça (denge tablosu, Murat 19 Ara 12:38).
/// - Değerli sandık: rafta 100 kristal; 1.500 akçe, 15 rastgele + 3 seçmeli
///   parça, 20 rastgele cevher (içerik benim önerim).
/// - Etkinlik sandığı: etkinlik ödülü; şimdilik değerli sandıkla aynı.
///
/// Rastgele parça savaş ganimetiyle aynı kuralla düşer (rol ağırlığı, bütün
/// kahramanlar). Şimdilik telefonda; hesap kaydı gelince sunucuya taşınır.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../heroes/hero_catalog.dart';
import '../heroes/hero_progress.dart';
import '../heroes/hero_shards.dart';
import 'loot.dart';
import 'wallet.dart';

enum ChestKind { daily, valuable, event }

@immutable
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
/// [Chests.grantChoice] ile verilir.
@immutable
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

class Chests extends ChangeNotifier {
  Chests._();

  static final Chests instance = Chests._();

  static const _key = 'chests';

  final Map<ChestKind, int> _count = {};
  bool _loaded = false;

  int countOf(ChestKind k) => _count[k] ?? 0;
  int get total => _count.values.fold(0, (a, b) => a + b);

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final s in prefs.getStringList(_key) ?? const <String>[]) {
        final i = s.indexOf('=');
        if (i <= 0) continue;
        final k = ChestKind.values.asNameMap()[s.substring(0, i)];
        final v = int.tryParse(s.substring(i + 1));
        if (k != null && v != null) _count[k] = v;
      }
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  Future<void> add(ChestKind k, [int n = 1]) async {
    _count[k] = countOf(k) + n;
    notifyListeners();
    await _save();
  }

  /// Bir sandık açar: akçe, rastgele parça ve cevher hemen verilir.
  /// Sandık yoksa null.
  Future<ChestReward?> open(ChestKind k, {Random? rng}) async {
    if (countOf(k) <= 0) return null;
    _count[k] = countOf(k) - 1;
    final r = rollChest(k, rng ?? Random(), [
      for (final h in heroCatalog) h.def,
    ]);
    await Wallet.instance.addAkce(r.akce);
    await Wallet.instance.addOre(r.ore);
    final opened = HeroShards.instance.add(r.shards, owned: HeroProgress.owns);
    notifyListeners();
    await _save();
    return ChestReward(
      kind: r.kind,
      akce: r.akce,
      shards: r.shards,
      ore: r.ore,
      choiceShards: r.choiceShards,
      opened: opened,
    );
  }

  /// Seçmeli parçaları seçilen kahramana verir; açılan kahramanları döndürür.
  Set<String> grantChoice(String heroId, int n) =>
      HeroShards.instance.add({heroId: n}, owned: HeroProgress.owns);

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, [
        for (final e in _count.entries) '${e.key.name}=${e.value}',
      ]);
    } catch (_) {}
  }

  @visibleForTesting
  void debugReset() {
    _count.clear();
    _loaded = false;
  }
}
