import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Sohbette bir mesaj.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.playerId,
    required this.name,
    required this.body,
    required this.at,
  });

  factory ChatMessage.fromRow(Map<String, dynamic> r) => ChatMessage(
    id: (r['id'] as num).toInt(),
    playerId: r['player_id'] as String,
    name: (r['sender_name'] as String?) ?? '',
    body: r['body'] as String,
    at: DateTime.parse(r['created_at'] as String).toLocal(),
  );

  final int id;
  final String playerId;
  final String name;
  final String body;
  final DateTime at;
}

/// Gönderim sonucu.
enum ChatSendResult {
  ok,
  empty,
  tooFast,
  offline,
  failed,
  blocked,
  locked,
  muted,
}

/// Oyun içi sohbet (Murat 19 Ara): tüm oyuncuların ortak "genel" kanalı.
/// Açılışta son mesajlar çekilir, yenileri Supabase Realtime ile anında
/// gelir. Gönderen adı ve zaman sunucuda yazılır; mesaj en çok
/// [maxLength] karakter, oyuncu başına 2 saniyede bir mesaj. Şema:
/// supabase/migrations/20261219150000_chat.sql.
class ChatService {
  ChatService._();

  static const channel = 'genel';
  static const maxLength = 200;

  /// Bellekte tutulan son mesaj sayısı.
  static const keep = 100;

  /// Eskiden yeniye son mesajlar.
  static final messages = ValueNotifier<List<ChatMessage>>(const []);

  /// Oyuncu kimliği → boyunun kısa adı (Murat 20 Ara: genel sohbette
  /// oyuncunun hangi boydan olduğu görünsün). Boysuz oyuncu haritada
  /// boş dizeyle durur ki tekrar sorulmasın.
  static final tags = ValueNotifier<Map<String, String>>(const {});

  /// Sohbet sunucuya bağlı mı (tablo yoksa ya da bağlantı yoksa false).
  static final available = ValueNotifier<bool>(false);

  static SupabaseClient? _db;
  static String? _playerId;
  static RealtimeChannel? _live;

  static String? get myId => _playerId;

  /// Testlerde "kendi" mesajlarını göstermek için.
  @visibleForTesting
  static set debugMyId(String? id) => _playerId = id;

  /// Ana sayfa açılınca bir kez: son mesajları çeker, yenileri dinler.
  static void start(SupabaseClient db, String? playerId) {
    if (playerId == null || _live != null) return;
    _db = db;
    _playerId = playerId;
    _live = db
        .channel('chat:$channel')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chat_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'channel',
            value: channel,
          ),
          callback: (p) => _add(ChatMessage.fromRow(p.newRecord)),
        )
        .subscribe((status, _) {
          // Bağlantı koptuktan sonra yeniden bağlanınca aradaki mesajlar
          // kaçmasın diye liste baştan çekilir.
          if (status == RealtimeSubscribeStatus.subscribed) {
            unawaited(refresh());
          }
        });
  }

  /// Son [keep] mesajı sunucudan çeker.
  static Future<void> refresh() async {
    final db = _db;
    if (db == null) return;
    try {
      final rows = await db
          .from('chat_messages')
          .select('id, player_id, sender_name, body, created_at')
          .eq('channel', channel)
          .order('id', ascending: false)
          .limit(keep);
      messages.value = [for (final r in rows.reversed) ChatMessage.fromRow(r)];
      available.value = true;
      // Boy değişmiş olabilir: açılışta görünen herkesin kısa adı yenilenir.
      unawaited(_loadTags({for (final m in messages.value) m.playerId}, true));
    } catch (e) {
      debugPrint('Sohbet: mesajlar alınamadı: $e');
    }
  }

  /// Kısa adları sunucudan çeker ([all] değilse yalnız bilinmeyenleri).
  static Future<void> _loadTags(Set<String> ids, bool all) async {
    final db = _db;
    if (db == null) return;
    final want = all
        ? ids.toList()
        : [
            for (final id in ids)
              if (!tags.value.containsKey(id)) id,
          ];
    if (want.isEmpty) return;
    try {
      final rows = await db
          .from('oba_members')
          .select('player_id, obalar(tag)')
          .inFilter('player_id', want);
      final next = {...tags.value};
      for (final id in want) {
        next[id] = '';
      }
      for (final r in rows) {
        next[r['player_id'] as String] =
            ((r['obalar'] as Map?)?['tag'] as String?) ?? '';
      }
      tags.value = next;
    } catch (e) {
      debugPrint('Sohbet: kısa adlar alınamadı: $e');
    }
  }

  /// Bir oyuncunun kısa adını bilinen değerle yazar (kendi boyu yenilenince).
  static void setTag(String playerId, String tag) {
    if (tags.value[playerId] == tag) return;
    tags.value = {...tags.value, playerId: tag};
  }

  static void _add(ChatMessage m) {
    unawaited(_loadTags({m.playerId}, false));
    final list = messages.value;
    if (list.any((x) => x.id == m.id)) return;
    final next = [...list, m]..sort((a, b) => a.id.compareTo(b.id));
    messages.value = next.length > keep
        ? next.sublist(next.length - keep)
        : next;
  }

  /// Susturulduysa ne zamana kadar (son reddedilen mesajdan).
  static DateTime? mutedUntil;

  /// Sunucu susturulan oyuncunun mesajını MU001 ile reddeder, bitiş zamanı
  /// ayrıntıda. Üç sohbette de aynı.
  static ChatSendResult muted(PostgrestException e) {
    mutedUntil = DateTime.tryParse('${e.details}')?.toLocal();
    return ChatSendResult.muted;
  }

  /// Mesaj gönderir; gelen kopya Realtime'dan da düşer, iki kez eklenmez.
  static Future<ChatSendResult> send(String text) async {
    final body = text.trim();
    if (body.isEmpty) return ChatSendResult.empty;
    final db = _db;
    if (db == null) return ChatSendResult.offline;
    try {
      final row = await db
          .from('chat_messages')
          .insert({
            'channel': channel,
            'body': body.length > maxLength
                ? body.substring(0, maxLength)
                : body,
          })
          .select('id, player_id, sender_name, body, created_at')
          .single();
      _add(ChatMessage.fromRow(row));
      return ChatSendResult.ok;
    } on PostgrestException catch (e) {
      if (e.code == 'P0429') return ChatSendResult.tooFast;
      if (e.code == 'ST001') return ChatSendResult.locked;
      if (e.code == 'MU001') return muted(e);
      debugPrint('Sohbet: gönderilemedi: ${e.message}');
      return ChatSendResult.failed;
    } catch (e) {
      debugPrint('Sohbet: gönderilemedi: $e');
      return ChatSendResult.offline;
    }
  }
}
