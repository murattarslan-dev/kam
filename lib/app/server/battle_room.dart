/// Sunucudaki savaşın istemci ucu (Murat 20 Ara: bot ve hikaye dahil her
/// savaş sunucuda, kendi yayın odasıyla).
///
/// Savaş `game` işlevinde açılır (battle_start), oyuncunun her hamlesi
/// REST ile gider (battle_move). Sunucu hamleyi doğrular, botun cevabını
/// kendisi oynar ve yeni hamleleri `battle:<id>` odasından yayınlar.
/// Hamleyi gönderen cihaz aynı hamleleri REST cevabında da alır; ekran
/// hamle numarasıyla tekrarları ayıklar.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'game_server.dart';

/// Günlükteki bir hamle (sunucunun yayınladığı biçim).
class RoomMove {
  const RoomMove(this.n, this.action, this.hash, {this.bot = false});

  final int n;
  final BattleAction action;
  final int hash;
  final bool bot;

  static RoomMove? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final n = (raw['n'] as num?)?.toInt();
    final m = raw['m'];
    if (n == null || m is! Map) return null;
    try {
      return RoomMove(
        n,
        decodeAction(Map<String, Object?>.from(m)),
        (raw['h'] as num?)?.toInt() ?? 0,
        bot: raw['bot'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Hamle gönderiminin sonucu.
class RoomReply {
  const RoomReply({this.moves = const [], this.error, this.rewards, this.san});

  final List<RoomMove> moves;
  final String? error;

  /// Ganimetli savaş bittiyse sunucunun hesapladığı gelişim ve ganimet.
  final BattleRewards? rewards;

  /// Biten sıralama savaşının Şan değişimi.
  final int? san;

  bool get ok => error == null;
}

class BattleRoom {
  BattleRoom._(
    this.id,
    this.record,
    this.setup,
    this.opening,
    this._args, {
    this.info = const {},
    this.history = const [],
  });

  /// Sunucunun açılışta eklediği bilgiler (ör. turnuva rakibinin adı).
  final Map<String, Object?> info;

  /// `battles.id`.
  final String id;
  final BattleRecord record;
  final BattleSetup setup;

  /// Yarım kalmış savaş sürdürülüyorsa şimdiye kadarki hamleler; ekran
  /// bunları sessizce oynayıp kaldığı yerden açılır.
  final List<RoomMove> history;

  /// İlk sıra bottaysa botun açılış hamleleri.
  final List<RoomMove> opening;
  final Map<String, Object?> _args;

  RealtimeChannel? _channel;
  Future<RoomReply>? _lastSend;

  /// Savaş sonuna kadar oynandı mı (savaş ekranı yazar).
  bool finished = false;

  /// Biten savaşın kazandırdıkları; son hamlenin cevabı beklenir. Kazanç
  /// yoksa (ör. hikayede yenilgi) null.
  Future<BattleRewards?> earned() async => (await _lastSend)?.rewards;

  /// Arena sıralama savaşı mı.
  bool get ranked => record.meta['arena'] != null;

  /// Sıralama savaşının Şan değişimi (son hamlenin cevabı beklenir).
  Future<int?> earnedSan() async => (await _lastSend)?.san;

  static List<RoomMove> _moves(Object? raw) => [
    for (final m in raw as List? ?? const []) ?RoomMove.tryParse(m),
  ];

  /// Savaşı sunucuda açar. Hikaye: `{kind: story, story: id}`; hazırlık:
  /// `{kind: practice, team, rival, rivalTier, rivalLevel, first, bot,
  /// difficulty}`. Açılamazsa null.
  static Future<BattleRoom?> start(Map<String, Object?> args) async {
    // Sunucu savaşı bu uygulamanın bildiği kurallarla açsın.
    final a = args['kind'] == 'story' ? {...args, 'rules': storyRules} : args;
    return fromReply(await GameServer.instance.call('battle_start', a), a);
  }

  /// battle_start cevabından oda (hata koduna bakmak isteyenler için).
  static Future<BattleRoom?> fromReply(
    GameReply r,
    Map<String, Object?> args,
  ) async {
    final id = r.result['id'];
    final rec = r.result['record'];
    if (!r.ok || id is! String || rec is! Map) {
      debugPrint('battle_start: ${r.error}');
      return null;
    }
    final record = BattleRecord.fromJson(Map<String, Object?>.from(rec));
    return BattleRoom._(
      id,
      record,
      record.setup(),
      _moves(r.result['moves']),
      args,
      info: Map<String, Object?>.from(r.result['info'] as Map? ?? const {}),
    );
  }

  /// Oyuncunun yarım kalmış hikaye savaşı (uygulama kapandı ya da çöktü):
  /// [stories] içindeki savaşlardan sunucuda hâlâ süreni. Yoksa, okunamazsa
  /// ya da kurallar o günden beri değiştiyse (günlük aynı sonucu vermiyor)
  /// null.
  static Future<BattleRoom?> unfinishedStory(Set<String> stories) async {
    if (stories.isEmpty) return null;
    try {
      final found = await _findStory(stories);
      if (found == null) return null;
      final (id, raw) = found;
      final record = BattleRecord.fromJson(raw);
      final setup = record.setup();
      final args = {
        'kind': 'story',
        'story': record.story,
        'rules': storyRules,
      };
      final log = await BattleRoom._(
        id,
        record,
        setup,
        const [],
        args,
      ).fetchLog();
      if (log == null) return null;
      final battle = Battle.start(setup);
      for (final m in log) {
        if (!battle.apply(m.action).accepted) return null;
        if (m.hash != 0 && m.hash != battle.state.hash) return null;
      }
      if (battle.state.isOver) return null;
      return BattleRoom._(id, record, setup, const [], args, history: log);
    } catch (e) {
      debugPrint('Yarım hikaye savaşı okunamadı: $e');
      return null;
    }
  }

  static Future<(String, Map<String, Object?>)?> _findStory(
    Set<String> stories,
  ) async {
    final local = GameServer.instance.localBattles;
    if (local != null) {
      for (final e in local.entries.toList().reversed) {
        if (!e.value.over && stories.contains(e.value.record['story'])) {
          return (e.key, e.value.record);
        }
      }
      return null;
    }
    final db = Supabase.instance.client;
    final me = db.auth.currentUser?.id;
    if (me == null) return null;
    final row = await db
        .from('battles')
        .select('id, setup')
        .eq('player_a', me)
        .eq('kind', 'hikaye')
        .eq('status', 'suruyor')
        .inFilter('setup->>story', stories.toList())
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle()
        .timeout(const Duration(seconds: 10));
    if (row == null) return null;
    return (
      row['id'] as String,
      Map<String, Object?>.from(row['setup'] as Map),
    );
  }

  /// Aynı ayarlarla yeni savaş ("tekrar").
  Future<BattleRoom?> again() => start(_args);

  /// Oyuncunun [n]. hamlesini gönderir; bağlantı koptuysa ulaşana dek
  /// yeniden dener ([onRetry] her denemeden önce).
  Future<RoomReply> send(
    BattleAction action,
    int n, {
    void Function()? onRetry,
  }) => _lastSend = _send(action, n, onRetry);

  bool _closed = false;

  Future<RoomReply> _send(
    BattleAction action,
    int n,
    void Function()? onRetry,
  ) async {
    final r = await GameServer.instance.callUntilDelivered(
      'battle_move',
      {'id': id, 'n': n, 'action': encodeAction(action)},
      alive: () => !_closed,
      onRetry: onRetry,
    );
    if (!r.ok) return RoomReply(error: r.error);
    final rw = r.result['rewards'];
    return RoomReply(
      moves: _moves(r.result['moves']),
      rewards: rw is Map
          ? BattleRewards.fromJson(Map<String, Object?>.from(rw))
          : null,
      san: ((r.result['arena'] as Map?)?['delta'] as num?)?.toInt(),
    );
  }

  /// Odayı dinler (izleyiciler ve bağlantı kopmalarına karşı).
  void listen(void Function(RoomMove move) onMove) {
    try {
      _channel = Supabase.instance.client
          .channel('battle:$id')
          .onBroadcast(
            event: 'move',
            callback: (msg) {
              final p = msg['payload'] is Map ? msg['payload'] : msg;
              final m = RoomMove.tryParse(p);
              if (m != null) onMove(m);
            },
          )
          .subscribe();
    } catch (e) {
      // Testlerde Supabase yok: REST cevabı yeter.
      debugPrint('Savaş odası dinlenemedi: $e');
    }
  }

  /// Sunucudaki günlüğün tamamı, ilk hamleden sona (bozulma sonrası
  /// yeniden kurmak için); okunamazsa null.
  Future<List<RoomMove>?> fetchLog() async {
    final local = GameServer.instance.localBattle(id);
    if (local != null) {
      return [
        for (final (i, m) in local.log.indexed)
          ?RoomMove.tryParse({'n': i + 1, 'm': m}),
      ];
    }
    try {
      final rows = await Supabase.instance.client
          .from('battle_moves')
          .select('move_no, move, result')
          .eq('battle_id', id)
          .order('move_no', ascending: true)
          .timeout(const Duration(seconds: 10));
      return [
        for (final r in rows)
          ?RoomMove.tryParse({
            'n': r['move_no'],
            'm': r['move'],
            'h': (r['result'] as Map?)?['h'],
          }),
      ];
    } catch (e) {
      debugPrint('Savaş günlüğü okunamadı: $e');
      return null;
    }
  }

  /// Odayı kapatır. [quit]: savaş bitmeden çıkıldı (sunucu savaşı kapatır;
  /// turnuva maçıysa yenilgi yazar).
  void close({bool quit = false}) {
    _closed = true;
    if (quit) {
      GameServer.instance.call('battle_quit', {'id': id});
    }
    final ch = _channel;
    _channel = null;
    if (ch != null) {
      try {
        Supabase.instance.client.removeChannel(ch);
      } catch (_) {}
    }
  }
}
