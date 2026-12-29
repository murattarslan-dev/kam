/// Sunucudaki savaş (Murat 20 Ara: bot ve hikaye dahil her savaş
/// sunucuda). Savaş `battles` satırında durur: kayıt ([BattleRecord])
/// `battles.setup`'ta, hamleler `battle_moves`'ta. Her istekte günlük
/// baştan oynatılır, gelen hamle doğrulanır, sıra bottaysa bot sunucuda
/// oynar; yeni hamleler `battle:<id>` odasından herkese yayınlanır.
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

import 'arena.dart';
import 'battle_stats.dart';
import 'boss_event.dart';
import 'market.dart';
import 'player.dart';
import 'progress_rules.dart';
import 'story.dart';
import 'story_battles.dart';
import 'toz.dart';
import 'tournament.dart';
import 'worlds.dart';

/// Mucizeler hikayede kitap kitap açılır: kitabın son bölümü bitince o
/// tengrinin üç mucizesi (istemci lib/app/story/miracle_unlocks.dart).
const Map<Tengri, String> miracleUnlockChapter = {
  Tengri.erlik: 'b1_9',
  Tengri.ulgen: 'b2_10',
  Tengri.kayra: 'b3_7',
};

/// [storyDone] tamamlanan ana bölüm sayısıyla açık mucizeler.
Set<MiracleId> unlockedMiraclesFor(int storyDone) {
  bool open(Tengri t) {
    final i = storyChapterIds.indexOf(miracleUnlockChapter[t]!);
    return i >= 0 && storyDone > i;
  }

  return {
    for (final d in miracleDefs.values)
      if (open(d.tengri)) d.id,
  };
}

/// Bütün mucizeler (tam gelişmiş maç).
Set<MiracleId> get allMiracles => {for (final d in miracleDefs.values) d.id};

HeroDef? coreHeroOf(String id) => coreHeroById[id];

TozDef? coreTozOf(String id) {
  for (final r in gearRecipes) {
    if (r.manual?.id == id) return r.manual;
  }
  return null;
}

/// Savaşın hangi dünyanın hangi bölümü olduğu.
class WorldRun {
  const WorldRun({
    required this.world,
    required this.floor,
    required this.week,
    required this.seed,
    this.miracles = const {},
  });

  final World world;
  final int floor;
  final int week;
  final int seed;
  final Set<MiracleId> miracles;

  Map<String, Object?> toJson() => {
    'id': world.name,
    'floor': floor,
    'week': week,
    'seed': seed,
    'miracles': [for (final m in miracles) m.name],
  };

  factory WorldRun.fromJson(Map<String, Object?> j) => WorldRun(
    world: World.values.byName(j['id'] as String),
    floor: (j['floor'] as num).toInt(),
    week: (j['week'] as num).toInt(),
    seed: (j['seed'] as num).toInt(),
    miracles: {
      for (final m in j['miracles'] as List? ?? const [])
        MiracleId.values.byName(m as String),
    },
  );
}

/// Savaşın kaydı: kurulum (hikayede bölüm kimliği, çünkü senaryolu
/// kurulum JSON'a çevrilmez), kim oynuyor, bot ayarları.
class BattleRecord {
  BattleRecord({
    required this.kind,
    this.story,
    this.rules = 1,
    this.lineup,
    this.world,
    this.boss,
    this.setupJson,
    this.team = const [],
    required this.humans,
    this.botSide,
    this.bot = const BotPersonality(),
    this.difficulty = BotDifficulty.usta,
    this.tankFirst = false,
    this.rewards = false,
    this.meta = const {},
  });

  /// Sunucunun savaşa iliştirdiği bilgiler (ör. turnuva maçı); kurallar
  /// okumaz, Edge işlevi savaş bitince kullanır.
  final Map<String, Object?> meta;

  /// `battles.kind`: 'hikaye' ya da 'hazirlik'.
  final String kind;
  final String? story;

