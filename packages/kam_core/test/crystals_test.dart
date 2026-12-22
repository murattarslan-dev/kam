import 'dart:math';

import 'package:kam_core/kam_core.dart';
import 'package:test/test.dart';

void main() {
  ActionOutcome grant(Map<String, Object?> args) => handleAction(
    state: const {'crystals': 5},
    action: 'iap_grant',
    args: args,
    now: 0,
    seed: 1,
  );

  test('paket kristali eklenir, toplam alım ayrıca tutulur', () {
    final o = grant({'product': 'kristal_2', 'quantity': 2});
    expect(o.error, isNull);
    expect(o.result['crystals'], 1100);
    expect(o.data.crystals, 1105);
    expect(PlayerData.fromJson(o.data.toJson()).crystalsBought, 1100);
  });

  test('bilinmeyen ürün reddedilir', () {
    final o = grant({'product': 'kristal_99', 'quantity': 1});
    expect(o.error, 'bad_product');
    expect(o.data.crystals, 5);
  });

  test('büyük paket kristal başına daha ucuz bonus taşır', () {
    var last = -1.0;
    for (final p in crystalPacks) {
      final r = p.bonus / p.crystals;
      expect(r, greaterThan(last));
      last = r;
    }
  });

  test('gösterilen olasılıklar gerçek çekilişle aynı', () {
    final odds = shardOdds(coreHeroes);
    expect(odds.values.reduce((a, b) => a + b), closeTo(1, 1e-9));
    final rng = Random(7);
    final seen = <String, int>{};
    const n = 200000;
    for (var i = 0; i < n; i++) {
      final h = pickShardHero(rng, coreHeroes)!;
      seen[h.id] = (seen[h.id] ?? 0) + 1;
    }
    for (final e in odds.entries) {
      expect(seen[e.key.id]! / n, closeTo(e.value, 0.004));
    }
  });
}
