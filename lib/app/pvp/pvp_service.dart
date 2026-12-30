import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:kam_core/kam_core.dart' show BattleRewards;

import '../economy/toz_gear.dart';
import '../server/game_server.dart';
import 'pvp_link.dart';

/// PvP sunucu işlemleri (Murat 19 Ara). Motor sunucuda yok: sunucu odayı
/// kurar, hamle sırasını korur, iki raporu karşılaştırır. Şema:
/// supabase/migrations/20261219140000_pvp.sql.
class PvpService {
  PvpService._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// Giriş yapılmış oyuncu; Supabase kurulmamışsa (testler) null.
  static String? get myId {
    try {
      return _db.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  /// Kahraman ve takılı Töz 3'ü kimlikle çözer (karşı cihazın kurulumu).
  static HeroDef? heroById(String id) {
    for (final h in Roster.all) {
      if (h.id == id) return h;
    }
    return null;
  }

  static TozDef? tozById(String id) {
    for (final r in gearRecipes) {
      if (r.manual?.id == id) return r.manual;
    }
    return null;
  }

  static BattleSetup decode(Map<String, dynamic> setup) => decodeSetup(
    setup.cast<String, Object?>(),
    heroById: heroById,
    tozById: tozById,
  );

  // ------------------------------------------------------------- çevrimiçi

  /// Şu an uygulaması açık oyuncular (Supabase Presence; tablo yok).
  static final online = ValueNotifier<Set<String>>(const {});
  static RealtimeChannel? _presence;

  static void startPresence() {
    final id = myId;
    if (id == null || _presence != null) return;
    final ch = _db.channel('online', opts: RealtimeChannelConfig(key: id));
    _presence = ch;
    ch
        .onPresenceSync((_) {
          online.value = {for (final s in ch.presenceState()) s.key};
        })
        .subscribe((status, _) async {
          if (status == RealtimeSubscribeStatus.subscribed) {
            await ch.track({'id': id});
          }
        });
  }

  static bool isOnline(String id) => online.value.contains(id);

  // ----------------------------------------------------------------- oda

  /// PvP eylemleri game işlevinde (Murat 20 Ara: bütün kurallar orada).
  /// Kadroyu sunucu kurar; istemci yalnız kahraman kimliklerini yollar.
  static Future<Map<String, Object?>> _call(
    String action,
    Map<String, Object?> args,
  ) async {
    // Bu uygulama kritik halkasını biliyor; rakibinki de biliyorsa açılır.
    final r = await GameServer.instance.call(action, {...args, 'ring': true});
    if (!r.ok) throw PvpError.fromCode(r.error!);
    return r.result;
  }

  /// Davetin kimliği ve cevap süresi (sn).
  static ({String id, int seconds}) _invited(Map<String, Object?> r) =>
      (id: r['id'] as String, seconds: (r['ttl'] as num?)?.toInt() ?? 30);

  /// Profilden meydan okuma; rakip 30 sn içinde cevaplar. [call]: rakip
  /// çevrimdışı, telefon bildirimiyle çağrılır (süre 90 sn uzar).
  static Future<({String id, int seconds})> challenge(
    String target,
    List<String> team, {
    bool call = false,
  }) async => _invited(
    await _call('pvp_challenge', {
      'target': target,
      'team': team,
      'call': call,
    }),
  );

  /// Arkadaşa doğrudan dostluk maçı daveti (kod yok); 30 sn içinde cevap.
  /// [maxed]: tam gelişmiş kahramanlarla (Murat 23 Ara); rakip takımını
  /// kurarken süre 2 dakikadır.
  static Future<({String id, int seconds})> inviteFriend(
    String target,
    List<String> team, {
    bool maxed = false,
    bool call = false,
  }) async => _invited(
    await _call('pvp_invite', {
      'target': target,
      'team': team,
      'maxed': maxed,
      'call': call,
    }),
  );

  /// Meydan okumaya cevap; kabul edildiyse true.
  static Future<bool> answer(
    String battleId,
    bool accept,
    List<String>? team,
  ) async {
    try {
      final r = await _call('pvp_answer', {
        'id': battleId,
        'accept': accept,
        'team': team ?? const <String>[],
      });
      return r['ok'] == true;
    } on PvpError {
      return false;
    }
  }

  static Future<void> cancel(String battleId) async {
    try {
      await _call('pvp_cancel', {'id': battleId});
    } on PvpError {
      // Zaten kapanmış.
    }
  }

  /// "Sırayı rakibe ver": ilk basan bu oyuncuysa true.
  static Future<bool> giveTurn(String battleId) async {
    try {
      return (await _call('pvp_give_turn', {'id': battleId}))['ok'] == true;
    } on PvpError {
      return false;
    }
  }

  /// Hazırlık bittiyse savaşı başlatır; kurulumun son hâli (yoksa null).
  static Future<Map<String, dynamic>?> begin(String battleId) async {
    try {
      final v = (await _call('pvp_begin', {'id': battleId}))['setup'];
      return v is Map ? Map<String, dynamic>.from(v) : null;
    } on PvpError {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> fetchBattle(String battleId) =>
      _db.from('battles').select().eq('id', battleId).maybeSingle();

  /// Savaş satırının değişikliklerini dinler (oda doldu, sıra verildi...).
  static RealtimeChannel watchBattle(
    String battleId,
    void Function(Map<String, dynamic> row) onChange,
  ) => _db
      .channel('battle-row:$battleId')
      .onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'battles',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'id',
          value: battleId,
        ),
        callback: (p) => onChange(p.newRecord),
      )
      .subscribe();

  /// Bu oyuncuya gelen meydan okumalar (uygulamanın her yerinde).
  static RealtimeChannel? watchIncoming(
    void Function(Map<String, dynamic> row) onChallenge,
  ) {
    final id = myId;
    if (id == null) return null;
    return _db
        .channel('incoming:$id')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'battles',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'player_b',
            value: id,
          ),
          callback: (p) {
            final r = p.newRecord;
            // Meydan okuma (pvp) ya da arkadaşın dostluk daveti.
            if ((r['kind'] == 'pvp' || r['kind'] == 'dostluk') &&
                r['phase'] == 'davet') {
              onChallenge(r);
            }
          },
        )
        .subscribe();
  }

