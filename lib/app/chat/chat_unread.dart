import 'dart:async';

import 'package:flutter/foundation.dart';

import '../friends/dm_service.dart';
import '../friends/friend_service.dart';
import '../oba/oba_service.dart';
import '../push/notice_prefs.dart';
import '../server/game_server.dart';
import '../story/story_progress.dart';
import 'chat_service.dart';

/// Sohbetlerin okunmamış sayıları (Murat 24 Ara). Genel ve boy sohbetinde
/// en son görülen mesajın numarası sunucudaki ayarlarda durur; özel
/// mesajlar kendi okundu bilgisini kullanır. Rozeti Ayarlar'dan kapatılan
/// sohbet 0 sayılır. Kendi mesajların, sistem satırları ve engellediklerin
/// sayılmaz. Önsöz bitmeden sohbet kapalıdır, rozet de çıkmaz.
class ChatUnread extends ChangeNotifier {
  ChatUnread._() {
    for (final l in <Listenable>[
      ChatService.messages,
      ObaService.chat,
      DmService.unread,
      FriendService.blocked,
      GameServer.instance,
    ]) {
      l.addListener(_recount);
    }
    _recount();
  }

  static final ChatUnread instance = ChatUnread._();

  Map<ChatBadge, int> _counts = const {};

  /// Bu oturumda görülen son mesaj (sunucudakinden yeniyse geçerli).
  final _seen = <ChatBadge, int>{};

  /// Ekranda açık duran sohbet: gelen mesaj görülmüş sayılır.
  ChatBadge? _open;

  int of(ChatBadge b) => _counts[b] ?? 0;
  int get total => _counts.values.fold(0, (a, b) => a + b);

  static String _key(ChatBadge b) => 'seen_${b.key}';

  static List<ChatMessage> _messages(ChatBadge b) => switch (b) {
    ChatBadge.general => ChatService.messages.value,
    ChatBadge.clan => ObaService.chat.value,
    ChatBadge.private => const [],
  };

  int _marker(ChatBadge b, List<ChatMessage> list) {
    final saved = GameServer.instance.setting(_key(b));
    final server = saved is num ? saved.toInt() : 0;
    final local = _seen[b] ?? 0;
    final m = server > local ? server : local;
    // İlk kez: eski mesajlar okunmamış sayılmaz.
    return m > 0 ? m : _seen[b] = list.last.id;
  }

  int _count(ChatBadge b) {
    if (!StoryProgress.instance.prologueDone) return 0;
    if (b == ChatBadge.private) {
      return NoticePrefs.badge(b)
          ? DmService.unread.value.values.fold(0, (a, n) => a + n)
          : 0;
    }
    final list = _messages(b);
    if (list.isEmpty) return 0;
    if (_open == b) _seen[b] = list.last.id;
    final seen = _marker(b, list);
    if (!NoticePrefs.badge(b)) return 0;
    final blocked = FriendService.blocked.value;
    return list
        .where(
          (m) =>
              m.id > seen &&
              m.playerId.isNotEmpty &&
              m.playerId != ChatService.myId &&
              !blocked.containsKey(m.playerId),
        )
        .length;
  }

  void _recount() {
    final next = {for (final b in ChatBadge.values) b: _count(b)};
    if (mapEquals(next, _counts)) return;
    _counts = next;
    notifyListeners();
  }

  /// [b] ekranda açıldı; null: sohbet kapandı. Görülen yer açılışta ve
  /// kapanışta sunucuya yazılır.
  void show(ChatBadge? b) {
    if (b == _open) return;
    final before = _open;
    _open = b;
    _recount();
    if (before != null) _save(before);
    if (b != null) _save(b);
  }

  void _save(ChatBadge b) {
    final id = _seen[b] ?? 0;
    final saved = GameServer.instance.setting(_key(b));
    if (id <= (saved is num ? saved : 0)) return;
    unawaited(GameServer.instance.saveSetting(_key(b), id));
  }
}
