import 'dart:io';
import 'dart:math';

import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

/// Sonradan katılanlar ekibin gerisinden gelir.
const _late = {'huma', 'abra'};

/// [level]. seviye, [stars] yıldızlı ekip (1. kademe).
Map<String, UnitSetup> _team(StoryBattleDef def, int level, int stars) => {
  for (final id in def.teamIds)
    id: () {
      final late = _late.contains(id);
      final l = late ? (level > 5 ? level - 4 : 1) : level;
      final s = late ? (stars > 2 ? stars - 2 : 0) : stars;
      final h = coreHeroById[id]!;
      return UnitSetup(
        def: h,
        bonusStars: s,
        baseStats: h.baseStats.scaled(levelStatFactor(l)),
      );
    }(),
};

typedef _Result = ({double wins, double rounds});

double _winRate(
  StoryBattleDef def,
  BotDifficulty player,
  Map<String, UnitSetup> team, {
  int games = 100,
}) => _play(def, player, team, games: games).wins;

/// [player] zorluğundaki oyuncu güçlü vuruş ve Siper'i de kullanır.
_Result _play(
  StoryBattleDef def,
  BotDifficulty player,
  Map<String, UnitSetup> team, {
  int games = 100,
}) {
  var wins = 0, rounds = 0;
  for (var g = 0; g < games; g++) {
    final battle = Battle.start(def.setupWith(team));
    final bots = {
      Side.a: Bot(Side.a, difficulty: player, tactics: true, seed: g * 31 + 7),
      Side.b: Bot(
        Side.b,
        personality: def.bot,
        difficulty: def.difficulty,
        tankFirst: def.tankFirst,
        seed: g * 17 + 3,
      ),
    };
    var steps = 0, sira = -1;
    var tried = <String>{};
    while (!battle.state.isOver) {
      expect(steps++, lessThan(5000), reason: 'savaş takıldı');
      if (battle.state.sira != sira) {
        sira = battle.state.sira;
        tried = <String>{};
      }
      battle.apply(bots[battle.state.current]!.next(battle, tried));
    }
    if (battle.state.outcome!.winner == Side.a) wins++;
    rounds += battle.state.round;
  }
  return (wins: wins / games, rounds: rounds / games);
}

