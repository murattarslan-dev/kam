import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../chat/chat_service.dart';
import '../chat/stickers.dart';
import '../push/push_service.dart';
import '../server/game_server.dart';

/// Bir özel sohbetin listedeki özeti: kiminle, son mesaj.
@immutable
class DmThread {
  const DmThread({
    required this.peerId,
    required this.peerName,
    required this.lastBody,
    required this.lastAt,
    required this.lastMine,
  });

  final String peerId;
  final String peerName;
  final String lastBody;
  final DateTime lastAt;

  /// Son mesajı ben mi yazdım ("Sen: ..." diye gösterilir).
  final bool lastMine;
}

/// Özel sohbet (Murat 20 Ara): birebir mesajlaşma. İlk sürümde yalnız
/// arkadaşlar yazabiliyordu; Murat 20 Ara: arkadaş olmadan da yazılabilsin.
/// Engel varsa yazılamaz; iki taraf okur. Şema:
/// supabase/migrations/20261220103000_blocks_reports_dm.sql (+ 20261220220000).
///
/// Oyuncuya gelen ve onun gönderdiği mesajlar tek Realtime kanalından
/// dinlenir: açık sohbet varsa oraya eklenir, yoksa okunmamış sayısı artar.
class DmService {
  DmService._();

  static const maxLength = 300;
  static const keep = 100;

  /// Arkadaş kimliği → okunmamış mesaj sayısı.
  static final unread = ValueNotifier<Map<String, int>>(const {});

  /// Sohbetler, son mesajı en yeni olan üstte (Özel sekmesinin listesi).
  static final threads = ValueNotifier<List<DmThread>>(const []);

  /// Sohbet listesi en az bir kez çekildi mi.
  static final threadsLoaded = ValueNotifier<bool>(false);

  /// Oyuncu kimliği → ad (arkadaş olmayanların adı profillerden).
  static final Map<String, String> _names = {};

  static SupabaseClient? _db;
  static String? _me;
  static String _myName = '';
  static RealtimeChannel? _live;
  static DmConversation? _open;

  static String? get myId => _me;

  static void start(SupabaseClient db, String? playerId, String myName) {
    _myName = myName;
    if (playerId == null || _live != null) return;
    _db = db;
    _me = playerId;
    PostgresChangeFilter by(String column) => PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: column,
      value: playerId,
    );
    _live = db
        .channel('dm:$playerId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'private_messages',
          filter: by('recipient'),
          callback: (p) => _incoming(p.newRecord),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'private_messages',
          filter: by('sender'),
          callback: (p) {
            _open?._addRow(p.newRecord);
            unawaited(_touchThread(p.newRecord));
          },
        )
        .subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            unawaited(refreshUnread());
            unawaited(refreshThreads());
            unawaited(_open?.refresh());
          }
        });
  }

  static void _incoming(Map<String, dynamic> row) {
    unawaited(_touchThread(row));
    final sender = row['sender'] as String;
    final open = _open;
    if (open != null && open.peerId == sender) {
      open._addRow(row);
      unawaited(markRead(sender));
      return;
    }
    unread.value = {...unread.value, sender: (unread.value[sender] ?? 0) + 1};
  }

  static Future<void> refreshUnread() async {
    final db = _db;
    final me = _me;
    if (db == null || me == null) return;
    try {
      final rows = await db
          .from('private_messages')
          .select('sender')
          .eq('recipient', me)
          .isFilter('read_at', null)
          .limit(500);
      final map = <String, int>{};
      for (final r in rows) {
        final s = r['sender'] as String;
        if (_open?.peerId == s) continue;
        map[s] = (map[s] ?? 0) + 1;
      }
      unread.value = map;
    } catch (e) {
      debugPrint('Özel sohbet: okunmamışlar alınamadı: $e');
    }
  }

  /// Bilinen bir ad (arkadaş listesi, açılan sohbet) önbelleğe yazılır.
  static void rememberName(String playerId, String name) {
    if (name.isNotEmpty) _names[playerId] = name;
  }

  static Future<void> _fetchNames(SupabaseClient db, Set<String> ids) async {
    final want = [
      for (final id in ids)
        if (!_names.containsKey(id)) id,
    ];
    if (want.isEmpty) return;
    try {
      final rows = await db
          .from('profiles')
          .select('id, display_name')
          .inFilter('id', want);
      for (final r in rows) {
        _names[r['id'] as String] = (r['display_name'] as String?) ?? '?';
      }
    } catch (e) {
      debugPrint('Özel sohbet: adlar alınamadı: $e');
    }
  }

  static DmThread _threadOf(Map<String, dynamic> r, String me) {
    final mine = r['sender'] == me;
    final peer = (mine ? r['recipient'] : r['sender']) as String;
    return DmThread(
      peerId: peer,
      peerName: _names[peer] ?? '?',
      lastBody: chatPreview(r['body'] as String),
      lastAt: DateTime.parse(r['created_at'] as String).toLocal(),
      lastMine: mine,
    );
  }

  /// Sohbet listesini çeker: son mesajlardan her kişinin en yenisi.
  static Future<void> refreshThreads() async {
    final db = _db;
    final me = _me;
    if (db == null || me == null) return;
    try {
      final rows = await db
          .from('private_messages')
          .select('id, sender, recipient, body, created_at')
          .or('sender.eq.$me,recipient.eq.$me')
          .order('id', ascending: false)
          .limit(500);
      final latest = <String, Map<String, dynamic>>{};
      for (final r in rows) {
        final peer =
            (r['sender'] == me ? r['recipient'] : r['sender']) as String;
        latest.putIfAbsent(peer, () => r);
      }
      await _fetchNames(db, latest.keys.toSet());
      threads.value = [for (final r in latest.values) _threadOf(r, me)];
      threadsLoaded.value = true;
    } catch (e) {
      debugPrint('Özel sohbet: sohbetler alınamadı: $e');
    }
  }

  /// Yeni mesaj gelince ya da gidince o kişinin sohbeti en üste çıkar.
  static Future<void> _touchThread(Map<String, dynamic> r) async {
    final db = _db;
    final me = _me;
    if (db == null || me == null) return;
    final peer = (r['sender'] == me ? r['recipient'] : r['sender']) as String;
    await _fetchNames(db, {peer});
    final t = _threadOf(r, me);
    threads.value = [
      t,
      for (final x in threads.value)
        if (x.peerId != peer) x,
    ];
  }

  static Future<void> markRead(String peerId) async {
    final db = _db;
    if (db == null) return;
    if (unread.value.containsKey(peerId)) {
      unread.value = {...unread.value}..remove(peerId);
    }
    final r = await GameServer.instance.call('dm_mark_read', {'other': peerId});
    if (!r.ok) debugPrint('Özel sohbet: okundu yazılamadı: ${r.error}');
  }

  /// Bir oyuncuyla sohbeti açar; ekran kapanınca [DmConversation.close].
  static DmConversation open(String peerId, String peerName) {
    rememberName(peerId, peerName);
    _open?.close();
    final c = DmConversation._(peerId, peerName);
    _open = c;
    unawaited(c.refresh());
    unawaited(markRead(peerId));
    return c;
  }
}

