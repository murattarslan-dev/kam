import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart' show BattleRecord;
import 'package:kam_engine/kam_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../sandbox/battle_screen.dart';
import '../analytics/play_log.dart';
import '../audio/music.dart';
import '../events/tournament_links.dart';
import '../l10n/tx.dart';
import '../server/game_server.dart';
import '../widgets/parchment.dart';
import 'pvp_service.dart';

/// Başka bir oyuncunun süren savaşını izleme (Murat 28 Ara): profildeki
/// "Şu an savaşta" etiketinden açılır.
///
/// İzlenenler: meydan okuma, dostluk, turnuva ve sıralama savaşları. Hikaye
/// savaşları (izleyene hikayeyi önceden gösterir) ve hazırlık maçları
/// (strateji denemesi) izlenmez. Sunucudaki karşılığı battle_watchable().
class WatchBattle {
  WatchBattle._();

  /// Sıra süresi 60 sn: bundan uzun süredir hamle yoksa savaş bırakılmıştır
  /// (uygulaması kapanan oyuncunun savaşı sunucuda açık kalır).
  static const stale = Duration(minutes: 3);

  /// Savaşın türü ve kurulumundaki `meta` izlenmeye uygun mu.
  static bool watchable(String? kind, Object? meta) =>
      const {'pvp', 'dostluk', 'turnuva'}.contains(kind) ||
      (kind == 'hazirlik' &&
          meta is Map &&
          (meta['arena'] ?? meta['tour'] ?? meta['final']) != null);

  /// [playerId]'nin şu an oynadığı, izlenebilen savaşın kimliği; yoksa null.
  static Future<String?> find(String playerId) async {
    try {
      final now = DateTime.fromMillisecondsSinceEpoch(
        GameServer.instance.now(),
      );
      final rows = await Supabase.instance.client
          .from('battles')
          .select(
            'id, kind, starts_at, created_at, meta:setup->meta, '
            'battle_moves(created_at)',
          )
          .or('player_a.eq.$playerId,player_b.eq.$playerId')
          .eq('status', 'suruyor')
          .eq('phase', 'savas')
          .neq('kind', 'hikaye')
          .gt(
            'created_at',
            now.toUtc().subtract(const Duration(hours: 2)).toIso8601String(),
          )
          .order('created_at', ascending: false)
          .order('move_no', ascending: false, referencedTable: 'battle_moves')
          .limit(1, referencedTable: 'battle_moves')
          .limit(3);
      for (final r in rows) {
        if (isLive(r, now)) return r['id'] as String;
      }
    } catch (e) {
      debugPrint('İzleme: savaş aranamadı: $e');
    }
    return null;
  }

  /// Satır izlenebilir ve son hamlesi yeni mi.
  @visibleForTesting
  static bool isLive(Map<String, dynamic> r, DateTime now) {
    if (!watchable(r['kind'] as String?, r['meta'])) return false;
    final moves = r['battle_moves'] as List? ?? const [];
    final last = DateTime.tryParse(
      '${moves.isNotEmpty ? (moves.first as Map)['created_at'] : r['starts_at'] ?? r['created_at']}',
    );
    return last != null && now.difference(last) < stale;
  }

  /// Savaşı [playerId]'nin tarafından izletir.
  static Future<void> open(
    BuildContext context, {
    required String battleId,
    required String playerId,
  }) async {
    final BattleSetup setup;
    final SpectatorLink link;
    final Map<Side, String> names;
    try {
      final row = await PvpService.fetchBattle(battleId);
      if (row == null || row['status'] != 'suruyor') {
        if (context.mounted) {
          showParchmentNote(
            context,
            tx('Savaş az önce bitti.', 'The battle has just ended.'),
          );
        }
        return;
      }
      final raw = Map<String, Object?>.from(row['setup'] as Map);
      // Bota karşı savaşın kurulumu bir savaş kaydıdır.
      final record = raw['kind'] is String ? BattleRecord.fromJson(raw) : null;
      setup = record?.setup() ?? PvpService.decode(raw.cast());
      final b = row['player_b'] as String?;
      final (nameA, nameB, log) = await (
        PvpService.nameOf(row['player_a'] as String),
        b == null ? Future.value(botName(record)) : PvpService.nameOf(b),
        readBattleLog(battleId),
      ).wait;
      names = {Side.a: nameA, Side.b: nameB};
      link = SpectatorLink(
        battleId: battleId,
        history: log,
        me: b == playerId ? Side.b : Side.a,
      );
    } catch (e) {
      debugPrint('İzleme: savaş açılamadı: $e');
      if (context.mounted) {
        showParchmentNote(
          context,
          tx('Savaş açılamadı.', 'Could not open the battle.'),
          warn: true,
        );
      }
      return;
    }
    if (!context.mounted) return;
    final music = Music.instance;
    final before = music.state;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const Seen('savas_izleme'),
        builder: (_) => BattleScreen(
          setup: setup,
          vsBot: false,
          pvp: link,
          spectate: true,
          sideNames: names,
        ),
      ),
    );
    await music.restore(before);
  }

  /// Bota karşı savaşta rakibin adı: sıralamada takımın sahibi.
  @visibleForTesting
  static String botName(BattleRecord? record) =>
      (record?.meta['arena'] as Map?)?['name'] as String? ??
      tx('Turnuva rakibi', 'Tournament rival');
}
