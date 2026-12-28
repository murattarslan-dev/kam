import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../l10n/tx.dart';
import '../server/game_server.dart';

/// Bir oyuncuyla arkadaşlık durumu (bu oyuncunun gözünden).
enum FriendRelation { none, outgoing, incoming, friend }

/// Arkadaş listesinde bir satır.
class FriendEntry {
  const FriendEntry({
    required this.rowId,
    required this.playerId,
    required this.name,
    required this.power,
    required this.relation,
    required this.since,
  });

  /// friendships satırının kimliği (gelen isteğe cevapta gerekir).
  final int rowId;
  final String playerId;
  final String name;
  final int power;
  final FriendRelation relation;
  final DateTime since;
}

/// Oyuncunun arkadaşları ve bekleyen istekleri.
class FriendState {
  const FriendState({
    this.friends = const [],
    this.incoming = const [],
    this.outgoing = const [],
    this.loaded = false,
  });

  final List<FriendEntry> friends;
  final List<FriendEntry> incoming;
  final List<FriendEntry> outgoing;

  /// Sunucudan en az bir kez okundu mu (tablo yoksa false kalır).
  final bool loaded;

  FriendRelation relationTo(String playerId) {
    for (final list in [friends, incoming, outgoing]) {
      for (final e in list) {
        if (e.playerId == playerId) return e.relation;
      }
    }
    return FriendRelation.none;
  }

  FriendEntry? entryOf(String playerId) {
    for (final list in [friends, incoming, outgoing]) {
      for (final e in list) {
        if (e.playerId == playerId) return e;
      }
    }
    return null;
  }
}

/// Arkadaş isteğinin sonucu.
enum FriendRequestResult {
  sent,
  becameFriends,
  alreadyPending,
  alreadyFriends,
  limit,
  pendingLimit,
  cooldown,
  refused,
  youBlocked,
  failed,
}

/// Şikâyet nedeni (sunucudaki kod ve görünen ad).
enum ReportReason {
  kufur('kufur', 'Küfür / hakaret', 'Swearing / insults'),
  taciz('taciz', 'Taciz / rahatsız etme', 'Harassment'),
  hile('hile', 'Hile', 'Cheating'),
  uygunsuzAd(
    'uygunsuz_ad',
    'Uygunsuz ad ya da resim',
    'Inappropriate name or picture',
  ),
  diger('diger', 'Diğer', 'Other');

  const ReportReason(this.code, this._tr, this._en);
  final String code;
  final String _tr;
  final String _en;
  String get label => tx(_tr, _en);
}

enum ReportResult { ok, limit, failed }

/// Arama sonucunda bir oyuncu.
class PlayerHit {
  const PlayerHit({required this.id, required this.name, required this.power});

  final String id;
  final String name;
  final int power;
}

/// Arkadaşlık (Murat 20 Ara): istek gönder, kabul/ret, geri al, çıkar.
/// Sunucu kuralları supabase/migrations/20261220100000_friends.sql'de:
/// çift başına tek satır, en çok [maxFriends] arkadaş, reddedilen 24 saat
/// yeniden istek gönderemez. Oyuncunun satırları Realtime ile izlenir; bir
/// istek gelince ya da kabul edilince liste her cihazda anında yenilenir.
///
/// Andaşlık ve obalar (ittifak) sonra: ayrı tablolar olarak bu yapının
/// üstüne kurulacak.
class FriendService {
  FriendService._();

  static const maxFriends = 100;

  static final state = ValueNotifier<FriendState>(const FriendState());

  /// Engellediğin oyuncular: kimlik → ad. Engellenen sana istek, özel mesaj
  /// ve meydan okuma gönderemez; genel sohbette mesajları gizlenir.
  static final blocked = ValueNotifier<Map<String, String>>(const {});

  static bool isBlocked(String playerId) => blocked.value.containsKey(playerId);