  /// Hikaye savaşının kural sürümü ([storyRules]); kayıtta yoksa eski.
  final int rules;

  /// Hikayede oyuncunun kurduğu diziliş; yoksa sahnenin kadrosu.
  final StoryLineup? lineup;

  /// Üç Dünya bölümü: rakip (boss dahil) JSON'a yazılmaz, bölümden kurulur.
  final WorldRun? world;

  /// Etkinliğin ortak boss'u.
  final BossRun? boss;
  final Map<String, Object?>? setupJson;

  /// Hikayede oyuncunun kendi kahramanları (savaş açılırkenki gelişim).
  final List<UnitSetup> team;

  /// Oyuncunun oynadığı taraflar.
  final Set<Side> humans;
  final Side? botSide;
  final BotPersonality bot;
  final BotDifficulty difficulty;
  final bool tankFirst;

  /// Oyuncuya bir şey kazandırıyor mu: hikayede bölüm geçilene dek yalnız gelişim
  /// (ganimeti bölüm verir), hazırlıkta hiçbir şey.
  final bool rewards;

  BattleSetup setup() {
    if (story != null) {
      final def = storyBattleDefs[story];
      if (def == null) throw const GameRuleError('bad_story');
      return def.setupWith(
        {for (final u in team) u.def.id: u},
        rules: rules,
        lineup: lineup,
      );
    }
    if (world case final w?) {
      return worldSetup(
        world: w.world,
        floor: w.floor,
        week: w.week,
        seed: w.seed,
        team: team,
        miracles: w.miracles,
      );
    }
    if (boss case final b?) return b.setup(team);
    return decodeSetup(setupJson!, heroById: coreHeroOf, tozById: coreTozOf);
  }

  Map<String, Object?> toJson() => {
    'kind': kind,
    if (story != null) 'story': story,
    if (rules > 1) 'rules': rules,
    if (lineup != null) 'lineup': lineup!.toJson(),
    if (world != null) 'world': world!.toJson(),
    if (boss != null) 'boss': boss!.toJson(),
    if (setupJson != null) 'setup': setupJson,
    if (team.isNotEmpty) 'team': [for (final u in team) encodeUnit(u)],
    'humans': [for (final s in humans) s.name],
    if (botSide != null) 'botSide': botSide!.name,
    'bot': bot.toJson(),
    'difficulty': difficulty.name,
    if (tankFirst) 'tankFirst': true,
    if (rewards) 'rewards': true,
    if (meta.isNotEmpty) 'meta': meta,
  };

  factory BattleRecord.fromJson(Map<String, Object?> j) {
    Side side(Object? v) => Side.values.byName(v as String);
    return BattleRecord(
      kind: j['kind'] as String? ?? 'hazirlik',
      story: j['story'] as String?,
      rules: (j['rules'] as num?)?.toInt() ?? 1,
      lineup: StoryLineup.fromJson(j['lineup']),
      world: j['world'] is Map
          ? WorldRun.fromJson(Map<String, Object?>.from(j['world'] as Map))
          : null,
      boss: j['boss'] is Map
          ? BossRun.fromJson(Map<String, Object?>.from(j['boss'] as Map))
          : null,
      setupJson: (j['setup'] as Map?)?.cast<String, Object?>(),
      team: [
        for (final u in j['team'] as List? ?? const [])
          decodeUnit(
            Map<String, Object?>.from(u as Map),
            heroById: coreHeroOf,
            tozById: coreTozOf,
          ),
      ],
      humans: {for (final s in (j['humans'] as List? ?? const [])) side(s)},
      botSide: j['botSide'] == null ? null : side(j['botSide']),
      bot: BotPersonality.fromJson(
        (j['bot'] as Map?)?.cast<String, Object?>() ?? const {},
      ),
      difficulty:
          BotDifficulty.values.asNameMap()[j['difficulty']] ??
          BotDifficulty.usta,
      tankFirst: j['tankFirst'] == true,
      rewards: j['rewards'] == true,
      meta: (j['meta'] as Map?)?.cast<String, Object?>() ?? const {},
    );
  }
}

