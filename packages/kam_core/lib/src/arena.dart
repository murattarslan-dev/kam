/// Arena sıralama savaşı (Murat 22 Ara): oyuncuya gücüne yakın 5 rakip
/// önerilir, birini seçip saldırır. Rakibin takımını bot oynar (canlı PvP
/// değil); savaş ganimet (PvP çarpanıyla) ve Şan verir. Günde 10 hak,
/// akçeyle 10 hak daha.
///
/// Oyuncunun durumu [ArenaState] olarak player_state.data içindedir. Rakip
/// adaylarını Edge işlevi (supabase/functions/game/arena.ts) getirir; Şan
/// profildedir, değişimi kayıttaki `meta.arena`'dan yine Edge yazar.
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

import 'battle_session.dart';
import 'market.dart';
import 'player.dart';
import 'progress_rules.dart';
import 'tournament.dart' show OfferTier, TourHealth;

abstract final class ArenaRules {
  /// Günlük ücretsiz hak (Türkiye günü) ve akçeyle alınabilecek ek hak.
  static const dailyFights = 10;
  static const extraFights = 10;

  /// Gün içindeki [n]. (0'dan) ek hakkın bedeli: 100, 200 … 1.000 akçe.
  static int extraCost(int n) => 100 * (n + 1);

  /// Rakip listesini yenileme bedeli: 100, 200, 400 … en çok 1.000 akçe.
  static int refreshCost(int n) => min(1000, 100 * (1 << min(n, 10)));

  /// Rakibin gücüne göre Şan: (galibiyet, yenilgi).
  static (int, int) san(OfferTier t) => switch (t) {
    OfferTier.strong => (24, 4),
    OfferTier.above => (20, 8),
    OfferTier.even => (16, 12),
    OfferTier.weak => (8, 16),
  };

  /// Sunulan liste: 1 çok güçlü, 1 güçlü, 2 denk, 1 zayıf (turnuva ligi).
  static const slots = [
    OfferTier.strong,
    OfferTier.above,
    OfferTier.even,
    OfferTier.even,
    OfferTier.weak,
  ];

  /// Rakip takımın gücü / oyuncunun en güçlü takımı.
  static (double, double) band(OfferTier t) => switch (t) {
    OfferTier.strong => (1.18, 1.5),
    OfferTier.above => (1.06, 1.18),
    OfferTier.even => (0.93, 1.06),
    OfferTier.weak => (0.7, 0.93),
  };

  /// Gezgin kamın (bot) gücünün oyuncuya oranı.
  static double npcFactor(OfferTier t) => switch (t) {
    OfferTier.strong => 1.25,
    OfferTier.above => 1.1,
    OfferTier.even => 1.0,
    OfferTier.weak => 0.85,
  };

  /// Gücü yakın gerçek oyuncu bulunmayan yerleri dolduran gezgin kamlar.
  static const npcNames = [
    'Alp Boran',
    'Kara Tigin',
    'Ay Sungur',
    'Bögü Alp',
    'Erke Toyun',
    'Sartuk',
    'Kutlu Baga',
    'Tuna Bike',
    'Yaruk',
    'Çolpan',
    'Tolun Alp',
    'Buğra',
  ];
}

/// Önerilen bir rakip.
class ArenaOffer {
  const ArenaOffer({
    required this.name,
    required this.tier,
    required this.power,
    required this.heroes,
    this.id,
  });

  /// Rakip oyuncu; null ise gezgin kam (bot).
  final String? id;
  final String name;
  final OfferTier tier;

  /// Rakibin savaşacağı takımın gücü.
  final int power;
  final List<String> heroes;

  bool get npc => id == null;

  Map<String, Object?> toJson() => {
    if (id != null) 'id': id,
    'name': name,
    'tier': tier.name,
    'power': power,
    'heroes': heroes,
  };

  factory ArenaOffer.fromJson(Map<String, Object?> j) => ArenaOffer(
    id: j['id'] as String?,
    name: '${j['name'] ?? '?'}',
    tier: OfferTier.values.asNameMap()[j['tier']] ?? OfferTier.even,
    power: (j['power'] as num?)?.toInt() ?? 0,
    heroes: [
      for (final h in j['heroes'] as List? ?? const [])
        if (coreHeroById.containsKey('$h')) '$h',
    ],
  );
}

/// Oyuncunun sıralama savaşı durumu (günlük sayaçlar ve rakip listesi).
class ArenaState {
  ArenaState();

  int day = 0;

