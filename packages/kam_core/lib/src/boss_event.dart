/// Ortak boss etkinliği (Murat 29 Ara: plan onaylı): Erlik'in Kapısı.
///
/// - Günde 3 savaş, tam canla. Erlik oyuncunun takımına göre güçlenir;
///   oyuncu zorluğu (×1, ×2, ×4) seçer, hasar puanı aynı oranda artar.
/// - Savaşın puanı Erlik'in canından eksilen paydır (binde) × zorluk. Puan
///   her hamlede yazılır: yarım bırakılan savaşın hasarı da sayılır.
/// - Bütün oyuncuların puanı tek bir kapıyı aşındırır; hedef katılan oyuncu
///   sayısıyla büyür. Her çeyrekte katılan herkes ödül alır.
/// - Günde 3 görev nişan verir; nişan etkinlik dükkânında harcanır, artanı
///   bitişte akçeye döner. Nişan kristalle satılmaz.
///
/// Ortak toplam ve sıralama Supabase'de (event_entries); Edge işlevi
/// oyuncunun puanını oraya yazar, kapının durumunu `gate` olarak verir.
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

import 'battle_session.dart';
import 'chests.dart';
import 'looks.dart';
import 'market.dart';
import 'player.dart';
import 'progress_rules.dart';
import 'tournament.dart';

class BossEvent {
  const BossEvent({
    required this.id,
    required this.startsMs,
    required this.endsMs,
  });

  final String id;
  final int startsMs;
  final int endsMs;

  bool started(int now) => now >= startsMs;
  bool ended(int now) => now >= endsMs;
  bool active(int now) => started(now) && !ended(now);
}

/// Erlik'in Kapısı: 22 Ocak 00:00 - 31 Ocak 2027 gece yarısı (Türkiye).
final erlikGate = BossEvent(
  id: 'erlik_2027',
  startsMs: DateTime.utc(2027, 1, 21, 21).millisecondsSinceEpoch,
  endsMs: DateTime.utc(2027, 1, 31, 21).millisecondsSinceEpoch,
);

/// Erlik'in gücü; puan da aynı oranda çarpılır.
enum BossLevel {
  one(1, 1, 1),
  two(2, 1.4, 1.3),
  four(4, 2, 1.7);

  const BossLevel(this.factor, this.hp, this.attack);

  /// Puan çarpanı.
  final int factor;

  final double hp;
  final double attack;
}

/// Günün görevi.
enum EventTask {
  /// Erlik'le savaşmak.
  boss(3),

  /// Etkinlik dışında savaş bitirmek (hikaye, arena, Üç Dünya, hazırlık).
  battle(2),

  /// Sandık açmak.
  chest(1),

  /// Pazarda takas yapmak ya da raftan almak.
  market(1);

  const EventTask(this.goal);

  final int goal;
}

/// Etkinlik dükkânındaki mal.
enum EventGood {
  frame(200, 1),
  shards(30, 5),
  chest(70, 2),
  akce(20, 10);

  const EventGood(this.price, this.limit);

  /// Nişan bedeli.
  final int price;

  /// Etkinlik boyunca en çok kaç kez alınır.
  final int limit;
}

abstract final class BossRules {
  static const fightsPerDay = 3;

  /// Erlik'in bütün canı kaç puan (×1 zorlukta).
  static const fullPoints = 1000;

  static const taskBadges = 10;

  /// Üç görevi de bitirenin ek ödülü: on günde 100 kristal.
  static const dayCrystals = 10;

  /// Artan nişanın bitişteki karşılığı.
  static const badgeAkce = 50;

  static const goodShards = 5;
  static const goodAkce = 1500;
  static const goodFrame = 'frame_tamag';

  /// Kapının ayakta kalma gücü: katılan oyuncu başına puan (~11 savaş).
  static const gatePerPlayer = 5000;

  static const quarters = 4;