/// Savaşı kurar. Hikaye: senaryonun kahramanları kilitli, kalan yerler
/// oyuncunun seçimi (`team`; göndermeyen eski uygulamada sahnenin kadrosu);
/// oyuncununkiler kendi gelişimiyle ve tam canla girer. Hazırlık: oyuncunun
/// kahramanları gelişimiyle ama tam canla, rakip seçtiği kahramanlar
/// seçtiği kademe/seviyeyle; bot rakip.
BattleRecord startBattle(
  PlayerData d,
  Map<String, Object?> args,
  int now,
  Random rng,
) {
  final kind = args['kind'];
  if (kind == 'story') {
    final id = args['story'];
    final def = storyBattleDefs[id];
    if (id is! String || def == null) throw const GameRuleError('bad_story');
    StoryLineup? lineup;
    if (args['team'] case final List picks) {
      lineup = storyTeam(d, def).lineup([for (final h in picks) '$h']);
      if (lineup == null) throw const GameRuleError('bad_team');
    }
    final team = [
      for (final h in {
        ...?lineup?.field,
        ...?lineup?.bench,
        // Sahnenin kadrosu ya da savaş içinde gelenler.
        ...lineup == null ? def.teamIds : def.spawnIds,
      })
        if (d.owns(h) && !def.guests.contains(h))
          _fullHp(d.unitSetup(coreHeroById[h]!, now)),
    ];
    return BattleRecord(
      kind: 'hikaye',
      story: id,
      rules: ((args['rules'] as num?)?.toInt() ?? 1).clamp(1, storyRules),
      lineup: lineup,
      team: team,
      rewards: team.isNotEmpty && d.firstPlay(storyBattleChapter[id]!),
      humans: {Side.a},
      botSide: Side.b,
      bot: def.bot,
      difficulty: def.difficulty,
      tankFirst: def.tankFirst,
    );
  }
  if (kind == 'world') {
    // Üç Dünya: sıradaki bölüm; bölümü istemci değil kayıt belirler.
    d.checkWorldsOpen();
    final w = World.values.asNameMap()[args['world']];
    if (w == null) throw const GameRuleError('bad_args');
    final side = pvpSide(d, args['team'], fullHp: !w.remainingHp, now: now);
    final team = [...side.field, ...side.bench];
    if (team.any((u) => !w.allows(u.def))) {
      throw const GameRuleError('team_rule');
    }
    if (w.remainingHp && team.any((u) => u.hpRatio <= 0)) {
      throw const GameRuleError('hero_down');
    }
    final floor = d.worldFloor(w, now);
    return BattleRecord(
      kind: 'hazirlik',
      world: WorldRun(
        world: w,
        floor: floor,
        week: WorldRules.weekOf(now),
        seed: rng.nextInt(0x7fffffff),
        miracles: side.miracles,
      ),
      team: team,
      rewards: true,
      humans: {Side.a},
      botSide: Side.b,
      bot: BotPreset.values[floor % BotPreset.values.length].personality,
    );
  }
  if (kind == 'boss') {
    return d.startBoss(args['level'], args['team'], now, rng);
  }
  if (kind == 'copy') {
    // Dijital kopya (ganimetsiz): rakibin kayıtlı PvP takımı, sunucudaki
    // gelişimiyle ve tam canla; Edge işlevi rakibin verisini rivalState'e
    // koyar (istemcinin gönderdiği yok sayılır).
    final rs = args['rivalState'];
    if (rs is! Map) throw const GameRuleError('not_found');
    final rival = PlayerData.fromJson(Map<String, Object?>.from(rs))
      ..normalize();
    final maxed = args['maxed'] == true;
    final team = maxed ? maxedCopyTeam(rival, rng) : rival.teams['pvp'];
    final SideSetup b;
    try {
      b = maxed
          ? maxedSide(team)
          : pvpSide(rival, team, fullHp: true, now: now);
    } on GameRuleError {
      throw const GameRuleError('no_team');
    }
    final a = maxed
        ? maxedSide(args['team'])
        : pvpSide(d, args['team'], fullHp: true, now: now);
    final setup = BattleSetup(
      mode: BattleMode.practice,
      seed: rng.nextInt(0x7fffffff),
      firstSide: Side.a,
      a: a,
      b: b,
    );
    return BattleRecord(
      kind: 'hazirlik',
      setupJson: encodeSetup(setup),
      humans: {Side.a},
      botSide: Side.b,
      bot: BotPreset.bilge.personality,
    );
  }
  if (kind == 'arena') {
    // Sıralama savaşı; rakip oyuncunun verisini Edge rivalState'e koyar.
    final rs = args['rivalState'];
    return d.startArena(
      (args['offer'] as num?)?.toInt() ?? -1,
      args['team'],
      rs is Map
          ? (PlayerData.fromJson(Map<String, Object?>.from(rs))..normalize())
          : null,
      now,
      rng,
    );
  }
  if (kind == 'tournament') {
    // Turnuva lig maçı (ganimetsiz, tam can): taraflar katılımda sunucunun
    // kurduğu takımlar; rakip yoksa oyuncunun yansıması (Ayna Bekçisi).
    // Edge işlevi mySide/rivalSide/meta'yı koyar.
    SideSetup side(Object? raw) {
      if (raw is! Map) throw const GameRuleError('no_entry');
      return decodeSide(
        Map<String, Object?>.from(raw),
        heroById: coreHeroOf,
        tozById: coreTozOf,
      );
    }

    // Takım kimlikleri geldiyse taraf oyuncunun güncel verisinden kurulur
    // (can anahtarı: tam ya da kalan can); gelmediyse kayıttaki kadro.
    final rules = TourRules.fromJson(
      (args['rules'] as Map?)?.cast<String, Object?>(),
    );
    final a = args['team'] is List
        ? tourSide(d, args['team'], rules, now)
        : side(args['mySide']);
    final b = args['rivalSide'] == null ? a : side(args['rivalSide']);
    final setup = BattleSetup(
      mode: BattleMode.practice,
      seed: rng.nextInt(0x7fffffff),
      firstSide: Side.a,
      a: a,
      b: b,
    );
    return BattleRecord(
      kind: 'hazirlik',
      setupJson: encodeSetup(setup),
      humans: {Side.a},
      botSide: Side.b,
      bot: BotPreset.bilge.personality,
      meta: (args['meta'] as Map?)?.cast<String, Object?>() ?? const {},
    );
  }
  if (kind != 'practice') throw const GameRuleError('bad_args');

  final maxed = args['maxed'] == true;
  final mine = _teamHeroes(args['team']);
  final rival = _teamHeroes(args['rival']);
  var rivalTier = (args['rivalTier'] as num?)?.toInt() ?? 0;
  if (rivalTier <= 0) {
    // "Kendi": oyuncunun seçtiklerinin en yüksek kademesi (denk rakip).
    rivalTier = 1;
    for (final h in mine) {
      rivalTier = max(rivalTier, maxed ? 3 : d.ownedTier(h.id));
    }
  }
  rivalTier = rivalTier.clamp(1, 3);
  final rivalLevel = ((args['rivalLevel'] as num?)?.toInt() ?? 1).clamp(1, 50);

  // Hazırlıkta can harcanmaz: herkes tam canla girer.
  UnitSetup own(HeroDef h) =>
      maxed ? maxedUnit(h) : _fullHp(d.unitSetup(h, now));

  UnitSetup foe(HeroDef h) => UnitSetup(
    def: h,
    ownedTier: rivalTier,
    baseStats: h.baseStats.scaled(levelStatFactor(rivalLevel)),
  );

  final miracles = maxed ? allMiracles : unlockedMiraclesFor(d.storyDone);
  final first = switch (args['first']) {
    'a' => Side.a,
    'b' => Side.b,
    _ => rng.nextBool() ? Side.a : Side.b,
  };
  final setup = BattleSetup(
    mode: BattleMode.practice,
    seed: rng.nextInt(0x7fffffff),
    firstSide: first,
    a: SideSetup(
      field: [for (final h in mine.take(3)) own(h)],
      bench: [for (final h in mine.skip(3)) own(h)],
      miracles: miracles,
    ),
    b: SideSetup(
      field: [for (final h in rival.take(3)) foe(h)],
      bench: [for (final h in rival.skip(3)) foe(h)],
      miracles: miracles,
    ),
  );
  final diff =
      BotDifficulty.values.asNameMap()[args['difficulty']] ??
      BotDifficulty.usta;
  return BattleRecord(
    kind: 'hazirlik',
    setupJson: encodeSetup(setup),
    humans: {Side.a},
    botSide: Side.b,
    bot: BotPersonality.fromJson(
      (args['bot'] as Map?)?.cast<String, Object?>() ?? const {},
    ),
    difficulty: diff,
  );
}