  /// Oyuncuyu bekleyen, süresi dolmamış davet (oyun kapalıyken gelen).
  static Future<Map<String, dynamic>?> pendingInvite() async {
    final id = myId;
    if (id == null) return null;
    final now = DateTime.fromMillisecondsSinceEpoch(GameServer.instance.now());
    return _db
        .from('battles')
        .select()
        .eq('player_b', id)
        .eq('phase', 'davet')
        .inFilter('kind', ['pvp', 'dostluk'])
        .gt('expires_at', now.toUtc().toIso8601String())
        .order('expires_at', ascending: false)
        .limit(1)
        .maybeSingle();
  }

  static Future<void> unwatch(RealtimeChannel? ch) async {
    if (ch != null) await _db.removeChannel(ch);
  }

  /// Yarım kalan savaş: uygulama yeniden açılınca Arena doğrudan buraya
  /// alır (Murat 19 Ara). Son 2 saatte başlamış, bitmemiş savaşlar.
  static Future<Map<String, dynamic>?> activeBattle() async {
    final id = myId;
    if (id == null) return null;
    try {
      return await _db
          .from('battles')
          .select()
          .or('player_a.eq.$id,player_b.eq.$id')
          .eq('status', 'suruyor')
          .eq('phase', 'savas')
          // Turnuvanın bot maçları PvP gibi sürdürülmez.
          .isFilter('setup->>bot', null)
          .gt(
            'created_at',
            DateTime.now()
                .toUtc()
                .subtract(const Duration(hours: 2))
                .toIso8601String(),
          )
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
    } catch (e) {
      debugPrint('PvP: yarım savaş okunamadı: $e');
      return null;
    }
  }

  static Future<String> nameOf(String playerId) async {
    final r = await _db
        .from('profiles')
        .select('display_name')
        .eq('id', playerId)
        .maybeSingle();
    return r?['display_name'] as String? ?? '?';
  }