  /// Kapının her çeyreğinde katılan herkese.
  static const quarterPrizes = [
    TourPrize(akce: 2000, shards: 3),
    TourPrize(akce: 3000, shards: 5),
    TourPrize(akce: 4000, shards: 5),
    TourPrize(akce: 5000, shards: 10),
  ];

  /// Kapının açılan payı (0..1).
  static double gateOpen(int total, int players) =>
      players <= 0 ? 0 : min(1, total / (gatePerPlayer * players));

  /// Etkinlik bitince hasar sıralamasının ödülü; dereceye girmeyende null.
  static TourPrize? rankPrize(int rank) => switch (rank) {
    1 => const TourPrize(crystals: 100, shards: 15),
    2 || 3 => const TourPrize(crystals: 60, shards: 10),
    > 3 && <= 10 => const TourPrize(crystals: 30, shards: 5),
    _ => null,
  };

  /// Günün üç görevi: ilk ikisi sabit, üçüncüsü gün aşırı değişir.
  static List<EventTask> tasksOf(int now) => [
    EventTask.boss,
    EventTask.battle,
    ShelfRules.dayNumber(now).isEven ? EventTask.chest : EventTask.market,
  ];

  /// Erlik'in can ve saldırı çarpanı: takımın seviye ve kademesine uyar,
  /// araştırma ile donanım oyuncunun üstünlüğü olarak kalır. Az kişilik
  /// takımın karşısında canı azalır.
  static (double hp, double attack) scaleFor(
    PlayerData d,
    List<UnitSetup> team,
    BossLevel level,
  ) {
    var f = 0.0;
    for (final u in team) {
      f +=
          levelStatFactor(d.levelOf(u.def.id)) *
          Rules.tierStatFactor(u.ownedTier, bonusStars: u.bonusStars);
    }
    f /= team.length;
    return (
      hpScale * f * (team.length / 5) * level.hp,
      attackScale * f * level.attack,
    );
  }

  /// Denge benzetiminden: savaş 8-15 tur sürer, ortalama puan ~450; yüksek
  /// zorluk ortalamada biraz daha çok puan verir.
  static const hpScale = 0.8;
  static const attackScale = 3.0;
}

/// Savaşın kaydındaki Erlik: gücü savaş açılırken belirlenir.
class BossRun {
  const BossRun({
    required this.event,
    required this.level,
    required this.hp,
    required this.attack,
    required this.seed,
    this.miracles = const {},
  });

  final String event;
  final BossLevel level;
  final double hp;
  final double attack;
  final int seed;
  final Set<MiracleId> miracles;

  Map<String, Object?> toJson() => {
    'event': event,
    'level': level.name,
    'hp': hp,
    'attack': attack,
    'seed': seed,
    'miracles': [for (final m in miracles) m.name],
  };

  factory BossRun.fromJson(Map<String, Object?> j) => BossRun(
    event: j['event'] as String,
    level: BossLevel.values.byName(j['level'] as String),
    hp: (j['hp'] as num).toDouble(),
    attack: (j['attack'] as num).toDouble(),
    seed: (j['seed'] as num).toInt(),
    miracles: {
      for (final m in j['miracles'] as List? ?? const [])
        MiracleId.values.byName(m as String),
    },
  );

  BattleSetup setup(List<UnitSetup> team) {
    const def = Roster.erlikEtkinlik;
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
        field: [
          UnitSetup(
            def: def,
            baseStats: Stats(
              hp: (def.baseStats.hp * hp).round(),
              attack: (def.baseStats.attack * attack).round(),
              defense: def.baseStats.defense,
            ),
          ),
        ],
        bench: const [],
        miracles: const {},
      ),
    );
  }

  /// Savaşın şu ana kadarki puanı: Erlik'e verilen bütün hasar (sonradan
  /// iyileşse de sayılır), canının payı olarak.
  int pointsOf(BattleSetup setup, Iterable<BattleAction> log) {
    final battle = Battle.start(setup);
    int hp() => battle.state.sideOf(Side.b).units.first.hp;
    var last = hp(), dealt = 0;
    final full = max(1, last);
    for (final a in log) {
      battle.apply(a);
      final now = hp();
      if (now < last) dealt += last - now;
      last = now;
    }
    return BossRules.fullPoints * dealt ~/ full * level.factor;
  }
}

