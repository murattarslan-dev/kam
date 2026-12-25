import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:kam_core/kam_core.dart' show TourPlace, TourPrize;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/tx.dart';
import '../server/game_server.dart';

/// Postanın türü (sunucudaki `mail.kind`).
enum MailKind {
  purchase('satin_alim'),
  pvp('pvp'),
  oba('oba'),
  system('sistem');

  const MailKind(this.db);

  final String db;

  static MailKind? fromDb(String? s) {
    for (final k in values) {
      if (k.db == s) return k;
    }
    return null;
  }
}

/// PvP raporunun sonucu (oyuncunun gözünden).
enum MailOutcome { win, loss, draw, desync }

/// Posta kutusundaki bir posta. Metin istemcide (TR/EN) kurulur; satırda
/// yalnız tür ve yapısal veri durur.
class MailItem {
  const MailItem({
    required this.id,
    required this.kind,
    required this.data,
    required this.at,
    this.senderId,
    this.readAt,
  });

  static MailItem? fromRow(Map<String, dynamic> r) {
    final kind = MailKind.fromDb(r['kind'] as String?);
    if (kind == null) return null;
    final data = r['data'];
    final read = r['read_at'] as String?;
    return MailItem(
      id: (r['id'] as num).toInt(),
      kind: kind,
      senderId: r['sender_id'] as String?,
      data: data is Map ? Map<String, dynamic>.from(data) : const {},
      at: DateTime.parse(r['created_at'] as String).toLocal(),
      readAt: read == null ? null : DateTime.parse(read).toLocal(),
    );
  }

  final int id;
  final MailKind kind;
  final String? senderId;
  final Map<String, dynamic> data;
  final DateTime at;
  final DateTime? readAt;

  bool get unread => readAt == null;

  MailItem markedRead() => MailItem(
    id: id,
    kind: kind,
    senderId: senderId,
    data: data,
    at: at,
    readAt: readAt ?? DateTime.now(),
  );

  // ------------------------------------------------------------ PvP raporu

  /// Meydan okuma mı (dostluk değil): yalnız meydan okumada Şan işler.
  bool get isChallenge => data['battle_kind'] == 'pvp';

  MailOutcome get outcome => switch (data['outcome']) {
    'win' => MailOutcome.win,
    'loss' => MailOutcome.loss,
    'desync' => MailOutcome.desync,
    _ => MailOutcome.draw,
  };

  String? get opponentId => data['opponent_id'] as String? ?? senderId;
  String get opponentName => data['opponent_name'] as String? ?? '?';
  int get moves => (data['moves'] as num?)?.toInt() ?? 0;

  /// Şan değişimi (yalnız meydan okumada; yoksa null).
  int? get sanDelta => (data['san'] as num?)?.toInt();

  // ------------------------------------------------------------- satın alım

  String get productId => data['product_id'] as String? ?? '?';
  String get store => data['store'] as String? ?? '';

  // ------------------------------------------------------------- oba/duyuru

  String? get title => data['title'] as String?;
  String? get body => data['body'] as String?;

  /// Bize özel yazılan postanın TR/EN metni (`note.title`, `note.body`).
  String? note(String part) => switch (data['note']) {
    final Map n => switch (n[part]) {
      final Map t => tx('${t['tr'] ?? ''}', '${t['en'] ?? t['tr'] ?? ''}'),
      _ => null,
    },
    _ => null,
  };

  // --------------------------------------------------------- turnuva ödülü

  /// Postadaki ödül (yoksa null).
  TourPrize? get prize => switch (data['prize']) {
    final Map p => TourPrize.fromJson(p.cast<String, Object?>()),
    _ => null,
  };

  bool get claimed => data['claimed'] != null;

  /// Alınmamış ödül: posta silinemez.
  bool get prizeWaiting => prize != null && !claimed;

  TourPlace? get place => TourPlace.values.asNameMap()[data['place']];
  int get rank => (data['rank'] as num?)?.toInt() ?? 0;
}

/// Posta kutusu (Murat 20 Ara): satın alımlar, PvP raporları, ileride oba
/// mesajları ve duyurular. Postayı yalnız sunucu yazar (tetikleyiciler);
/// oyuncu okur, okundu der ve siler. Yeni posta Supabase Realtime ile
/// anında gelir (ana sayfadaki okunmamış rozeti). Şema:
/// supabase/migrations/20261220100000_mail.sql.
class MailService {
  MailService._();