  /// Oyuncu profili (sıralama ve sohbetten açılan ekran için); yoksa null.
  static Future<PlayerCard?> card(String playerId) async {
    try {
      final r = await _db
          .from('profiles')
          .select('display_name, war_power, san')
          .eq('id', playerId)
          .maybeSingle();
      if (r == null) return null;
      final wins = await _db
          .from('battles')
          .select('id')
          .eq('kind', 'pvp')
          .eq('winner', playerId)
          .count(CountOption.exact);
      final played = await _db
          .from('battles')
          .select('id')
          .eq('kind', 'pvp')
          .eq('status', 'bitti')
          .or('player_a.eq.$playerId,player_b.eq.$playerId')
          .count(CountOption.exact);
      return PlayerCard(
        id: playerId,
        name: r['display_name'] as String? ?? '?',
        power: (r['war_power'] as num?)?.toInt() ?? 0,
        san: (r['san'] as num?)?.toInt() ?? 1000,
        wins: wins.count,
        played: played.count,
      );
    } catch (e) {
      debugPrint('PvP: profil okunamadı: $e');
      return null;
    }
  }

  /// Oyuncunun Şan puanı (sütun yoksa null).
  static Future<int?> sanOf(String playerId) async {
    try {
      final r = await _db
          .from('profiles')
          .select('san')
          .eq('id', playerId)
          .maybeSingle();
      return (r?['san'] as num?)?.toInt();
    } catch (_) {
      return null;
    }
  }

  /// Savaş satırından bağlantı kurar (yeni ya da yarım kalmış savaş).
  static Future<PvpMatch> open(Map<String, dynamic> row) async {
    final id = myId!;
    final me = row['player_a'] == id ? Side.a : Side.b;
    final rival = (me == Side.a ? row['player_b'] : row['player_a']) as String;
    return PvpMatch._(
      battleId: row['id'] as String,
      me: me,
      rivalId: rival,
      rivalName: await nameOf(rival),
      rewards: row['kind'] == 'pvp',
      history: await readBattleLog(row['id'] as String),
    );
  }
}

/// Başka bir oyuncunun profilde gösterilen bilgileri.
class PlayerCard {
  const PlayerCard({
    required this.id,
    required this.name,
    required this.power,
    required this.san,
    required this.wins,
    required this.played,
  });

  final String id;
  final String name;
  final int power;
  final int san;

  /// Meydan okuma (ganimetli PvP) zaferi ve biten maç sayısı.
  final int wins;
  final int played;
}

class PvpError implements Exception {
  const PvpError(this.code);

  /// notFound, own, version, blocked, notFriend, unknown
  final String code;

  /// game işlevinin hata kodundan.
  factory PvpError.fromCode(String code) => PvpError(switch (code) {
    'not_found' => 'notFound',
    'own' => 'own',
    'blocked' => 'blocked',
    'not_friend' => 'notFriend',
    'bad_team' => 'badTeam',
    _ => 'unknown',
  });
}

/// Savaşın sunucudaki günlüğü, ilk hamleden sona (hamle, sonrasındaki özet).
Future<List<(BattleAction, int)>> readBattleLog(String battleId) async {
  final rows = await Supabase.instance.client
      .from('battle_moves')
      .select('move_no, move, result')
      .eq('battle_id', battleId)
      .order('move_no', ascending: true)
      .timeout(const Duration(seconds: 10));
  return [
    for (final r in rows)
      (
        decodeAction(Map<String, Object?>.from(r['move'] as Map)),
        ((r['result'] as Map?)?['h'] as num?)?.toInt() ?? 0,
      ),
  ];
}

/// Supabase üzerinden çalışan [PvpLink]: hamle günlüğe yazılır (hamle no
/// anahtarı sırayı korur), sonra rakibe Broadcast ile tek mesaj gider.
/// Kaçan mesajlar günlükten çekilir.
class PvpMatch implements PvpLink {
  PvpMatch._({
    required this.battleId,
    required this.me,
    required this.rivalId,
    required this.rivalName,
    required this.rewards,
    required this.history,
  }) : _count = history.length;

  final String battleId;
  final String rivalId;

  @override
  final Side me;

