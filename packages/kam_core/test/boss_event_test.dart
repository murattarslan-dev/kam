import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

/// 25 Ocak 2027, 15:00 (Türkiye).
final _now = DateTime.utc(2027, 1, 25, 12).millisecondsSinceEpoch;
const _day = Duration.millisecondsPerDay;
const _team = ['kambar', 'tulpar', 'huma', 'abra', 'dagHani'];

Map<String, Object?> _state([Map<String, Object?> more = const {}]) => {
  'manualOpen': true,
  'unlocked': _team,
  'xp': {for (final h in _team) h: xpForLevel(8)},
  'story': {'done': 8, 'loot': 8, 'lootV': storyLootVersion},
  ...more,
};

ActionOutcome _act(
  Map<String, Object?> s,
  String action, [
  Map<String, Object?> args = const {},
  int? now,
]) => handleAction(
  state: s,
  action: action,
  args: {'manualOpen': true, ...args},
  now: now ?? _now,
  seed: 7,
);

ActionOutcome _start(
  Map<String, Object?> s, {
  int? now,
  String level = 'one',
}) => _act(s, 'battle_start', {
  'kind': 'boss',
  'level': level,
  'team': _team,
}, now);

/// Savaşı sunucu eylemleriyle sonuna dek oynar.
PlayerData _play(ActionOutcome start) {
  final record = start.result['record'] as Map;
  final rec = BattleRecord.fromJson(Map<String, Object?>.from(record));
  final log = <Object?>[];
  var state = start.data.toJson();
  var last = start.data.event.points;
  final bot = Bot(Side.a, seed: 3);
  for (var i = 0; i < 400; i++) {
    final b = Battle.replay(rec.setup(), [
      for (final m in log) decodeAction(Map<String, Object?>.from(m as Map)),
    ]);
    if (b.state.isOver) return PlayerData.fromJson(state);
    final out = _act(state, 'battle_move', {
      'record': record,
      'log': log,
      'action': encodeAction(bot.next(b, <String>{})),
      'n': log.length + 1,
    });
    expect(out.error, isNull);
    expect(out.data.event.points, greaterThanOrEqualTo(last));
    if (out.data.event.points > last) expect(out.result['save'], isTrue);
    last = out.data.event.points;
    state = out.data.toJson();
    log.addAll([for (final m in out.result['moves'] as List) (m as Map)['m']]);
  }
  fail('savaş bitmedi');
}

void main() {
  test('savaş hakkı harcanır, hasar puana döner, günde 3', () {
    var s = _state();
    for (var i = 1; i <= 3; i++) {
      final start = _start(s);
      expect(start.error, isNull);
      expect(start.result['save'], isTrue);
      expect(start.data.bossFightsLeft(_now), 3 - i);
      s = start.data.toJson();
      if (i == 1) {
        final d = _play(start);
        expect(d.event.points, inInclusiveRange(100, 1000));
        expect(d.event.best, d.event.points);
        expect(d.health, isEmpty, reason: 'etkinlikte can harcanmaz');
        s = d.toJson();
      }
    }
    expect(_start(s).error, 'no_ticket');
    expect(_start(s, now: _now + _day).error, isNull);
  });

  test('takvim dışında savaş, görev ve dükkân kapalı', () {
    expect(_start(_state(), now: erlikGate.startsMs - 1).error, 'not_started');
    expect(_start(_state(), now: erlikGate.endsMs).error, 'ended');
    expect(
      _act(_state(), 'event_buy', {'good': 'akce'}, erlikGate.endsMs).error,
      'ended',
    );
  });

  test('zorluk Erlik\'i güçlendirir', () {
    Stats boss(String level) => BattleRecord.fromJson(
      Map<String, Object?>.from(
        _start(_state(), level: level).result['record'] as Map,
      ),
    ).setup().b.field.first.baseStats!;
    expect(boss('two').hp, greaterThan(boss('one').hp));
    expect(boss('four').attack, greaterThan(boss('two').attack));
    expect(_start(_state(), level: 'x').error, 'bad_args');
  });

  test('görevler nişan, üçü birden kristal verir', () {
    final tasks = BossRules.tasksOf(_now);
    var s = _state({
      'event': {
        'id': erlikGate.id,
        'day': ShelfRules.dayOf(_now),
        'done': {for (final t in tasks) t.name: t.goal},
      },
    });
    for (final t in tasks) {
      final out = _act(s, 'event_task', {'task': t.name});
      expect(out.error, isNull);
      s = out.data.toJson();
      expect(_act(s, 'event_task', {'task': t.name}).error, 'claimed');
    }
    final d = PlayerData.fromJson(s);
    expect(d.event.badges, 30);
    expect(d.crystals, BossRules.dayCrystals);
    // Ertesi gün sayaçlar sıfır, nişan durur.
    final next = _act(s, 'state', const {}, _now + _day).data;
    expect(next.taskDone(EventTask.boss, _now + _day), 0);
    expect(next.event.badges, 30);
    expect(
      _act(s, 'event_task', {'task': 'boss'}, _now + _day).error,
      'not_reached',
    );
  });

  test('sandık açmak ve raftan almak göreve yazılır', () {
    final out = _act(
      _state({
        'chests': {'daily': 1},
      }),
      'chest_open',
      {'kind': 'daily'},
    );
    expect(out.data.event.done['chest'], 1);
  });

  test('dükkân: çerçeve bir kez alınır ve takılır, artan nişan akçe olur', () {
    var s = _state({
      'event': {'id': erlikGate.id, 'badges': 260},
    });
    s = _act(s, 'event_buy', {'good': 'frame'}).data.toJson();
    var d = PlayerData.fromJson(s);
    expect(d.worn[LookKind.frame], 'frame_tamag');
    expect(d.event.badges, 60);
    expect(_act(s, 'event_buy', {'good': 'frame'}).error, 'sold_out');
    expect(_act(s, 'event_buy', {'good': 'chest'}).error, 'not_enough');
    s = _act(s, 'event_buy', {'good': 'shards'}).data.toJson();
    d = _act(s, 'state', const {}, erlikGate.endsMs).data;
    expect(d.akce, 30 * BossRules.badgeAkce);
    d = _act(d.toJson(), 'state', const {}, erlikGate.endsMs + _day).data;
    expect(d.akce, 30 * BossRules.badgeAkce, reason: 'bir kez çevrilir');
  });

  test('çeyrek ödülü yalnız katılana, bir kez, kapı açıldıkça', () {
    final s = _state({
      'event': {'id': erlikGate.id, 'points': 10},
    });
    expect(
      _act(_state(), 'event_quarter', {'quarter': 1, 'gate': 999}).error,
      'no_entry',
    );
    expect(
      _act(s, 'event_quarter', {'quarter': 2, 'gate': 499}).error,
      'not_reached',
    );
    final out = _act(s, 'event_quarter', {'quarter': 2, 'gate': 500});
    expect(out.data.akce, BossRules.quarterPrizes[1].akce);
    expect(
      _act(out.data.toJson(), 'event_quarter', {
        'quarter': 2,
        'gate': 500,
      }).error,
      'claimed',
    );
  });

  test('kapı katılan sayısına göre açılır', () {
    expect(BossRules.gateOpen(0, 0), 0);
    expect(BossRules.gateOpen(BossRules.gatePerPlayer, 2), 0.5);
    expect(BossRules.gateOpen(1 << 40, 3), 1);
    final g = _act(const {}, 'event_gate', {'total': 5000, 'players': 2});
    expect(g.result['gate'], 500);
    expect(g.result['prizes'], hasLength(10));
  });
}
