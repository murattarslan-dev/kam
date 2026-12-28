import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'chat_service.dart';

/// Süren bir savaşın sohbeti (Murat 28 Ara): izleyenler ve savaşan iki
/// oyuncu yazar. Mesajlar arenanın kenarında kısa süre görünür, tamamı
/// günlük ekranındadır. Susturma, küfür sansürü ve hız sınırı sunucuda:
/// supabase/migrations/20261228140000_battle_chat.sql.
class BattleChat {
  BattleChat(this.battleId);

  final String battleId;

  static const maxLength = 120;
  static const _keep = 50;
  static const _columns = 'id, player_id, sender_name, body, created_at';

  /// Eskiden yeniye son mesajlar.
  final messages = ValueNotifier<List<ChatMessage>>(const []);

  /// Savaş açıkken gelen her yeni mesaj (ilk yüklenenler değil).
  void Function(ChatMessage m)? onNew;

  SupabaseClient? _db;
  RealtimeChannel? _live;
  bool _closed = false;

  /// Son mesajları çeker, yenileri dinler.
  void start() {
    try {
      final db = _db = Supabase.instance.client;
      _live = db
          .channel('battle-chat:$battleId')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'battle_chat',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'battle_id',
              value: battleId,
            ),
            callback: (p) => receive(ChatMessage.fromRow(p.newRecord)),
          )
          .subscribe((status, _) {
            // (Yeniden) bağlanınca kaçan mesajlar da gelir.
            if (status == RealtimeSubscribeStatus.subscribed) _refresh();
          });
    } catch (e) {
      // Testlerde Supabase yok.
      debugPrint('Savaş sohbeti dinlenemedi: $e');
    }
  }

  Future<void> _refresh() async {
    try {
      final rows = await _db!
          .from('battle_chat')
          .select(_columns)
          .eq('battle_id', battleId)
          .order('id', ascending: false)
          .limit(_keep);
      if (!_closed) _merge([for (final r in rows) ChatMessage.fromRow(r)]);
    } catch (e) {
      debugPrint('Savaş sohbeti okunamadı: $e');
    }
  }

  /// Yeni mesaj; aynısı ikinci kez gelirse (gönderim cevabı + yayın) yok
  /// sayılır.
  void receive(ChatMessage m) {
    if (_closed || messages.value.any((x) => x.id == m.id)) return;
    _merge([m]);
    onNew?.call(m);
  }

  void _merge(List<ChatMessage> add) {
    final all = {
      for (final m in messages.value) m.id: m,
      for (final m in add) m.id: m,
    }.values.toList()..sort((a, b) => a.id.compareTo(b.id));
    messages.value = all.length > _keep ? all.sublist(all.length - _keep) : all;
  }

  /// [ChatSendResult.locked]: savaş bitti, artık yazılmaz.
  Future<ChatSendResult> send(String text) async {
    final body = text.trim();
    if (body.isEmpty) return ChatSendResult.empty;
    final db = _db;
    if (db == null) return ChatSendResult.offline;
    try {
      final row = await db
          .from('battle_chat')
          .insert({'battle_id': battleId, 'body': body})
          .select(_columns)
          .single();
      receive(ChatMessage.fromRow(row));
      return ChatSendResult.ok;
    } on PostgrestException catch (e) {
      return switch (e.code) {
        'P0429' => ChatSendResult.tooFast,
        'BC001' => ChatSendResult.locked,
        'MU001' => ChatService.muted(e),
        _ => ChatSendResult.failed,
      };
    } catch (e) {
      debugPrint('Savaş sohbeti: gönderilemedi: $e');
      return ChatSendResult.offline;
    }
  }

  void close() {
    _closed = true;
    onNew = null;
    final ch = _live;
    _live = null;
    if (ch != null) unawaited(_db!.removeChannel(ch));
    messages.dispose();
  }
}