/// Oyuncunun etkinlikteki durumu (player_state `event`).
class EventState {
  String id = '';
  int points = 0;
  int badges = 0;

  /// Süren savaşın şimdiye kadar yazılmış puanı.
  int run = 0;

  /// En iyi savaşın puanı.
  int best = 0;

  /// Ödülü alınmış çeyrekler (1..4).
  final Set<int> quarters = {};
  final Map<String, int> bought = {};

  /// Artan nişan akçeye çevrildi mi.
  bool closed = false;

  /// Günlük sayaçlar: gün, görev ilerlemesi, alınmış görevler.
  int day = 0;
  final Map<String, int> done = {};
  final Set<String> claimed = {};

  Map<String, Object?> toJson() => {
    'id': id,
    'points': points,
    'badges': badges,
    if (run > 0) 'run': run,
    if (best > 0) 'best': best,
    if (quarters.isNotEmpty) 'quarters': quarters.toList()..sort(),
    if (bought.isNotEmpty) 'bought': bought,
    if (closed) 'closed': true,
    'day': day,
    if (done.isNotEmpty) 'done': done,
    if (claimed.isNotEmpty) 'claimed': claimed.toList()..sort(),
  };

  void read(Map<Object?, Object?> j) {
    int i(Object? v) => (v as num?)?.toInt() ?? 0;
    id = j['id'] as String? ?? '';
    points = i(j['points']);
    badges = i(j['badges']);
    run = i(j['run']);
    best = i(j['best']);
    quarters.addAll([for (final q in j['quarters'] as List? ?? []) i(q)]);
    for (final e in (j['bought'] as Map? ?? const {}).entries) {
      bought['${e.key}'] = i(e.value);
    }
    closed = j['closed'] == true;
    day = i(j['day']);
    for (final e in (j['done'] as Map? ?? const {}).entries) {
      done['${e.key}'] = i(e.value);
    }
    claimed.addAll([for (final c in j['claimed'] as List? ?? []) '$c']);
  }

  void clear() {
    id = '';
    points = badges = run = best = day = 0;
    closed = false;
    quarters.clear();
    bought.clear();
    done.clear();
    claimed.clear();
  }
}

Never _no(String code) => throw GameRuleError(code);

extension BossProgress on PlayerData {
  /// Sayaçları bugüne ve sürmekte olan etkinliğe getirir; biten etkinliğin
  /// artan nişanını akçeye çevirir.
  void rollEvent(int now) {
    final s = event;
    if (s.id == erlikGate.id && erlikGate.ended(now) && !s.closed) {
      akce += s.badges * BossRules.badgeAkce;
      s.badges = 0;
      s.closed = true;
    }
    if (!erlikGate.active(now)) return;
    if (s.id != erlikGate.id) {
      s
        ..clear()
        ..id = erlikGate.id;
    }
    final today = ShelfRules.dayOf(now);
    if (s.day != today) {
      s
        ..day = today
        ..done.clear()
        ..claimed.clear();
    }
  }

  bool _today(int now) =>
      event.id == erlikGate.id && event.day == ShelfRules.dayOf(now);

  /// Görevin bugünkü ilerlemesi (en çok hedefi kadar).
  int taskDone(EventTask t, int now) =>
      _today(now) ? min(t.goal, event.done[t.name] ?? 0) : 0;

  bool taskClaimed(EventTask t, int now) =>
      _today(now) && event.claimed.contains(t.name);

  int bossFightsLeft(int now) =>
      BossRules.fightsPerDay -
      (_today(now) ? (event.done[EventTask.boss.name] ?? 0) : 0);