/// Oyuncunun [def] savaşındaki kilitli ve seçilebilir kahramanları.
StoryTeam storyTeam(PlayerData d, StoryBattleDef def) =>
    StoryTeam(def, heroes: coreHeroById.keys, owns: d.owns);

/// Oyuncunun son hikaye takımının adı (teams).
const storyTeamKey = 'story';

/// Aynı kurulum, tam canla.
UnitSetup _fullHp(UnitSetup u) => UnitSetup(
  def: u.def,
  ownedTier: u.ownedTier,
  bonusStars: u.bonusStars,
  baseStats: u.baseStats,
  disobeyChance: u.disobeyChance,
  gear: u.gear,
);

/// Günlükteki bir hamle: numara, hamle (wire), taraf, sonraki durum özeti.
class LoggedMove {
  const LoggedMove(this.n, this.action, this.hash, {this.bot = false});

  final int n;
  final BattleAction action;
  final int hash;
  final bool bot;

  Map<String, Object?> toJson() => {
    'n': n,
    'm': encodeAction(action),
    'h': hash,
    'side': action.side.name,
    if (bot) 'bot': true,
  };
}

class MoveOutcome {
  MoveOutcome(this.moves, this.battle);

  /// Bu istekte günlüğe eklenen hamleler (oyuncununki + botunkiler).
  final List<LoggedMove> moves;
  final Battle battle;