/// Açık bir özel sohbet.
class DmConversation {
  DmConversation._(this.peerId, this.peerName);

  final String peerId;
  final String peerName;

  /// Eskiden yeniye mesajlar ([ChatMessage] biçiminde, genel sohbetle aynı
  /// ekran çizer).
  final messages = ValueNotifier<List<ChatMessage>>(const []);

  /// Mesajlar en az bir kez çekildi mi.
  final loaded = ValueNotifier<bool>(false);

  ChatMessage _fromRow(Map<String, dynamic> r) {
    final sender = r['sender'] as String;
    return ChatMessage(
      id: (r['id'] as num).toInt(),
      playerId: sender,
      name: sender == peerId ? peerName : DmService._myName,
      body: r['body'] as String,
      at: DateTime.parse(r['created_at'] as String).toLocal(),
    );
  }

  void _addRow(Map<String, dynamic> r) {
    final other = r['sender'] == peerId || r['recipient'] == peerId;
    if (!other) return;
    final m = _fromRow(r);
    final list = messages.value;
    if (list.any((x) => x.id == m.id)) return;
    final next = [...list, m]..sort((a, b) => a.id.compareTo(b.id));
    messages.value = next.length > DmService.keep
        ? next.sublist(next.length - DmService.keep)
        : next;
  }

  Future<void> refresh() async {
    final db = DmService._db;
    final me = DmService._me;
    if (db == null || me == null) return;
    try {
      final rows = await db
          .from('private_messages')
          .select('id, sender, recipient, body, created_at')
          .or(
            'and(sender.eq.$me,recipient.eq.$peerId),'
            'and(sender.eq.$peerId,recipient.eq.$me)',
          )
          .order('id', ascending: false)
          .limit(DmService.keep);
      messages.value = [for (final r in rows.reversed) _fromRow(r)];
      loaded.value = true;
    } catch (e) {
      debugPrint('Özel sohbet: mesajlar alınamadı: $e');
    }
  }

  /// Mesaj gönderir. Aralarında engel varsa [ChatSendResult.blocked].
  Future<ChatSendResult> send(String text) async {
    final body = text.trim();
    if (body.isEmpty) return ChatSendResult.empty;
    final db = DmService._db;
    if (db == null) return ChatSendResult.offline;
    try {
      final row = await db
          .from('private_messages')
          .insert({
            'recipient': peerId,
            'body': body.length > DmService.maxLength
                ? body.substring(0, DmService.maxLength)
                : body,
          })
          .select('id, sender, recipient, body, created_at')
          .single();
      _addRow(row);
      unawaited(DmService._touchThread(row));
      PushService.chatSent(
        'ozel',
        (row['id'] as num).toInt(),
        to: peerId,
        every: const Duration(seconds: 30),
      );
      return ChatSendResult.ok;
    } on PostgrestException catch (e) {
      if (e.code == 'P0429') return ChatSendResult.tooFast;
      if (e.code == 'FR006') return ChatSendResult.blocked;
      if (e.code == 'ST001') return ChatSendResult.locked;
      if (e.code == 'MU001') return ChatService.muted(e);
      debugPrint('Özel sohbet: gönderilemedi: ${e.message}');
      return ChatSendResult.failed;
    } catch (e) {
      debugPrint('Özel sohbet: gönderilemedi: $e');
      return ChatSendResult.offline;
    }
  }

  void close() {
    if (DmService._open == this) DmService._open = null;
  }
}
