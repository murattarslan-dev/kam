import 'dart:convert';
import 'dart:math';

import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

/// İstemci gibi oynar: sunucunun kaydını alır, kendi tarafında botla hamle
/// seçer, her hamleyi sunucuya (handleAction) yollar; günlüğü sunucu tutar
/// (Edge işlevinin battle_moves'a yazdığı gibi).
({List<Map<String, Object?>> log, Map<String, Object?> last}) playOut(
  Map<String, Object?> record, {
  int seed = 1,
  List<Object?> opening = const [],
}) {
  final rec = BattleRecord.fromJson(record);
  final local = Battle.start(rec.setup());
  final me = Bot(Side.a, seed: seed);
  final log = <Map<String, Object?>>[];
  for (final m in opening) {
    final act = decodeAction(((m as Map)['m'] as Map).cast<String, Object?>());
    expect(local.apply(act).accepted, isTrue);
    log.add(encodeAction(act));
  }
  Map<String, Object?> last = {};
  var guard = 0;
  while (!local.state.isOver && guard++ < 2000) {
    expect(local.state.current, Side.a);
    final tried = <String>{};
    BattleAction a;
    // Kabul edilen bir hamle bulana dek (istemci de reddedileni göndermez).
    while (true) {
      a = guard > 1500 ? Pass(Side.a) : me.next(local, tried);
      final probe = Battle.replay(rec.setup(), [
        for (final m in log) decodeAction(m),
      ]);
      if (probe.apply(a).accepted) break;
      if (a is Pass) fail('Pass reddedildi');
    }
    final out = handleAction(
      state: null,
      action: 'battle_move',
      args: {
        'record': record,
        'log': log,
        'action': encodeAction(a),
        'n': log.length + 1,
      },
      now: 0,
      seed: guard,
    );
    expect(out.error, isNull);
    last = out.result;
    for (final m in out.result['moves'] as List) {
      final mm = (m as Map).cast<String, Object?>();
      final act = decodeAction((mm['m'] as Map).cast<String, Object?>());
      expect(local.apply(act).accepted, isTrue);
      expect(mm['h'], local.state.hash, reason: 'özet eşleşmeli');
      expect(mm['n'], log.length + 1);
      log.add(encodeAction(act));
    }
  }
  return (log: log, last: last);
}

void main() {
  test('hazırlık savaşı sunucuda: bot sunucuda oynar, sonuç çıkar', () {
    final d = PlayerData()..granted.addAll(['bozkurt', 'tulpar', 'abra']);
    final start = handleAction(
      state: d.toJson(),
      action: 'battle_start',
      args: {
        'kind': 'practice',
        'team': ['bozkurt', 'tulpar', 'abra'],
        'rival': ['dagHani', 'itbarak', 'sahmeran'],
        'first': 'a',
        'difficulty': 'orta',
      },
      now: 0,
      seed: 7,
    );
    expect(start.error, isNull);
    final record = (start.result['record'] as Map).cast<String, Object?>();
    // Kayıt JSON'a girip çıkabilmeli (battles.setup jsonb).
    final again = jsonDecode(jsonEncode(record)) as Map<String, Object?>;
    final r = playOut(again);
    expect(r.last['over'], isTrue);
    expect(r.last.containsKey('rewards'), isFalse);
  });

  test('hikaye savaşı: kadroyu bölüm kurar, Ö1 oynanıp biter', () {
    final start = handleAction(
      state: null,
      action: 'battle_start',
      args: {'kind': 'story', 'story': 'p1_yilki'},
      now: 0,
      seed: 1,
    );
    expect(start.error, isNull);
    final record = (start.result['record'] as Map).cast<String, Object?>();
    expect(record['story'], 'p1_yilki');
    final r = playOut(record);
    expect(r.last['over'], isTrue);
  });

  test('yanlış numara, rakibin tarafı ve geçersiz hamle reddedilir', () {
    final record = BattleRecord(
      kind: 'hikaye',
      story: 'p1_yilki',
      humans: {Side.a},
      botSide: Side.b,
    ).toJson();
    ActionOutcome move(BattleAction a, int n) => handleAction(
      state: null,
      action: 'battle_move',
      args: {'record': record, 'log': [], 'action': encodeAction(a), 'n': n},
      now: 0,
      seed: 1,
    );
    expect(move(Pass(Side.a), 2).error, 'move_no');
    expect(move(Pass(Side.b), 1).error, 'not_your_side');
    expect(
      move(Attack(Side.a, attackerId: 'a0', targetId: 'a1'), 1).error,
      startsWith('rejected:'),
    );
    expect(move(Pass(Side.a), 1).error, isNull);
  });

  test('bilinmeyen hikaye savaşı ve sahipsiz takım kurulamaz', () {
    final bad = handleAction(
      state: null,
      action: 'battle_start',
      args: {'kind': 'story', 'story': 'yok'},
      now: 0,
      seed: 1,
    );
    expect(bad.error, 'bad_story');
    final empty = handleAction(
      state: null,
      action: 'battle_start',
      args: {
        'kind': 'practice',
        'team': [],
        'rival': ['abra'],
      },
      now: 0,
      seed: 1,
    );
    expect(empty.error, 'bad_team');
  });

  test('ganimetli savaş bitince ödülü sunucu hesaplar', () {
    final d = PlayerData()..granted.addAll(['bozkurt', 'tulpar', 'abra']);
    final rec = startBattle(
      d,
      {
        'kind': 'practice',
        'team': ['bozkurt', 'tulpar', 'abra'],
        'rival': ['itbarak'],
        'first': 'a',
      },
      0,
      Random(3),
    );
    final rewarded = BattleRecord(
      kind: rec.kind,
      setupJson: rec.setupJson,
      humans: rec.humans,
      botSide: rec.botSide,
      rewards: true,
    );
    final r = playOut(rewarded.toJson());
    expect(r.last['over'], isTrue);
    final rw = BattleRewards.fromJson(
      (r.last['rewards'] as Map).cast<String, Object?>(),
    );
    expect(rw.heroes.keys, containsAll(['bozkurt', 'tulpar', 'abra']));
  });

  test('ilk sıra bottaysa açılışta bot oynar', () {
    final d = PlayerData()..granted.addAll(['bozkurt']);
    final out = handleAction(
      state: d.toJson(),
      action: 'battle_start',
      args: {
        'kind': 'practice',
        'team': ['bozkurt'],
        'rival': ['itbarak', 'abra'],
        'first': 'b',
      },
      now: 0,
      seed: 5,
    );
    final opening = out.result['moves'] as List;
    expect(opening, isNotEmpty);
    final r = playOut(
      (out.result['record'] as Map).cast<String, Object?>(),
      opening: opening,
    );
    expect(r.last['over'], isTrue);
  });

  test('mucizeler hikaye ilerlemesiyle açılır', () {
    expect(unlockedMiraclesFor(0), isEmpty);
    final afterB1 = storyChapterIds.indexOf('b1_9') + 1;
    expect(unlockedMiraclesFor(afterB1).length, 3);
    expect(unlockedMiraclesFor(storyChapterIds.length).length, 9);
  });
}
