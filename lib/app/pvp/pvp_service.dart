import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../economy/toz_gear.dart';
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

  /// Dostluk odası açar; (savaş kimliği, 6 haneli kod).
  static Future<(String, String)> createRoom(SideSetup side) async {
    final rows = await _db.rpc(
      'pvp_create_room',
      params: {'p_side': encodeSide(side), 'p_version': wireVersion},
    );
    final r = (rows as List).first as Map;
    return (r['battle_id'] as String, r['code'] as String);
  }

  /// Koda katılır; savaş kimliğini döner. Hata: [PvpError].
  static Future<String> joinRoom(String code, SideSetup side) async {
    try {
      return await _db.rpc(
            'pvp_join_room',
            params: {
              'p_code': code,
              'p_side': encodeSide(side),
              'p_version': wireVersion,
            },
          )
          as String;
    } on PostgrestException catch (e) {
      throw PvpError.from(e);
    }
  }

  /// Profilden meydan okuma; rakip 30 sn içinde cevaplar.
  static Future<String> challenge(String target, SideSetup side) async {
    try {
      return await _db.rpc(
            'pvp_challenge',
            params: {
              'p_target': target,
              'p_side': encodeSide(side),
              'p_version': wireVersion,
            },
          )
          as String;
    } on PostgrestException catch (e) {
      throw PvpError.from(e);
    }
  }

  /// Arkadaşa doğrudan dostluk maçı daveti (kod yok); 30 sn içinde cevap.
  static Future<String> inviteFriend(String target, SideSetup side) async {
    try {
      return await _db.rpc(
            'pvp_invite_friend',
            params: {
              'p_target': target,
              'p_side': encodeSide(side),
              'p_version': wireVersion,
            },
          )
          as String;
    } on PostgrestException catch (e) {
      throw PvpError.from(e);
    }
  }

  /// Meydan okumaya cevap; kabul edildiyse true.
  static Future<bool> answer(String battleId, bool accept, SideSetup? side) =>
      _db
          .rpc(
            'pvp_answer',
            params: {
              'p_battle': battleId,
              'p_accept': accept,
              'p_side': side == null ? <String, Object?>{} : encodeSide(side),
              'p_version': wireVersion,
            },
          )
          .then((v) => v == true);

  static Future<void> cancel(String battleId) =>
      _db.rpc('pvp_cancel', params: {'p_battle': battleId});

  /// "Sırayı rakibe ver": ilk basan bu oyuncuysa true.
  static Future<bool> giveTurn(String battleId) => _db
      .rpc('pvp_give_turn', params: {'p_battle': battleId})
      .then((v) => v == true);

  /// Hazırlık bittiyse savaşı başlatır; kurulumun son hâli (yoksa null).
  static Future<Map<String, dynamic>?> begin(String battleId) async {
    final v = await _db.rpc('pvp_begin', params: {'p_battle': battleId});
    return v == null ? null : Map<String, dynamic>.from(v as Map);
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

  /// Rakibin PvP takımı (dijital kopyası bununla savaşır); yoksa null.
  static Future<SideSetup?> teamOf(String playerId) async {
    try {
      final r = await _db
          .from('profiles')
          .select('pvp_team')
          .eq('id', playerId)
          .maybeSingle();
      final t = r?['pvp_team'];
      if (t is! Map) return null;
      return decodeSide(
        Map<String, Object?>.from(t),
        heroById: heroById,
        tozById: tozById,
      );
    } catch (e) {
      debugPrint('PvP: rakip takımı okunamadı: $e');
      return null;
    }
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

  /// Oyuncunun PvP takımı: çevrimdışıyken dijital kopyası bununla savaşır.
  static Future<void> saveTeam(SideSetup side) async {
    final id = myId;
    if (id == null) return;
    try {
      await _db
          .from('profiles')
          .update({'pvp_team': encodeSide(side)})
          .eq('id', id);
    } catch (e) {
      debugPrint('PvP: takım yazılamadı: $e');
    }
  }

  /// Savaş satırından bağlantı kurar (yeni ya da yarım kalmış savaş).
  static Future<PvpMatch> open(Map<String, dynamic> row) async {
    final id = myId!;
    final me = row['player_a'] == id ? Side.a : Side.b;
    final rival = (me == Side.a ? row['player_b'] : row['player_a']) as String;
    final moves = await _db
        .from('battle_moves')
        .select('move_no, move, result')
        .eq('battle_id', row['id'] as String)
        .order('move_no');
    return PvpMatch._(
      battleId: row['id'] as String,
      me: me,
      rivalId: rival,
      rivalName: await nameOf(rival),
      rewards: row['kind'] == 'pvp',
      history: [
        for (final m in moves)
          (
            decodeAction(Map<String, Object?>.from(m['move'] as Map)),
            ((m['result'] as Map?)?['h'] as num?)?.toInt() ?? 0,
          ),
      ],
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

  factory PvpError.from(PostgrestException e) => PvpError(switch (e.code) {
    'PV001' => 'notFound',
    'PV002' => 'own',
    'PV003' => 'version',
    'PV005' => 'blocked',
    'FR006' => 'notFriend',
    _ => 'unknown',
  });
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
          'pvp:$battleId',
          opts: const RealtimeChannelConfig(self: false),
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
          .order('move_no');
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
  void send(BattleAction action, int moveNo, int hash) {
    _count = moveNo;
    final move = encodeAction(action);
    // Sıra korunsun: yazılar art arda.
    _queue = _queue.then((_) async {
      try {
        await _db.from('battle_moves').insert({
          'battle_id': battleId,
          'move_no': moveNo,
          'player_id': PvpService.myId,
          'move': move,
          'result': {'h': hash},
        });
      } catch (e) {
        // Aynı numara rakipte de yazılmış olabilir (ör. ikisi de süre
        // aşımı yolladı); günlük yeniden çekilir, ekran özeti karşılaştırır.
        debugPrint('PvP: hamle yazılamadı ($moveNo): $e');
      }
      await _channel?.sendBroadcastMessage(
        event: 'move',
        payload: {'n': moveNo, 'm': move, 'h': hash},
      );
    });
  }

  @override
  Future<int?> finish(Side? winner, int hash, int moves) async {
    await _queue;
    // İlk bildiren rakibin raporunu bekler: birkaç kez yeniden sorar.
    for (var i = 0; i < 6; i++) {
      try {
        final r = await _db.rpc(
          'pvp_finish',
          params: {
            'p_battle': battleId,
            'p_winner': winner?.name ?? 'draw',
            'p_hash': hash,
            'p_moves': moves,
          },
        );
        final m = r as Map?;
        if (m == null || m['status'] != 'suruyor') {
          final san = m?['san'];
          return san is Map ? (san[me.name] as num?)?.toInt() : null;
        }
      } catch (e) {
        debugPrint('PvP: sonuç bildirilemedi: $e');
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    return null;
  }

  @override
  void close() {
    _poll?.cancel();
    final ch = _channel;
    if (ch != null) unawaited(_db.removeChannel(ch));
  }
}