  BattleOutcome? get outcome => battle.state.outcome;
}

/// Oyuncunun hamlesini uygular, sıra bottaysa botu oynatır. [n] oyuncunun
/// gönderdiği hamle numarası (günlükteki son numara + 1 olmalı; aynı
/// hamlenin iki kez işlenmesini önler).
MoveOutcome playMove(
  BattleRecord record,
  List<BattleAction> log,
  BattleAction action,
  int n,
) {
  if (n != log.length + 1) throw const GameRuleError('move_no');
  if (!record.humans.contains(action.side)) {
    throw const GameRuleError('not_your_side');
  }
  final Battle battle;
  try {
    battle = Battle.replay(record.setup(), log);
  } on StateError {
    throw const GameRuleError('bad_log');
  }
  if (battle.state.isOver) throw const GameRuleError('battle_over');
  final res = battle.apply(action);
  if (!res.accepted)
    throw GameRuleError('rejected:${res.rejection!.code.name}');
  final moves = <LoggedMove>[LoggedMove(n, action, battle.state.hash)];
  _runBot(record, battle, moves, n);
  return MoveOutcome(moves, battle);
}

/// Sıra bottaysa (ya da bot bir çekilmeyi cevaplayacaksa) botu oynatır;
/// hamleleri [moves]'a ekler. [n] günlükteki son hamle numarası.
void _runBot(
  BattleRecord record,
  Battle battle,
  List<LoggedMove> moves,
  int n,
) {
  final botSide = record.botSide;
  if (botSide != null) {
    final bot = Bot(
      botSide,
      personality: record.bot,
      difficulty: record.difficulty,
      tankFirst: record.tankFirst,
      seed: record.setup().seed + n,
    );
    var next = n;
    bool push(BattleAction a) {
      final r = battle.apply(a);
      if (!r.accepted) return false;
      moves.add(LoggedMove(++next, a, battle.state.hash, bot: true));
      return true;
    }

    final s = battle.state;
    var guard = 0;
    while (!s.isOver && guard < 400) {
      // Bot töreye uyar: çekilen oyuncuya izin verir.
      if (s.pendingRetreat != null && s.pendingRetreat != botSide) {
        if (!push(RetreatAnswer(botSide, allow: true))) break;
        continue;
      }
      if (s.current != botSide || s.pendingRetreat != null) break;
      final sira = s.sira;
      final tried = <String>{};
      var inner = 0;
      while (!s.isOver && s.current == botSide && s.sira == sira) {
        guard++;
        final a = inner++ > 40 ? Pass(botSide) : bot.next(battle, tried);
        if (!push(a) && a is Pass) break;
      }
      if (s.current == botSide && s.sira == sira && !s.isOver) break;
    }
  }
}

