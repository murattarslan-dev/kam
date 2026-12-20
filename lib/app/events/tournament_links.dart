import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../pvp/pvp_link.dart';
import '../pvp/pvp_service.dart';

/// Turnuva finalinin savaş bağlantıları (Murat 20 Ara): gelmeyenin yerine
/// oynayan bot, canlı izleme ve tekrar oynatma.

SupabaseClient get _db => Supabase.instance.client;

/// Finalde botlar tek tip oynar (dengeli Bilge).
BotPersonality get finalBotPersonality => BotPreset.bilge.personality;

/// Bot-bot maçını baştan sona hesaplar (deterministik: kurulum + tohum).
/// Herkesin cihazında aynı hamleler ve sonuç çıkar.
({List<BattleAction> actions, BattleState state}) simulateBotBattle(
  BattleSetup setup,
) {
  final battle = Battle.start(setup);
  final bots = {
    Side.a: Bot(Side.a, personality: finalBotPersonality, seed: setup.seed),
    Side.b: Bot(Side.b, personality: finalBotPersonality, seed: setup.seed + 1),
  };
  final actions = <BattleAction>[];
  var siras = 0;
  while (!battle.state.isOver && siras < Rules.maxRounds * 2 + 10) {
    final pending = battle.state.pendingRetreat;
    if (pending != null) {
      final a = RetreatAnswer(pending.other, allow: true);
      if (battle.apply(a).accepted) actions.add(a);
      continue;
    }
    final side = battle.state.current;
    final sira = battle.state.sira;
    final tried = <String>{};
    var guard = 0;
    while (!battle.state.isOver &&
        battle.state.pendingRetreat == null &&
        battle.state.current == side &&
        battle.state.sira == sira) {
      final action = guard++ > 60
          ? Pass(side)
          : bots[side]!.next(battle, tried);
      if (battle.apply(action).accepted) {
        actions.add(action);
      } else if (action is Pass) {
        break;
      }
    }
    siras++;
  }
  return (actions: actions, state: battle.state);
}

/// Hamle günlüğüne sırayla yazar ve izleyenlere yayınlar.
class _MoveWriter {
  _MoveWriter(this.battleId);

  final String battleId;
  Future<void> _queue = Future.value();
  RealtimeChannel? _channel;

  void open() {
    _channel = _db
        .channel(
          'pvp:$battleId',
          opts: const RealtimeChannelConfig(self: false),
        )
        .subscribe();
  }

  void write(BattleAction action, int moveNo, int hash) {
    final move = encodeAction(action);
    _queue = _queue.then((_) async {
      try {
        await _db.from('battle_moves').insert({
          'battle_id': battleId,
          'move_no': moveNo,
          'player_id': PvpService.myId,
          'move': move,
          'result': {'h': hash},
        });
      } catch (e) {
        debugPrint('Turnuva: hamle yazılamadı ($moveNo): $e');
      }
      try {
        await _channel?.sendBroadcastMessage(
          event: 'move',
          payload: {'n': moveNo, 'm': move, 'h': hash},
        );
      } catch (_) {}
    });
  }

  Future<void> flush() => _queue;

  void close() {
    final ch = _channel;
    if (ch != null) unawaited(_db.removeChannel(ch));
  }
}

/// Rakip gelmedi: rakibin takımıyla oynayan bota karşı. Bot bu cihazda
/// oynar; iki tarafın hamleleri de günlüğe yazılır (izleyenler için).
class BotRivalLink implements PvpLink {
  BotRivalLink({
    required this.battleId,
    required BattleSetup setup,
    required this.me,
    required this.rivalName,
  }) : _replica = Battle.start(setup),
       _bot = Bot(me.other, personality: finalBotPersonality, seed: setup.seed),
       _writer = _MoveWriter(battleId);

  final String battleId;
  final Battle _replica;
  final Bot _bot;
  final _MoveWriter _writer;

  @override
  final Side me;

  @override
  final String rivalName;

  @override
  bool get rewards => false;

  @override
  List<(BattleAction, int)> get history => const [];

  void Function(BattleAction, int, int)? _onMove;
  int _count = 0;
  Timer? _timer;
  bool _closed = false;
  int _siraOf = -1;
  Set<String> _tried = {};
  int _guard = 0;

  @override
  void listen(void Function(BattleAction action, int hash, int moveNo) onMove) {
    _onMove = onMove;
    _writer.open();
    _drive();
  }

  @override
  void send(BattleAction action, int moveNo, int hash) {
    _replica.apply(action);
    _count = moveNo;
    _writer.write(action, moveNo, hash);
  }

  @override
  set waitingForRival(bool value) {
    if (value) _drive();
  }

  bool get _botsTurn {
    final s = _replica.state;
    if (s.isOver) return false;
    final pending = s.pendingRetreat;
    if (pending != null) return pending == me;
    return s.current == me.other;
  }

  void _drive() {
    if (_closed || _timer != null || !_botsTurn) return;
    _timer = Timer(const Duration(milliseconds: 900), _step);
  }