void main() {
  // Rakipler ekibin gelişimiyle güçlenir (Murat 22 Ara): önerilen
  // gelişimde savaş kazanılır; 3. sezonda gelişmemiş ekip kazanamaz.
  for (final e in storyBattleDefs.entries) {
    final def = e.value;
    if (def.scriptedLoss) continue;
    test('${e.key} dengesi', () {
      final t = def.target;
      final team = e.key.startsWith('p')
          ? const <String, UnitSetup>{}
          : _team(def, t.level, t.stars);
      final novice = _winRate(def, BotDifficulty.acemi, team);
      final (wins: skilled, :rounds) = _play(def, BotDifficulty.usta, team);
      // ignore: avoid_print
      print('${e.key} acemi $novice usta $skilled tur $rounds');
      expect(novice, greaterThanOrEqualTo(0.45));
      expect(skilled, greaterThanOrEqualTo(0.8));
      // Savaşlar uzamasın (Murat 24 Ara).
      expect(rounds, lessThanOrEqualTo(12));
      if (e.key.startsWith('b3')) {
        final raw = _winRate(def, BotDifficulty.usta, _team(def, 1, 0));
        expect(raw, lessThanOrEqualTo(0.35));
      }
    });
  }

  test('kısalan savaş gelişimi yavaşlatmaz: XP havuzu can kadar büyür', () {
    BattleRewards settle(double factor) => PlayerData.fromJson({}).applyBattle(
      team: const [
        BattleUnitResult(
          heroId: 'dagHani',
          score: 100000,
          fought: true,
          alive: true,
          hpRatio: 1,
          sacrificed: false,
        ),
      ],
      won: true,
      defeated: const [],
      pvp: false,
      rng: Random(1),
      now: 0,
      growthOnly: true,
      xpFactor: factor,
    );
    int xp(BattleRewards r) => r.heroes['dagHani']!.gain.total;
    expect(const StoryPace(0.5, 2).xp, 2);
    expect(xp(settle(2)), closeTo(2 * xp(settle(1)), 2));
  });

  test('p2_sahmeran: Şahmeran kazanır, savaş takılmaz', () {
    final def = storyBattleDefs['p2_sahmeran']!;
    expect(def.scriptedLoss, isTrue);
    expect(_winRate(def, BotDifficulty.usta, const {}), 0);
  });

  test('p2_sahmeran: tam 5 tur oynanır, sonra Şahmeran kazanır', () {
    final battle = Battle.start(storyBattleDefs['p2_sahmeran']!.setup());
    for (var tur = 1; tur <= 5; tur++) {
      expect(battle.state.isOver, isFalse, reason: 'tur $tur');
      expect(battle.state.round, tur);
      battle.apply(const Pass(Side.a));
      battle.apply(const Pass(Side.b));
    }
    expect(battle.state.outcome?.winner, Side.b);
  });

  test('ekibe katılacaklar ve Bayanay hikayede de 1. kademedir', () {
    UnitSetup foe(String id) => storyBattleDefs[id]!.setup().b.field.single;
    final units = [
      foe('b1_arcura'),
      foe('b1_bayanay'),
      foe('b1_kambar'),
      foe('b3_abra'),
      storyBattleDefs['b2_huma']!.setup().a.field.last,
      for (final e in storyBattleDefs['b1_tepegoz']!.setup().scenario)
        for (final o in e.then)
          if (o is SpawnUnit) o.unit,
    ];
    expect(units.map((u) => u.def.id), [
      'arcura',
      'bayanay',
      'kambar',
      'abra',
      'huma',
      'kambar',
    ]);
    for (final u in units) {
      expect((u.startTier, u.ownedTier), (1, 1), reason: u.def.id);
    }
  });

  test('savaş → bölüm listesi bölüm dosyalarıyla aynı', () {
    final found = <String, String>{};
    for (final f in Directory('../../assets/story').listSync()) {
      if (f is! File || !f.path.endsWith('.yaml')) continue;
      final id = f.uri.pathSegments.last.replaceAll('.yaml', '');
      for (final m in RegExp(
        r'^ +- battle: (\w+)',
        multiLine: true,
      ).allMatches(f.readAsStringSync())) {
        found[m[1]!] = id;
      }
    }
    expect(storyBattleChapter, found);
    expect(storyBattleDefs.keys.toSet(), found.keys.toSet());
  });

  group('oyuncunun kendi kahramanları', () {
    Map<String, Object?> state(int done) => {
      'unlocked': ['dagHani', 'tulpar', 'arcura', 'kambar', 'merkut'],
      'xp': {'dagHani': xpForLevel(10)},
      'stars': {'dagHani': 3},
      'health': {
        'dagHani': [100, 0],
      },
      'story': {'done': done, 'loot': done},
    };
    final erlik = storyChapterIds.indexOf('b1_9');

    ActionOutcome start(Map<String, Object?> s, String id) => handleAction(
      state: s,
      action: 'battle_start',
      args: {'kind': 'story', 'story': id},
      now: 0,
      seed: 1,
    );

    BattleRecord record(ActionOutcome o) => BattleRecord.fromJson(
      Map<String, Object?>.from(o.result['record'] as Map),
    );

    test('gelişimiyle ve tam canla girer; misafir sahnenin kurulumuyla', () {
      final rec = record(start(state(erlik), 'b1_erlik'));
      final st = rec.setup();
      final dag = st.a.field.first;
      expect(dag.def.id, 'dagHani');
      expect(dag.bonusStars, 3);
      expect(dag.baseStats!.hp, greaterThan(Roster.dagHani.baseStats.hp));
      expect(dag.hpRatio, 1);
      expect(rec.team.map((u) => u.def.id), isNot(contains('merkut')));
      final merkut = [
        for (final e in st.scenario)
          for (final o in e.then)
            if (o is SpawnUnit) o.unit,
      ].single;
      expect(merkut.ownedTier, 3);
    });

    test('kazanınca XP; can ve ganimet değişmez; geçilmiş bölümde yok', () {
      expect(record(start(state(erlik + 1), 'b1_erlik')).rewards, isFalse);
      final rec = record(start(state(erlik), 'b1_erlik'));
      expect(rec.rewards, isTrue);

      // Savaşı bot oynatır, günlükten sunucu gibi bitirilir.
      final battle = Battle.start(rec.setup());
      final log = <BattleAction>[];
      final bots = {
        for (final s in Side.values)
          s: Bot(
            s,
            difficulty: BotDifficulty.usta,
            tankFirst: s == Side.b,
            tactics: s == Side.a,
            seed: 5,
          ),
      };
      var sira = -1;
      var tried = <String>{};
      while (!battle.state.isOver) {
        if (battle.state.sira != sira) {
          sira = battle.state.sira;
          tried = <String>{};
        }
        final a = bots[battle.state.current]!.next(battle, tried);
        if (battle.apply(a).accepted) log.add(a);
      }
      expect(battle.state.outcome!.winner, Side.a);
      final last = log.removeLast();
      final out = handleAction(
        state: state(erlik),
        action: 'battle_move',
        args: {
          'record': rec.toJson(),
          'log': [for (final a in log) encodeAction(a)],
          'action': encodeAction(last),
          'n': log.length + 1,
        },
        now: 0,
        seed: 1,
      );
      // Son hamle botunsa oyuncu gönderemez; tohum bizim tarafta bitirir.
      expect(last.side, Side.a);
      expect(out.error, isNull);
      final r = BattleRewards.fromJson(
        Map<String, Object?>.from(out.result['rewards'] as Map),
      );
      expect(r.heroes.keys.toSet(), {'dagHani', 'tulpar', 'kambar', 'arcura'});
      expect(out.data.xpOf('tulpar'), greaterThan(0));
      expect(out.data.xpOf('merkut'), 0);
      expect(r.loot.isEmpty, isTrue);
      expect(out.data.akce, 0);
      expect(out.data.health['dagHani'], (100, 0));
    });
  });
}