  /// Bellekte tutulan son posta sayısı.
  static const keep = 100;

  /// Yeniden eskiye postalar.
  static final items = ValueNotifier<List<MailItem>>(const []);

  /// Okunmamış posta sayısı.
  static final unread = ValueNotifier<int>(0);

  /// Posta sunucudan alınabildi mi.
  static final available = ValueNotifier<bool>(false);

  static SupabaseClient? _db;
  static String? _playerId;
  static RealtimeChannel? _live;

  /// Ana sayfa açılınca bir kez: postaları çeker, yenileri dinler.
  static void start(SupabaseClient db, String? playerId) {
    if (playerId == null || _live != null) return;
    _db = db;
    _playerId = playerId;
    _live = db
        .channel('mail:$playerId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'mail',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'player_id',
            value: playerId,
          ),
          callback: (p) {
            final m = MailItem.fromRow(p.newRecord);
            if (m != null) _set([m, ...items.value]);
          },
        )
        .subscribe((status, _) {
          // Yeniden bağlanınca aradaki postalar kaçmasın.
          if (status == RealtimeSubscribeStatus.subscribed) {
            unawaited(refresh());
          }
        });
  }

  /// Son [keep] postayı sunucudan çeker.
  static Future<void> refresh() async {
    final db = _db;
    final me = _playerId;
    if (db == null || me == null) return;
    try {
      final rows = await db
          .from('mail')
          .select('id, kind, sender_id, data, read_at, created_at')
          .eq('player_id', me)
          .order('id', ascending: false)
          .limit(keep);
      _set([for (final r in rows) ?MailItem.fromRow(r)]);
      available.value = true;
    } catch (e) {
      debugPrint('Posta: alınamadı: $e');
    }
  }

  static void _set(List<MailItem> list) {
    final seen = <int>{};
    final next = [
      for (final m in list)
        if (seen.add(m.id)) m,
    ]..sort((a, b) => b.id.compareTo(a.id));
    items.value = next.length > keep ? next.sublist(0, keep) : next;
    unread.value = items.value.where((m) => m.unread).length;
  }

  /// Testlerde sunucusuz liste kurmak için.
  @visibleForTesting
  static void debugSet(List<MailItem> list) => _set(list);

  /// Postaları okundu sayar (zamanı sunucu yazar).
  static Future<void> markRead(Iterable<int> ids) async {
    final todo = {
      for (final m in items.value)
        if (m.unread && ids.contains(m.id)) m.id,
    };
    if (todo.isEmpty) return;
    _set([
      for (final m in items.value) todo.contains(m.id) ? m.markedRead() : m,
    ]);
    final db = _db;
    if (db == null) return;
    try {
      await db
          .from('mail')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .inFilter('id', todo.toList());
    } catch (e) {
      debugPrint('Posta: okundu yazılamadı: $e');
    }
  }

  /// Bütün postaları okundu sayar.
  static Future<void> markAllRead() =>
      markRead([for (final m in items.value) m.id]);

  /// Postadaki ödülü alır; hesaba sunucu işler. Null: alındı, değilse hata
  /// kodu ('claimed': daha önce alınmış).
  static Future<String?> claim(int id) async {
    final r = await GameServer.instance.call('mail_claim', {'id': id});
    if (r.ok || r.error == 'claimed') {
      _set([
        for (final m in items.value)
          m.id == id
              ? MailItem(
                  id: m.id,
                  kind: m.kind,
                  senderId: m.senderId,
                  data: {
                    ...m.data,
                    'claimed': DateTime.now().toUtc().toIso8601String(),
                  },
                  at: m.at,
                  readAt: m.readAt ?? DateTime.now(),
                )
              : m,
      ]);
    }
    return r.ok ? null : r.error;
  }

  /// Postayı siler. false: sunucuya ulaşılamadı (posta listede kalır).
  static Future<bool> delete(int id) async {
    final db = _db;
    if (db == null) return false;
    try {
      await db.from('mail').delete().eq('id', id);
      _set([
        for (final m in items.value)
          if (m.id != id) m,
      ]);
      return true;
    } catch (e) {
      debugPrint('Posta: silinemedi: $e');
      return false;
    }
  }
}
