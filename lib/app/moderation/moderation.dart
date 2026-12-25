import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../friends/friend_service.dart' show ReportReason;
import '../l10n/tx.dart';
import '../server/game_server.dart';

/// Açık bir şikâyet.
@immutable
class OpenReport {
  const OpenReport({
    required this.id,
    required this.byName,
    required this.reason,
    required this.where,
    required this.at,
    this.message,
  });

  final int id;
  final String byName;
  final ReportReason reason;

  /// 'profil', 'genel', 'boy' ya da 'ozel'.
  final String where;
  final DateTime at;

  /// Şikâyet edilen mesaj (profil şikâyetinde yok). Küfürler sansürlüdür.
  final String? message;
}

/// Bir oyuncu hakkındaki açık şikâyetler, en yenisi başta.
@immutable
class ReportedPlayer {
  const ReportedPlayer(this.playerId, this.name, this.reports);

  final String playerId;
  final String name;
  final List<OpenReport> reports;
}

@immutable
class MutedPlayer {
  const MutedPlayer(this.playerId, this.name, this.until);

  final String playerId;
  final String name;
  final DateTime until;
}

/// Susturma süreleri; sunucudaki mod.ts ile aynı.
enum MuteLength {
  hour(1, '1 saat', '1 hour'),
  day(24, '1 gün', '1 day'),
  week(24 * 7, '1 hafta', '1 week'),
  forever(24 * 365 * 100, 'Süresiz', 'Permanent');

  const MuteLength(this.hours, this._tr, this._en);
  final int hours;
  final String _tr;
  final String _en;
  String get label => tx(_tr, _en);
}

bool isForever(DateTime until) =>
    until.difference(DateTime.now()).inDays > 365 * 10;

String muteEnd(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.day)}.${two(t.month)}.${t.year} ${two(t.hour)}:${two(t.minute)}';
}

/// Susturulan oyuncuya yazmaya çalışınca söylenen.
String mutedNote(DateTime? until) => until == null || isForever(until)
    ? tx(
        'Sohbette susturuldun, mesaj gönderemezsin.',
        'You are muted and cannot send messages.',
      )
    : tx(
        'Sohbette susturuldun. ${muteEnd(until)} tarihine kadar mesaj '
            'gönderemezsin.',
        'You are muted. You cannot send messages until ${muteEnd(until)}.',
      );

/// Sohbet denetimi (Murat 25 Ara): denetçi hesabı açık şikâyetleri görür,
/// oyuncuyu susturur. Yetki sunucudaki moderators tablosundadır; başka
/// hesapta hiçbir şey çekilmez ve gösterilmez. Sunucu: game/mod.ts.
class Moderation extends ChangeNotifier {
  Moderation._();

  static final Moderation instance = Moderation._();

  String? _player;
  bool _moderator = false;

  /// Liste en az bir kez geldi mi.
  bool loaded = false;
  List<ReportedPlayer> reported = const [];
  List<MutedPlayer> muted = const [];

  bool get isModerator => _moderator;
  int get openCount => reported.fold(0, (a, p) => a + p.reports.length);

  void start(SupabaseClient db, String? playerId) {
    if (playerId == null || playerId == _player) return;
    _player = playerId;
    _moderator = false;
    loaded = false;
    reported = const [];
    muted = const [];
    unawaited(_check(db, playerId));
  }

  Future<void> _check(SupabaseClient db, String playerId) async {
    try {
      final r = await db
          .from('moderators')
          .select('player_id')
          .eq('player_id', playerId)
          .maybeSingle();
      if (_player != playerId || r == null) return;
      _moderator = true;
      notifyListeners();
      await refresh();
    } catch (e) {
      debugPrint('Denetim: yetki okunamadı: $e');
      // Sonraki açılışta yeniden denenir.
      if (_player == playerId) _player = null;
    }
  }

  Future<bool> refresh() async => !_moderator || await _call('mod_list');

  Future<bool> mute(String playerId, MuteLength length) => _call('mod_mute', {
    'player': playerId,
    'hours': length.hours,
    'upto': _newest(playerId),
  });

  Future<bool> unmute(String playerId) =>
      _call('mod_unmute', {'player': playerId});

  /// Şikâyetleri işlem yapmadan kapatır.
  Future<bool> dismiss(String playerId) =>
      _call('mod_close', {'player': playerId, 'upto': _newest(playerId)});

  /// Ekranda görülen son şikâyet: sonradan gelen açık kalsın.
  int _newest(String playerId) {
    for (final p in reported) {
      if (p.playerId == playerId) return p.reports.first.id;
    }
    return 0;
  }

  Future<bool> _call(
    String action, [
    Map<String, Object?> args = const {},
  ]) async {
    final player = _player;
    final r = await GameServer.instance.call(action, args);
    if (!r.ok) {
      debugPrint('Denetim: $action: ${r.error}');
      return false;
    }
    if (player == _player) apply(r.result);
    return true;
  }

  /// Sunucudan gelen listeyi yerleştirir.
  @visibleForTesting
  void apply(Map<String, Object?> r, {bool? moderator}) {
    if (moderator != null) _moderator = moderator;
    final names = <String, String>{};
    final byPlayer = <String, List<OpenReport>>{};
    for (final x in (r['reports'] as List? ?? const []).cast<Map>()) {
      final id = x['reported'] as String;
      names[id] = x['name'] as String? ?? '?';
      (byPlayer[id] ??= []).add(
        OpenReport(
          id: (x['id'] as num).toInt(),
          byName: x['by_name'] as String? ?? '?',
          reason: ReportReason.values.firstWhere(
            (v) => v.code == x['reason'],
            orElse: () => ReportReason.diger,
          ),
          where: x['context'] as String? ?? 'profil',
          at: DateTime.parse(x['created_at'] as String).toLocal(),
          message: x['message_body'] as String?,
        ),
      );
    }
    reported = [
      for (final e in byPlayer.entries)
        ReportedPlayer(e.key, names[e.key]!, e.value),
    ];
    muted = [
      for (final x in (r['mutes'] as List? ?? const []).cast<Map>())
        MutedPlayer(
          x['player_id'] as String,
          x['name'] as String? ?? '?',
          DateTime.parse(x['until'] as String).toLocal(),
        ),
    ];
    loaded = true;
    notifyListeners();
  }
}