  void _step() {
    _timer = null;
    if (_closed || !_botsTurn) return;
    final s = _replica.state;
    final BattleAction action;
    if (s.pendingRetreat == me) {
      // Bot töreye uyar: çekilmeye izin verir.
      action = RetreatAnswer(me.other, allow: true);
    } else {
      if (s.sira != _siraOf) {
        _siraOf = s.sira;
        _tried = {};
        _guard = 0;
      }
      action = _guard++ > 40 ? Pass(me.other) : _bot.next(_replica, _tried);
    }
    final res = _replica.apply(action);
    if (res.accepted) {
      _count++;
      final h = _replica.state.hash;
      _writer.write(action, _count, h);
      _onMove?.call(action, h, _count);
    }
    _drive();
    // Reddedilen hamlede bot hemen yeniden dener.
    if (!res.accepted && _timer == null && _botsTurn) _step();
  }

  @override
  Future<int?> finish(Side? winner, int hash, int moves) async {
    await _writer.flush();
    for (var i = 0; i < 3; i++) {
      try {
        await _db.rpc(
          'tournament_final_report',
          params: {
            'p_battle': battleId,
            'p_winner': winner?.name ?? 'draw',
            'p_hash': hash,
            'p_moves': moves,
          },
        );
        break;
      } catch (e) {
        debugPrint('Turnuva: sonuç yazılamadı: $e');
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
    return null;
  }

  @override
  void close() {
    _closed = true;
    _timer?.cancel();
    _writer.close();
  }
}

/// Canlı izleme: günlükteki hamleler baştan sessizce oynanır, yenileri
/// yayından (ve yoklamayla günlükten) gelir.
class SpectatorLink implements PvpLink {
  SpectatorLink({required this.battleId, required this.history})
    : _count = history.length;

  final String battleId;

  @override
  final List<(BattleAction, int)> history;

  @override
  Side get me => Side.a;

  @override
  String get rivalName => '';

  @override
  bool get rewards => false;

  int _count;
  final Map<int, (BattleAction, int)> _pending = {};
  void Function(BattleAction, int, int)? _onMove;
  RealtimeChannel? _channel;
  Timer? _poll;

  static Future<SpectatorLink> open(String battleId) async {
    final rows = await _db
        .from('battle_moves')
        .select('move_no, move, result')
        .eq('battle_id', battleId)
        .order('move_no');
    return SpectatorLink(
      battleId: battleId,
      history: [
        for (final r in rows)
          (
            decodeAction(Map<String, Object?>.from(r['move'] as Map)),
            ((r['result'] as Map?)?['h'] as num?)?.toInt() ?? 0,
          ),
      ],
    );
  }

  @override
  void listen(void Function(BattleAction action, int hash, int moveNo) onMove) {
    _onMove = onMove;
    _channel = _db
        .channel(
          'pvp:$battleId',
          opts: const RealtimeChannelConfig(self: false),
        )
        .onBroadcast(
          event: 'move',
          callback: (msg) {
            final p = msg['payload'] is Map
                ? Map<String, dynamic>.from(msg['payload'] as Map)
                : msg;
            final n = (p['n'] as num?)?.toInt();
            final m = p['m'];
            if (n == null || m is! Map) return;
            _offer(
              n,
              decodeAction(Map<String, Object?>.from(m)),
              (p['h'] as num?)?.toInt() ?? 0,
            );
          },
        )
        .subscribe();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _fetch());
  }

  void _offer(int n, BattleAction a, int h) {
    if (n <= _count) return;
    _pending[n] = (a, h);
    while (_pending.containsKey(_count + 1)) {
      final (action, hash) = _pending.remove(_count + 1)!;
      _count++;
      _onMove?.call(action, hash, _count);
    }
  }

  Future<void> _fetch() async {
    try {
      final rows = await _db
          .from('battle_moves')
          .select('move_no, move, result')
          .eq('battle_id', battleId)
          .gt('move_no', _count)
          .order('move_no');
      for (final r in rows) {
        _offer(
          (r['move_no'] as num).toInt(),
          decodeAction(Map<String, Object?>.from(r['move'] as Map)),
          ((r['result'] as Map?)?['h'] as num?)?.toInt() ?? 0,
        );
      }
    } catch (_) {}
  }

  @override
  void send(BattleAction action, int moveNo, int hash) {}

  @override
  set waitingForRival(bool value) {}

  @override
  Future<int?> finish(Side? winner, int hash, int moves) async => null;

  @override
  void close() {
    _poll?.cancel();
    final ch = _channel;
    if (ch != null) unawaited(_db.removeChannel(ch));
  }
}

/// Tekrar oynatma (biten maç ya da bot-bot): hamleler aralıklarla gelir.
class ReplayLink implements PvpLink {
  ReplayLink(this.actions, {this.gap = const Duration(milliseconds: 1300)});

  final List<BattleAction> actions;
  final Duration gap;

  @override
  Side get me => Side.a;

  @override
  String get rivalName => '';

  @override
  bool get rewards => false;

  @override
  List<(BattleAction, int)> get history => const [];

  Timer? _timer;

  @override
  void listen(void Function(BattleAction action, int hash, int moveNo) onMove) {
    var i = 0;
    _timer = Timer.periodic(gap, (t) {
      if (i >= actions.length) {
        t.cancel();
        return;
      }
      final a = actions[i++];
      onMove(a, 0, i);
    });
  }

  @override
  void send(BattleAction action, int moveNo, int hash) {}

  @override
  set waitingForRival(bool value) {}

  @override
  Future<int?> finish(Side? winner, int hash, int moves) async => null;

  @override
  void close() => _timer?.cancel();
}