/// Savaş açılırken ilk sıra bottaysa botun hamleleri.
MoveOutcome openingMoves(BattleRecord record) {
  final battle = Battle.start(record.setup());
  final moves = <LoggedMove>[];
  _runBot(record, battle, moves, 0);
  return MoveOutcome(moves, battle);
}

/// Biten savaşın oyuncu tarafı için gelişim ve ganimet (yalnız ganimetli
/// savaşlarda). Katkı puanı için günlük olaylarla baştan oynatılır.
BattleRewards settleBattle(
  PlayerData d,
  BattleRecord record,
  List<BattleAction> log, {
  required Side me,
  required bool pvp,
  required Random rng,
  required int now,
}) {
  final battle = Battle.start(record.setup());
  final stats = BattleStats()..add(battle.state, battle.openingEvents);
  for (final a in log) {
    final r = battle.apply(a);
    if (r.accepted) stats.add(battle.state, r.events);
  }
  final s = battle.state;
  if (record.world case final w?) {
    return _settleWorld(d, w, battle, stats, me, rng, now);
  }
  // Hikayede yalnız oyuncunun kendi kahramanları gelişir (misafirler değil).
  final story = record.story != null;
  final own = {for (final u in record.team) u.def.id};
  return d.applyBattle(
    growthOnly: story,
    xpFactor: record.rules < 2
        ? 1
        : storyBattleDefs[record.story]?.pace.xp ?? 1,
    team: [
      for (final u in s.sideOf(me).units)
        if (!story || own.contains(u.def.id))
          BattleUnitResult(
            heroId: u.def.id,
            score: stats.of(u.id).score,
            fought: u.location != UnitLocation.bench,
            alive: u.isAlive,
            hpRatio: u.hpRatio,
            sacrificed: u.sacrificed,
          ),
    ],
    won: s.outcome?.winner == me,
    defeated: [
      for (final u in s.sideOf(me.other).units)
        if (!u.isAlive) u.def.element,
    ],
    pvp: pvp,
    rng: rng,
    now: now,
  );
}

