import 'dart:math';

import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

const now = 1797940000000;

PlayerData player({int level = 8, int heroes = 7}) {
  final d = PlayerData()..akce = 20000;
  for (final h in coreHeroes.take(heroes)) {
    d.granted.add(h.id);
    d.xp[h.id] = xpForLevel(level);
  }
  return d;
}

void main() {
  final team = [for (final h in coreHeroes.take(5)) h.id];

  ActionOutcome act(PlayerData d, String a, [Map<String, Object?>? args]) =>
      handleAction(
        state: d.toJson(),
        action: a,
        args: args ?? const {},
        now: now,
        seed: 7,
      );

  test('liste: 1 çok güçlü, 1 güçlü, 2 denk, 1 zayıf; aday yoksa gezgin', () {
    final d = act(player(), 'arena_offers').data;
    expect([for (final o in d.arena.offers) o.tier], ArenaRules.slots);
    expect(d.arena.offers.every((o) => o.npc), isTrue);
    // Aynı liste durur (yeniden açınca değişmez).
    final again = act(d, 'arena_offers').data;
    expect(again.arena.toJson(), d.arena.toJson());
  });

  test('gücü yakın gerçek oyuncu denk yuvaya gelir, çok zayıf gelmez', () {
    final d = act(player(), 'arena_offers', {
      'candidates': [
        {'id': 'denk', 'name': 'Denk', 'state': player().toJson()},
        {'id': 'yeni', 'name': 'Yeni', 'state': player(heroes: 1).toJson()},
      ],
    }).data;
    final real = d.arena.offers.where((o) => !o.npc).toList();
    expect([for (final o in real) o.id], ['denk']);
    expect(real.single.tier, OfferTier.even);
  });

  test('günde 10 hak, artan bedelle 10 hak daha, ertesi gün sıfırlanır', () {
    final d = player();
    d.arena
      ..day = ShelfRules.dayOf(now)
      ..used = 10;
    expect(d.arena.fightsLeft(now), 0);
    var paid = 0;
    for (var i = 0; i < 10; i++) {
      paid += d.arena.extraCostOn(now)!;
      d.buyArenaFight(now);
    }
    expect(paid, 5500);
    expect(d.akce, 20000 - 5500);
    expect(d.arena.fightsLeft(now), 10);
    expect(() => d.buyArenaFight(now), throwsA(isA<GameRuleError>()));
    expect(d.arena.fightsLeft(now + 24 * 3600 * 1000), 10);
  });

  test('saldırı: hak düşer, ganimet ve kalan can işler', () {
    var d = act(player(), 'arena_offers').data;
    final weak = d.arena.offers.indexWhere((o) => o.tier == OfferTier.weak);
    final start = act(d, 'battle_start', {
      'kind': 'arena',
      'offer': weak,
      'team': team,
    });
    expect(start.error, isNull);
    d = start.data;
    expect(d.arena.usedOn(now), 1);
    expect(d.arena.offers, isEmpty);
    expect(d.teams['arena'], team);
    final rec = BattleRecord.fromJson(
      (start.result['record'] as Map).cast<String, Object?>(),
    );
    expect(rec.rewards, isTrue);
    expect((rec.meta['arena'] as Map)['win'], 8);
    // Oyuncunun tarafını da bot oynar.
    final b = autoBattle(rec.setup(), BotPreset.bilge.personality);
    final before = d.akce;
    final r = settleBattle(
      d,
      rec,
      [for (final m in b.moves) m.action],
      me: Side.a,
      pvp: true,
      rng: Random(1),
      now: now,
    );
    final won = b.outcome!.winner == Side.a;
    expect(d.akce - before, won ? 150 : 45);
    expect(r.loot.shards.values.fold(0, (a, b) => a + b), won ? 3 : 1);
    expect(d.health, isNotEmpty);
  });

  test('hak bitince ya da listede olmayan rakibe saldırılamaz', () {
    final d = act(player(), 'arena_offers').data;
    Object? err(PlayerData p, int offer) => act(p, 'battle_start', {
      'kind': 'arena',
      'offer': offer,
      'team': team,
    }).error;
    expect(err(d, 9), 'bad_opponent');
    d.arena.used = 10;
    expect(err(d, 0), 'no_ticket');
  });

  test('kahramanı olmayana liste yok', () {
    expect(act(PlayerData(), 'arena_offers').error, 'no_hero');
  });

  test('turnuva ödülü postadan alınır', () {
    final prizes = act(PlayerData(), 'tour_prizes', {'rules': {}}).result;
    expect(prizes.keys, [for (final p in TourPlace.values) p.name]);
    final d = act(PlayerData(), 'mail_claim', {'prize': prizes['champion']});
    expect(d.data.crystals, 500);
    expect(d.data.chestChoice, 30);
    expect(
      act(d.data, 'chest_choice', {'hero': 'bozkurt'}).data.shardsOf('bozkurt'),
      30,
    );
  });
}