  /// Etkinlik sürerken görev ilerlemesi yazar.
  void countTask(EventTask t, int now) {
    if (!erlikGate.active(now)) return;
    rollEvent(now);
    event.done[t.name] = (event.done[t.name] ?? 0) + 1;
  }

  BattleRecord startBoss(Object? level, Object? team, int now, Random rng) {
    if (!erlikGate.started(now)) _no('not_started');
    if (erlikGate.ended(now)) _no('ended');
    final l = BossLevel.values.asNameMap()[level];
    if (l == null) _no('bad_args');
    rollEvent(now);
    if (bossFightsLeft(now) <= 0) _no('no_ticket');
    final side = pvpSide(this, team, fullHp: true, now: now);
    final units = [...side.field, ...side.bench];
    final (hp, attack) = BossRules.scaleFor(this, units, l);
    countTask(EventTask.boss, now);
    event.run = 0;
    return BattleRecord(
      kind: 'hazirlik',
      boss: BossRun(
        event: erlikGate.id,
        level: l,
        hp: hp,
        attack: attack,
        seed: rng.nextInt(0x7fffffff),
        miracles: side.miracles,
      ),
      team: units,
      humans: {Side.a},
      botSide: Side.b,
      bot: BotPreset.bilge.personality,
    );
  }

  /// Savaşın yeni puanını ([p]) toplama ekler; eklenen puanı döndürür.
  int addBossPoints(BossRun r, int p, int now) {
    if (event.id != r.event || !erlikGate.active(now)) return 0;
    final more = p - event.run;
    if (more <= 0) return 0;
    event
      ..run = p
      ..points += more
      ..best = max(event.best, p);
    return more;
  }

  void claimTask(String name, int now) {
    if (!erlikGate.active(now)) _no('ended');
    rollEvent(now);
    final t = BossRules.tasksOf(now).where((t) => t.name == name).firstOrNull;
    if (t == null) _no('bad_args');
    if (taskDone(t, now) < t.goal) _no('not_reached');
    if (!event.claimed.add(t.name)) _no('claimed');
    event.badges += BossRules.taskBadges;
    if (event.claimed.length == BossRules.tasksOf(now).length) {
      crystals += BossRules.dayCrystals;
    }
  }

  /// [gate] kapının açılan payı (binde); Edge işlevi ortak toplamdan koyar.
  TourPrize claimQuarter(int quarter, int gate) {
    if (event.id != erlikGate.id || event.points <= 0) _no('no_entry');
    if (quarter < 1 || quarter > BossRules.quarters) _no('bad_args');
    if (gate * BossRules.quarters < quarter * 1000) _no('not_reached');
    if (!event.quarters.add(quarter)) _no('claimed');
    final prize = BossRules.quarterPrizes[quarter - 1];
    grantPrize(prize);
    return prize;
  }

  int goodLeft(EventGood g) =>
      g == EventGood.frame && this.looks.contains(BossRules.goodFrame)
      ? 0
      : g.limit - (event.bought[g.name] ?? 0);

  void buyGood(String name, int now) {
    if (!erlikGate.active(now)) _no('ended');
    rollEvent(now);
    final g = EventGood.values.asNameMap()[name];
    if (g == null) _no('bad_args');
    if (goodLeft(g) <= 0) _no('sold_out');
    if (event.badges < g.price) _no('not_enough');
    event.badges -= g.price;
    event.bought[g.name] = (event.bought[g.name] ?? 0) + 1;
    switch (g) {
      case EventGood.frame:
        this.looks.add(BossRules.goodFrame);
        worn[LookKind.frame] = BossRules.goodFrame;
      case EventGood.shards:
        chestChoice += BossRules.goodShards;
      case EventGood.chest:
        chests[ChestKind.event] = chestsOf(ChestKind.event) + 1;
      case EventGood.akce:
        akce += BossRules.goodAkce;
    }
  }
}