  static SupabaseClient? _db;
  static String? _me;
  static RealtimeChannel? _live;
  static Timer? _debounce;

  static String? get myId => _me;

  /// Ana sayfa açılınca bir kez: listeyi çeker, değişiklikleri dinler.
  static void start(SupabaseClient db, String? playerId) {
    if (playerId == null || _live != null) return;
    _db = db;
    _me = playerId;
    void changed(PostgresChangePayload _) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 250), refresh);
    }

    PostgresChangeFilter by(String column) => PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: column,
      value: playerId,
    );

    _live = db
        .channel('friends:$playerId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'friendships',
          filter: by('requester'),
          callback: changed,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'friendships',
          filter: by('addressee'),
          callback: changed,
        )
        .subscribe((status, _) {
          // Yeniden bağlanınca aradaki değişiklikler kaçmasın.
          if (status == RealtimeSubscribeStatus.subscribed) {
            unawaited(refresh());
          }
        });
    unawaited(refreshBlocked());
  }

  /// Engelli listesini sunucudan çeker.
  static Future<void> refreshBlocked() async {
    final db = _db;
    if (db == null) return;
    try {
      final rows = await db
          .from('player_blocks')
          .select('blocked, created_at')
          .order('created_at', ascending: false);
      final ids = [for (final r in rows) r['blocked'] as String];
      final names = <String, String>{};
      if (ids.isNotEmpty) {
        final ps = await db
            .from('profiles')
            .select('id, display_name')
            .inFilter('id', ids);
        for (final p in ps) {
          names[p['id'] as String] = (p['display_name'] as String?) ?? '?';
        }
      }
      blocked.value = {for (final id in ids) id: names[id] ?? '?'};
    } catch (e) {
      debugPrint('Arkadaşlar: engelli listesi okunamadı: $e');
    }
  }

  /// Oyuncuyu engeller (arkadaşlık ve bekleyen istekler biter).
  static Future<bool> block(String playerId, String name) async {
    final db = _db;
    if (db == null) return false;
    blocked.value = {...blocked.value, playerId: name};
    try {
      final r = await GameServer.instance.call('block_player', {
        'target': playerId,
      });
      if (!r.ok) debugPrint('Arkadaşlar: engellenemedi: ${r.error}');
      return r.ok;
    } finally {
      unawaited(refreshBlocked());
      unawaited(refresh());
    }
  }

  static Future<void> unblock(String playerId) async {
    final db = _db;
    if (db == null) return;
    blocked.value = {...blocked.value}..remove(playerId);
    try {
      final r = await GameServer.instance.call('unblock_player', {
        'target': playerId,
      });
      if (!r.ok) debugPrint('Arkadaşlar: engel kaldırılamadı: ${r.error}');
    } finally {
      unawaited(refreshBlocked());
    }
  }

  /// Şikâyet kaydı. [context]: 'profil', 'genel', 'boy', 'ozel' ya da
  /// 'savas' (izleyici sohbeti; kayıtta battle_chat_id ile durur).
  /// [messageId] verilirse mesajın metni sunucuda şikâyete kopyalanır.
  static Future<ReportResult> report({
    required String playerId,
    required ReportReason reason,
    String context = 'profil',
    int? messageId,
    String? note,
  }) async {
    final db = _db;
    if (db == null) return ReportResult.failed;
    try {
      await db.from('player_reports').insert({
        'reported': playerId,
        'reason': reason.code,
        'context': context == 'savas' ? 'profil' : context,
        context == 'savas' ? 'battle_chat_id' : 'message_id': ?messageId,
        if (note != null && note.trim().isNotEmpty)
          'note': note.trim().length > 300
              ? note.trim().substring(0, 300)
              : note.trim(),
      });
      return ReportResult.ok;
    } on PostgrestException catch (e) {
      debugPrint('Şikâyet gönderilemedi: ${e.message}');
      return e.code == 'P0429' ? ReportResult.limit : ReportResult.failed;
    } catch (e) {
      debugPrint('Şikâyet gönderilemedi: $e');
      return ReportResult.failed;
    }
  }

  /// Arkadaşları ve bekleyen istekleri sunucudan çeker.
  static Future<void> refresh() async {
    final db = _db;
    final me = _me;
    if (db == null || me == null) return;
    try {
      final rows = await db
          .from('friendships')
          .select('id, requester, addressee, status, updated_at')
          .inFilter('status', ['bekliyor', 'arkadas'])
          .or('requester.eq.$me,addressee.eq.$me');
      final ids = <String>{
        for (final r in rows)
          (r['requester'] == me ? r['addressee'] : r['requester']) as String,
      };
      final profiles = <String, Map<String, dynamic>>{};
      if (ids.isNotEmpty) {
        final ps = await db
            .from('profiles')
            .select('id, display_name, war_power')
            .inFilter('id', ids.toList());
        for (final p in ps) {
          profiles[p['id'] as String] = p;
        }
      }
      state.value = buildState(me, rows, profiles);
    } catch (e) {
      debugPrint('Arkadaşlar: okunamadı: $e');
    }
  }

  /// Satırlardan liste kurar (testte örnek veriyle de kullanılır).
  @visibleForTesting
  static FriendState buildState(
    String me,
    List<Map<String, dynamic>> rows,
    Map<String, Map<String, dynamic>> profiles,
  ) {
    final friends = <FriendEntry>[];
    final incoming = <FriendEntry>[];
    final outgoing = <FriendEntry>[];
    for (final r in rows) {
      final mine = r['requester'] == me;
      final other = (mine ? r['addressee'] : r['requester']) as String;
      final p = profiles[other];
      final relation = r['status'] == 'arkadas'
          ? FriendRelation.friend
          : mine
          ? FriendRelation.outgoing
          : FriendRelation.incoming;
      final e = FriendEntry(
        rowId: (r['id'] as num).toInt(),
        playerId: other,
        name: (p?['display_name'] as String?) ?? '?',
        power: (p?['war_power'] as num?)?.toInt() ?? 0,
        relation: relation,
        since:
            DateTime.tryParse(r['updated_at'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
      );
      switch (relation) {
        case FriendRelation.friend:
          friends.add(e);
        case FriendRelation.incoming:
          incoming.add(e);
        case FriendRelation.outgoing:
          outgoing.add(e);
        case FriendRelation.none:
          break;
      }
    }
    int byName(FriendEntry a, FriendEntry b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());
    friends.sort(byName);
    incoming.sort((a, b) => b.since.compareTo(a.since));
    outgoing.sort((a, b) => b.since.compareTo(a.since));
    return FriendState(
      friends: friends,
      incoming: incoming,
      outgoing: outgoing,
      loaded: true,
    );
  }

  static FriendRelation relationTo(String playerId) =>
      state.value.relationTo(playerId);

  /// Arkadaş isteği gönderir (karşı taraf zaten istediyse arkadaş olunur).
  static Future<FriendRequestResult> request(String playerId) async {
    final db = _db;
    if (db == null) return FriendRequestResult.failed;
    final r = await GameServer.instance.call('friend_request', {
      'target': playerId,
    });
    unawaited(refresh());
    if (!r.ok) {
      debugPrint('Arkadaşlar: istek gönderilemedi: ${r.error}');
      return switch (r.error) {
        'FR003' => FriendRequestResult.limit,
        'FR004' => FriendRequestResult.pendingLimit,
        'FR005' => FriendRequestResult.cooldown,
        'FR007' => FriendRequestResult.refused,
        'FR008' => FriendRequestResult.youBlocked,
        _ => FriendRequestResult.failed,
      };
    }
    return switch (r.result['status']) {
      'arkadas' => FriendRequestResult.becameFriends,
      'bekliyor' => FriendRequestResult.alreadyPending,
      'zaten' => FriendRequestResult.alreadyFriends,
      _ => FriendRequestResult.sent,
    };
  }

  /// Gelen isteğe cevap; kabul edilip arkadaş olunduysa true. Arkadaş
  /// sınırı doluysa [FriendLimitError].
  static Future<bool> answer(FriendEntry e, bool accept) async {
    final db = _db;
    if (db == null) return false;
    try {
      final r = await GameServer.instance.call('friend_answer', {
        'id': e.rowId,
        'accept': accept,
      });
      if (r.error == 'FR003') throw const FriendLimitError();
      return r.result['ok'] == true;
    } finally {
      unawaited(refresh());
    }
  }

  /// Giden isteği geri alır ya da arkadaşlıktan çıkarır.
  static Future<void> remove(String playerId) async {
    final db = _db;
    if (db == null) return;
    try {
      await GameServer.instance.call('friend_remove', {'other': playerId});
    } finally {
      unawaited(refresh());
    }
  }

  /// Kam adıyla oyuncu arar (adlar benzersiz değil; en çok 20 sonuç).
  static Future<List<PlayerHit>> search(String query) async {
    final db = _db;
    final q = query.trim();
    if (db == null || q.length < 2) return const [];
    // LIKE joker karakterleri düz harf sayılsın.
    final safe = q.replaceAllMapped(RegExp(r'[\\%_]'), (m) => '\\${m[0]}');
    try {
      final rows = await db
          .from('profiles')
          .select('id, display_name, war_power')
          .ilike('display_name', '%$safe%')
          .neq('id', _me ?? '')
          .order('war_power', ascending: false)
          .limit(20);
      return [
        for (final r in rows)
          PlayerHit(
            id: r['id'] as String,
            name: (r['display_name'] as String?) ?? '?',
            power: (r['war_power'] as num?)?.toInt() ?? 0,
          ),
      ];
    } catch (e) {
      debugPrint('Arkadaşlar: arama başarısız: $e');
      return const [];
    }
  }
}

class FriendLimitError implements Exception {
  const FriendLimitError();
}

/// İstek sonucunun oyuncuya gösterilen metni.
String friendRequestText(FriendRequestResult r, String name) => switch (r) {
  FriendRequestResult.sent => tx(
    '$name kişisine arkadaş isteği gönderildi.',
    'Friend request sent to $name.',
  ),
  FriendRequestResult.becameFriends => tx(
    '$name ile artık arkadaşsınız.',
    'You and $name are now friends.',
  ),
  FriendRequestResult.alreadyPending => tx(
    'İsteğin zaten bekliyor.',
    'Your request is already pending.',
  ),
  FriendRequestResult.alreadyFriends => tx(
    '$name ile zaten arkadaşsınız.',
    'You and $name are already friends.',
  ),
  FriendRequestResult.limit => tx(
    'Arkadaş sınırı dolu (${FriendService.maxFriends}).',
    'Friend limit reached (${FriendService.maxFriends}).',
  ),
  FriendRequestResult.pendingLimit => tx(
    'Cevap bekleyen çok isteğin var. Birkaçını geri al.',
    'You have too many pending requests. Withdraw a few.',
  ),
  FriendRequestResult.cooldown => tx(
    '$name isteğini geri çevirdi. Bir gün sonra yeniden deneyebilirsin.',
    '$name declined your request. You can try again in a day.',
  ),
  FriendRequestResult.refused => tx(
    'Bu oyuncuya istek gönderilemiyor.',
    'You cannot send a request to this player.',
  ),
  FriendRequestResult.youBlocked => tx(
    '$name engelli listende. Önce engeli kaldır.',
    '$name is on your block list. Unblock them first.',
  ),
  FriendRequestResult.failed => tx(
    'İstek gönderilemedi.',
    'Could not send the request.',
  ),
};
