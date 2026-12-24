import 'dart:async';

import 'package:kam_engine/kam_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../pvp/pvp_link.dart';
import '../pvp/pvp_service.dart' show readBattleLog;

/// Turnuva finalini izleme bağlantıları (Murat 20 Ara): canlı izleme ve
/// tekrar oynatma. Bot hamleleri sunucuda (game işlevi) oynanır.

SupabaseClient get _db => Supabase.instance.client;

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
    return SpectatorLink(
      battleId: battleId,
      history: await readBattleLog(battleId),
    );
  }

  @override
  Future<List<(BattleAction, int)>?> fetchLog() async {
    try {
      final log = await readBattleLog(battleId);
      _count = log.length;
      _pending.removeWhere((n, _) => n <= _count);
      return log;
    } catch (_) {
      return null;
    }
  }

  @override
  set onRejected(void Function() callback) {}

  @override
  void listen(void Function(BattleAction action, int hash, int moveNo) onMove) {
    _onMove = onMove;
    _channel = _db
        .channel(
          // Savaşın yayın odası: hamleleri sunucu yayınlar.
          'battle:$battleId',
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
          .order('move_no', ascending: true);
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

  @override
  Future<List<(BattleAction, int)>?> fetchLog() async => [
    for (final a in actions) (a, 0),
  ];

  @override
  set onRejected(void Function() callback) {}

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