  /// Bugün savaşılan, akçeyle alınan ek hak ve liste yenileme sayısı.
  int used = 0;
  int extra = 0;
  int refreshes = 0;
  List<ArenaOffer> offers = const [];

  factory ArenaState.fromJson(Map<String, Object?>? j) {
    final s = ArenaState();
    if (j == null) return s;
    int i(String k) => (j[k] as num?)?.toInt() ?? 0;
    s
      ..day = i('day')
      ..used = i('used')
      ..extra = i('extra')
      ..refreshes = i('refreshes')
      ..offers = [
        for (final o in j['offers'] as List? ?? const [])
          if (o is Map) ArenaOffer.fromJson(o.cast<String, Object?>()),
      ];
    return s;
  }

  Map<String, Object?> toJson() => {
    'day': day,
    'used': used,
    'extra': extra,
    'refreshes': refreshes,
    'offers': [for (final o in offers) o.toJson()],
  };

  /// Türkiye günü değiştiyse sayaçlar sıfır sayılır.
  int usedOn(int now) => _today(now) ? used : 0;
  int extraOn(int now) => _today(now) ? extra : 0;
  int refreshesOn(int now) => _today(now) ? refreshes : 0;
  bool _today(int now) => ShelfRules.dayOf(now) == day;

  int fightsLeft(int now) =>
      max(0, ArenaRules.dailyFights + extraOn(now) - usedOn(now));

  /// Sıradaki ek hakkın bedeli; günlük sınır dolduysa null.
  int? extraCostOn(int now) => extraOn(now) >= ArenaRules.extraFights
      ? null
      : ArenaRules.extraCost(extraOn(now));

  int refreshCostOn(int now) => ArenaRules.refreshCost(refreshesOn(now));

  void roll(int now) {
    if (_today(now)) return;
    day = ShelfRules.dayOf(now);
    used = extra = refreshes = 0;
  }
}

/// Edge işlevinin getirdiği aday oyuncu.
typedef ArenaCandidate = ({String id, String name, PlayerData data});

extension ArenaTeams on PlayerData {
  List<HeroDef> _strongest(int now) =>
      [
        for (final h in coreHeroes)
          if (owns(h.id)) h,
      ]..sort((a, b) {
        final p = heroPower(b, now).compareTo(heroPower(a, now));
        return p != 0 ? p : a.id.compareTo(b.id);
      });

  /// Rakip listesinin ölçüsü: sahip olunan en güçlü beşli (kayıtlı takım
  /// değil; zayıf takım kaydedip kolay rakip çekilmesin).
  int arenaPower(int now) =>
      _strongest(now).take(5).fold(0, (s, h) => s + heroPower(h, now));

  /// Başkaları saldırınca savaşan takım: son sıralama takımı, yoksa PvP ya
  /// da turnuva takımı, o da yoksa en güçlü beşli.
  List<String> arenaTeam(int now) {
    for (final kind in const ['arena', 'pvp', 'tournament']) {
      final t = (teams[kind] ?? const <String>[])
          .where(owns)
          .toSet()
          .take(5)
          .toList();
      if (t.length >= 3) return t;
    }
    return [for (final h in _strongest(now).take(5)) h.id];
  }

  int teamPower(List<String> ids, int now) =>
      ids.fold(0, (s, id) => s + heroPower(coreHeroById[id]!, now));

  void _needArena(bool ok, String code) {
    if (!ok) throw GameRuleError(code);
  }

  /// Rakip listesi: her yuvada gücü o aralıkta bir oyuncu, yoksa gezgin kam.
  void rollArenaOffers(List<ArenaCandidate> candidates, int now, Random rng) {
    final mine = arenaPower(now);
    _needArena(mine > 0, 'no_hero');
    final pool = [
      for (final c in candidates)
        if (c.data.arenaTeam(now) case final t when t.isNotEmpty)
          (c: c, team: t, power: c.data.teamPower(t, now)),
    ]..shuffle(rng);
    final names = [...ArenaRules.npcNames]..shuffle(rng);
    final size = min(5, _strongest(now).length);
    final out = <ArenaOffer>[];
    for (final tier in ArenaRules.slots) {
      final (lo, hi) = ArenaRules.band(tier);
      final i = pool.indexWhere(
        (p) => p.power >= mine * lo && p.power < mine * hi,
      );
      if (i >= 0) {
        final p = pool.removeAt(i);
        out.add(
          ArenaOffer(
            id: p.c.id,
            name: p.c.name,
            tier: tier,
            power: p.power,
            heroes: p.team,
          ),
        );
      } else {
        out.add(
          ArenaOffer(
            name: names.removeLast(),
            tier: tier,
            power: (mine * ArenaRules.npcFactor(tier)).round(),
            heroes: [
              for (final h in ([...coreHeroes]..shuffle(rng)).take(size)) h.id,
            ],
          ),
        );
      }
    }
    arena.offers = out;
  }