  @override
  final String rivalName;

  @override
  final bool rewards;

  @override
  final List<(BattleAction, int)> history;

  static SupabaseClient get _db => Supabase.instance.client;

  /// Bilinen (uygulanmış) hamle sayısı.
  int _count;
  final Map<int, (BattleAction, int)> _pending = {};
  void Function(BattleAction, int, int)? _onMove;
  RealtimeChannel? _channel;
  Timer? _poll;
  bool _waiting = false;
  Future<void> _queue = Future.value();

  @override
  set waitingForRival(bool value) => _waiting = value;

  @override
  void listen(void Function(BattleAction action, int hash, int moveNo) onMove) {
    _onMove = onMove;
    _channel = _db
        .channel(
          // Savaşın yayın odası: hamleleri sunucu yayınlar (Murat 20 Ara).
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
        .subscribe((status, _) {
          // Bağlantı (yeniden) kurulunca kaçanlar günlükten çekilir.
          if (status == RealtimeSubscribeStatus.subscribed) _fetchMissing();
        });
    _poll = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_waiting) _fetchMissing();
    });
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

  Future<void> _fetchMissing() async {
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
    } catch (e) {
      debugPrint('PvP: günlük çekilemedi: $e');
    }
  }

  @override
  Future<List<(BattleAction, int)>?> fetchLog() async {
    try {
      final log = await readBattleLog(battleId);
      _count = log.length;
      _pending.removeWhere((n, _) => n <= _count);
      return log;
    } catch (e) {
      debugPrint('PvP: günlük okunamadı: $e');
      return null;
    }
  }

  void Function()? _onRejected;

  @override
  set onRejected(void Function() callback) => _onRejected = callback;

  bool _closed = false;

  /// Hamle REST ile game işlevine gider; sunucu doğrular, günlüğe yazar
  /// ve `battle:<id>` odasından herkese yayınlar (Murat 20 Ara). Sunucu
  /// reddederse ekran günlükten yeniden kurulur. Bağlantı koptuysa hamle
  /// ulaşana dek yeniden gönderilir.
  @override
  void send(BattleAction action, int moveNo, int hash) {
    _count = moveNo;
    _queue = _queue.then((_) async {
      if (_closed) return;
      final r = await GameServer.instance.callUntilDelivered('pvp_move', {
        'id': battleId,
        'n': moveNo,
        'action': encodeAction(action),
      }, alive: () => !_closed);
      if (_closed) return;
      if (!r.ok) {
        debugPrint('PvP: hamle reddedildi ($moveNo): ${r.error}');
        _onRejected?.call();
        return;
      }
      _readEnd(r.result);
    });
  }

  /// Savaş bittiyse sunucunun yazdığı Şan ve ganimet.
  BattleRewards? earned;
  int? _san;
  bool _ended = false;

  void _readEnd(Map<String, Object?> res) {
    if (res['over'] != true && res['san'] == null) return;
    _ended = true;
    final san = res['san'];
    if (san is Map) _san = (san[me.name] as num?)?.toInt();
    final rw = res['rewards'];
    final mine = rw is Map ? rw[me.name] : null;
    if (mine is Map) {
      earned = BattleRewards.fromJson(Map<String, Object?>.from(mine));
    }
  }

  /// Sonucu sunucu hesaplar; burası yalnız sonucu bekler ve okur.
  @override
  Future<int?> finish(Side? winner, int hash, int moves) async {
    await _queue;
    for (var i = 0; i < 8 && !_ended; i++) {
      try {
        final row = await _db
            .from('battles')
            .select('status, result')
            .eq('id', battleId)
            .maybeSingle();
        if (row != null && row['status'] != 'suruyor') {
          final res = row['result'];
          _readEnd({
            'over': true,
            if (res is Map) ...Map<String, Object?>.from(res),
          });
          _ended = true;
          break;
        }
      } catch (e) {
        debugPrint('PvP: sonuç okunamadı: $e');
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    return _san;
  }

  @override
  void close() {
    _closed = true;
    _poll?.cancel();
    final ch = _channel;
    if (ch != null) unawaited(_db.removeChannel(ch));
  }
}