/// Geçilen dünya bölümü: XP, uyum ve bölümün ganimeti (can ayrıca,
/// yalnız Bozkır'da işlenir).
BattleRewards _settleWorld(
  PlayerData d,
  WorldRun w,
  Battle battle,
  BattleStats stats,
  Side me,
  Random rng,
  int now,
) {
  final (loot, _, opened) = d.finishFloor(w.world, w.floor, w.week, now, rng);
  return d.applyBattle(
    growthOnly: true,
    fixedLoot: (loot, opened),
    team: [
      for (final u in battle.state.sideOf(me).units)
        BattleUnitResult(
          heroId: u.def.id,
          score: stats.of(u.id).score,
          fought: u.location != UnitLocation.bench,
          alive: u.isAlive,
          hpRatio: u.hpRatio,
          sacrificed: u.sacrificed,
        ),
    ],
    won: true,
    defeated: const [],
    pvp: false,
    rng: rng,
    now: now,
  );
}

/// İstemcinin seçtiği takım: 1-5 ayrı kahraman (sahiplik aranmaz).
List<HeroDef> _teamHeroes(Object? raw) {
  if (raw is! List || raw.isEmpty || raw.length > 5) {
    throw const GameRuleError('bad_team');
  }
  final out = <HeroDef>[];
  for (final id in raw) {
    final h = id is String ? coreHeroById[id] : null;
    if (h == null || out.contains(h)) throw const GameRuleError('bad_team');
    out.add(h);
  }
  return out;
}

/// Tam gelişmiş maçta oyuncunun kayıtlı takımının adı (teams).
const maxedTeamKey = 'tam';

/// Tam gelişmiş kahraman (Murat 23 Ara): 3. kademe, 50. seviye, bütün
/// yıldızlar, tam can. Araştırma, Töz donanımı ve uyum sayılmaz.
UnitSetup maxedUnit(HeroDef h) => UnitSetup(
  def: h,
  ownedTier: 3,
  bonusStars: Rules.starsPerTier,
  baseStats: h.baseStats.scaled(levelStatFactor(XpRules.maxLevel)),
);

/// Tam gelişmiş maçta bir taraf: oyuncu bütün kahramanlardan seçer, bütün
/// mucizeler açıktır.
SideSetup maxedSide(Object? team) {
  final heroes = _teamHeroes(team);
  return SideSetup(
    field: [for (final h in heroes.take(3)) maxedUnit(h)],
    bench: [for (final h in heroes.skip(3)) maxedUnit(h)],
    miracles: allMiracles,
  );
}

/// Tam gelişmiş maçta kopyanın takımı: son tam gelişmiş takımı, yoksa PvP
/// takımı, o da yoksa rastgele beş kahraman.
List<String> maxedCopyTeam(PlayerData rival, Random rng) {
  for (final k in const [maxedTeamKey, 'pvp']) {
    final t = rival.teams[k] ?? const <String>[];
    if (t.isNotEmpty) return t.take(5).toList();
  }
  return (coreHeroById.keys.toList()..shuffle(rng)).take(5).toList();
}

/// PvP'de oyuncunun tarafı (Murat 20 Ara: kadroyu sunucu kurar, istemci
/// yalnız kahraman kimliklerini seçer). Ganimetsiz maçta tam canla,
/// ganimetlide kalan canla girer.
SideSetup pvpSide(
  PlayerData d,
  Object? team, {
  required bool fullHp,
  required int now,
}) {
  if (team is! List || team.isEmpty || team.length > 5) {
    throw const GameRuleError('bad_team');
  }
  final heroes = <HeroDef>[];
  for (final id in team) {
    final h = id is String ? coreHeroById[id] : null;
    if (h == null || heroes.contains(h) || !d.owns(h.id)) {
      throw const GameRuleError('bad_team');
    }
    heroes.add(h);
  }
  UnitSetup unit(HeroDef h) {
    final u = d.unitSetup(h, now);
    return fullHp ? _fullHp(u) : u;
  }

  return SideSetup(
    field: [for (final h in heroes.take(3)) unit(h)],
    bench: [for (final h in heroes.skip(3)) unit(h)],
    miracles: unlockedMiraclesFor(d.storyDone),
  );
}