  /// Liste yoksa kurar (günün ilk açılışı ya da savaştan sonra; ücretsiz).
  void ensureArenaOffers(List<ArenaCandidate> c, int now, Random rng) {
    arena.roll(now);
    if (arena.offers.isEmpty) rollArenaOffers(c, now, rng);
  }

  void refreshArenaOffers(List<ArenaCandidate> c, int now, Random rng) {
    arena.roll(now);
    spend(akce: arena.refreshCostOn(now));
    rollArenaOffers(c, now, rng);
    arena.refreshes++;
  }

  void buyArenaFight(int now) {
    arena.roll(now);
    final cost = arena.extraCostOn(now);
    _needArena(cost != null, 'sold_out');
    spend(akce: cost!);
    arena.extra++;
  }

  /// Gezgin kamın tarafı: oyuncunun en güçlü takımının ortalama gelişimi,
  /// güç basamağına göre ölçeklenmiş.
  SideSetup _npcSide(ArenaOffer o, int now) {
    final best = _strongest(now).take(5).toList();
    var tier = 0, bonus = 0;
    var stat = 0.0;
    for (final h in best) {
      tier += ownedTier(h.id);
      bonus += bonusStarsOf(h.id);
      stat += levelStatFactor(levelOf(h.id));
    }
    final n = best.length;
    final f = stat / n * ArenaRules.npcFactor(o.tier);
    final units = [
      for (final id in o.heroes)
        UnitSetup(
          def: coreHeroById[id]!,
          ownedTier: (tier / n).round().clamp(1, 3),
          bonusStars: (bonus / n).round(),
          baseStats: coreHeroById[id]!.baseStats.scaled(f),
        ),
    ];
    return SideSetup(
      field: units.take(3).toList(),
      bench: units.skip(3).toList(),
      miracles: unlockedMiraclesFor(storyDone),
    );
  }

  /// Seçilen rakibe saldırı: hak düşer, liste kapanır, takım kaydedilir.
  /// Oyuncu kalan canla, rakip tam canla girer (ganimetli savaş kuralı).
  /// [rival]: rakip oyuncunun sunucudaki verisi (hesap silindiyse null:
  /// aynı kahramanlarla gezgin kam savaşır).
  BattleRecord startArena(
    int pick,
    Object? team,
    PlayerData? rival,
    int now,
    Random rng,
  ) {
    arena.roll(now);
    _needArena(pick >= 0 && pick < arena.offers.length, 'bad_opponent');
    _needArena(arena.fightsLeft(now) > 0, 'no_ticket');
    final o = arena.offers[pick];
    final a = pvpSide(this, team, fullHp: false, now: now);
    _needArena(
      [
        for (final id in team as List) coreHeroById[id]!,
      ].any((h) => hpOf(h.id, maxHp(h, now), now) > 0),
      'no_health',
    );
    final b = o.npc || rival == null
        ? _npcSide(o, now)
        : pvpSide(rival, rival.arenaTeam(now), fullHp: true, now: now);
    arena
      ..used += 1
      ..offers = const [];
    teams['arena'] = [for (final id in team) '$id'];
    final (win, loss) = ArenaRules.san(o.tier);
    return BattleRecord(
      kind: 'hazirlik',
      setupJson: encodeSetup(
        BattleSetup(
          mode: BattleMode.practice,
          seed: rng.nextInt(0x7fffffff),
          firstSide: rng.nextBool() ? Side.a : Side.b,
          a: a,
          b: b,
        ),
      ),
      humans: {Side.a},
      botSide: Side.b,
      bot: BotPreset.bilge.personality,
      rewards: true,
      meta: {
        'arena': {
          if (o.id != null) 'id': o.id,
          'name': o.name,
          'tier': o.tier.name,
          'win': win,
          'loss': loss,
        },
      },
    );
  }

  /// Savaştan çıkıldı (yenilgi): ganimet yok, kaybedilen can kalır.
  void quitArena(BattleRecord rec, List<BattleAction> log, int now) {
    final battle = Battle.start(rec.setup());
    for (final a in log) {
      battle.apply(a);
    }
    applyBattleHp(battle.state, rec.humans.first, now);
  }
}
