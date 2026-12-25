import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../chat/chat_service.dart';
import '../economy/inventory_sync.dart';
import '../economy/market.dart';
import '../l10n/tx.dart';
import '../push/push_service.dart';
import '../server/game_server.dart';
import '../widgets/prologue_lock.dart' show prologueLockText;

/// Obadaki rol.
enum ObaRole {
  lider('lider', 'Lider', 'Leader'),
  yardimci('yardimci', 'Yardımcı', 'Officer'),
  uye('uye', 'Üye', 'Member');

  const ObaRole(this.db, this._tr, this._en);
  final String db;
  final String _tr;
  final String _en;
  String get label => tx(_tr, _en);

  bool get staff => this != uye;

  static ObaRole fromDb(String? s) =>
      values.firstWhere((r) => r.db == s, orElse: () => uye);
}

/// Obaya katılma yolu.
enum ObaJoinMode {
  acik(
    'acik',
    ('Açık', 'Open'),
    ('Herkes doğrudan katılır.', 'Anyone can join right away.'),
  ),
  basvuru(
    'basvuru',
    ('Başvuruyla', 'By request'),
    ('Lider ya da yardımcı onaylar.', 'The leader or an officer approves.'),
  ),
  davet(
    'davet',
    ('Yalnız davet', 'Invite only'),
    ('Yalnız davet edilenler katılır.', 'Only invited players can join.'),
  );

  const ObaJoinMode(this.db, this._label, this._hint);
  final String db;
  final (String, String) _label;
  final (String, String) _hint;
  String get label => tx(_label.$1, _label.$2);
  String get hint => tx(_hint.$1, _hint.$2);

  static ObaJoinMode fromDb(String? s) =>
      values.firstWhere((m) => m.db == s, orElse: () => acik);
}

@immutable
class Oba {
  const Oba({
    required this.id,
    required this.name,
    this.tag = '',
    required this.motto,
    required this.banner,
    required this.joinMode,
    required this.minPower,
    required this.leaderId,
    required this.memberCount,
  });

  factory Oba.fromRow(Map<String, dynamic> r) => Oba(
    id: (r['id'] as num).toInt(),
    name: r['name'] as String,
    tag: (r['tag'] as String?) ?? '',
    motto: (r['motto'] as String?) ?? '',
    banner: (r['banner'] as String?) ?? 'bozkurt',
    joinMode: ObaJoinMode.fromDb(r['join_mode'] as String?),
    minPower: (r['min_power'] as num?)?.toInt() ?? 0,
    leaderId: r['leader_id'] as String?,
    memberCount: (r['member_count'] as num?)?.toInt() ?? 0,
  );

  static const columns =
      'id, name, tag, motto, banner, join_mode, min_power, leader_id, member_count';

  final int id;
  final String name;

  /// Kısa ad (etiket): genel sohbette oyuncu adının yanında görünür. Eski
  /// obalarda boş olabilir (lider ayarlardan seçer).
  final String tag;
  final String motto;

  /// Sancak: bir kahramanın kimliği (portresi çizilir).
  final String banner;
  final ObaJoinMode joinMode;
  final int minPower;
  final String? leaderId;
  final int memberCount;
}

@immutable
class ObaMember {
  const ObaMember({
    required this.playerId,
    required this.name,
    required this.power,
    this.san = baseSan,
    required this.role,
    required this.joinedAt,
    this.prologueDone = true,
  });

  /// Her oyuncunun başladığı Şan.
  static const baseSan = 1000;

  final String playerId;
  final String name;
  final int power;
  final int san;
  final ObaRole role;
  final DateTime joinedAt;

  /// Önsöz'ü bitirmeyen üye sıralamada ve boy toplamlarında sayılmaz.
  final bool prologueDone;
}

/// Başvuru ya da davet.
@immutable
class ObaRequest {
  const ObaRequest({
    required this.id,
    required this.obaId,
    required this.obaName,
    required this.playerId,
    required this.playerName,
    required this.power,
    required this.isInvite,
  });

  final int id;
  final int obaId;
  final String obaName;
  final String playerId;
  final String playerName;
  final int power;

  /// true: davet (oba → oyuncu); false: başvuru (oyuncu → oba).
  final bool isInvite;
}

/// Oba pazarında bir teklif: satıcı [giveQty] tane [give] verir, karşılığında
/// [wantQty] tane [want] ister.
@immutable
class ObaOffer {
  const ObaOffer({
    required this.id,
    required this.sellerId,
    required this.sellerName,
    required this.give,
    required this.giveQty,
    required this.want,
    required this.wantQty,
    required this.at,
  });

  final int id;
  final String sellerId;
  final String sellerName;
  final TradeItem give;
  final int giveQty;
  final TradeItem want;
  final int wantQty;
  final DateTime at;
}

/// Kalemi sunucudaki (tür, kimlik) ikilisine çevirir.
(String, String) tradeItemKey(TradeItem i) => switch (i.kind) {
  TradeKind.akce => ('akce', ''),
  TradeKind.ore => ('ore', i.element!.name),
  TradeKind.shard => ('shard', i.heroId!),
  // Kristal ve sandık oyuncular arası takasa girmez; sunucu reddeder.
  TradeKind.crystal => ('kristal', ''),
  TradeKind.chest => ('sandik', ''),
};

TradeItem? tradeItemFromKey(String? kind, String? id) {
  switch (kind) {
    case 'akce':
      return const TradeItem.akce();
    case 'ore':
      for (final e in HeroElement.values) {
        if (e.name == id) return TradeItem.ore(e);
      }
      return null;
    case 'shard':
      return id == null || id.isEmpty ? null : TradeItem.shard(id);
  }
  return null;
}

@immutable
class ObaState {
  const ObaState({
    this.loaded = false,
    this.oba,
    this.myRole,
    this.members = const [],
    this.applications = const [],
    this.sentInvites = const [],
    this.invites = const [],
    this.myApplications = const [],
    this.offers = const [],
  });

  /// Sunucudan en az bir kez okundu mu.
  final bool loaded;

  /// Oyuncunun obası (null: obasız).
  final Oba? oba;
  final ObaRole? myRole;
  final List<ObaMember> members;

  /// Obaya gelen başvurular (yalnız lider/yardımcı görür).
  final List<ObaRequest> applications;

  /// Obanın gönderdiği, bekleyen davetler (lider/yardımcı).
  final List<ObaRequest> sentInvites;

  /// Oyuncuya gelen davetler (obasızken).
  final List<ObaRequest> invites;

  /// Oyuncunun bekleyen başvuruları (obasızken).
  final List<ObaRequest> myApplications;

  /// Obadaki açık teklifler.
  final List<ObaOffer> offers;

  /// Boy Gücü: üyelerin savaş gücü toplamı.
  int get power => _ranked.fold(0, (a, m) => a + m.power);

  Iterable<ObaMember> get _ranked => members.where((m) => m.prologueDone);

  /// Boy Şanı: üyelerin başlangıç Şan'ının üstünde kazandıklarının toplamı
  /// (sunucudaki boy_ranking ile aynı kural, game/ranking.ts).
  int get san => _ranked.fold(
    0,
    (a, m) => a + (m.san > ObaMember.baseSan ? m.san - ObaMember.baseSan : 0),
  );

  bool get isStaff => myRole?.staff ?? false;
}

String _noConnection() => tx('Bağlantı kurulamadı.', 'Could not connect.');

/// Oba işlemlerinin hata metni (null: başarılı).
String obaErrorText(Object e) {
  final code = e is String
      ? e
      : e is PostgrestException
      ? e.code
      : null;
  return switch (code) {
    'OB001' => tx('Zaten bir boydasın.', 'You are already in a clan.'),
    'OB002' => tx('Bu boyda değilsin.', 'You are not in this clan.'),
    'OB003' => tx('Buna yetkin yok.', 'You do not have permission.'),
    'OB004' => tx(
      'Bu adda bir boy var, başka bir ad seç.',
      'A clan with this name exists. Pick another name.',
    ),
    'OB005' => tx(
      'Boy dolu (${ObaService.maxMembers} kişi).',
      'The clan is full (${ObaService.maxMembers} members).',
    ),
    'OB006' => tx('Bu boy artık yok.', 'This clan no longer exists.'),
    'OB007' => tx('Yetmiyor.', 'Not enough.'),
    'OB008' => tx('Geçersiz değer.', 'Invalid value.'),
    'OB009' => tx('Sınıra ulaştın.', 'You reached the limit.'),
    'OB010' => tx('Bu artık geçerli değil.', 'This is no longer valid.'),
    'OB011' => tx(
      'Savaş gücün bu boya yetmiyor.',
      'Your war power is too low for this clan.',
    ),
    'OB012' => tx(
      'Bu boya yalnız davetle girilir.',
      'This clan is invite only.',
    ),
    'OB013' => tx('Biraz yavaş yaz.', 'Slow down a little.'),
    'OB014' => tx('Günlük sınıra ulaştın.', 'You reached the daily limit.'),
    'OB015' => tx(
      'Bu kısa ad alınmış, başka bir kısa ad seç.',
      'This tag is taken. Pick another tag.',
    ),
    'OB016' => prologueLockText(),
    'OB017' => tx(
      "Bu oyuncu henüz Önsöz'ü bitirmedi.",
      'This player has not finished the Prologue yet.',
    ),
    _ => _noConnection(),
  };
}

/// Obalar (Murat 20 Ara): kur, katıl/başvur, davet, roller, atma, oba
/// sohbeti, oba pazarı teklifleri ve oba postası. Kurallar sunucuda
/// (game işlevi, supabase/functions/game/social.ts); burası çağırır ve
/// Realtime ile durumu canlı tutar.
class ObaService {
  ObaService._();

  static const maxMembers = 30;
  static const maxDeputies = 4;
  static const maxOffers = 5;
  static const createCost = 1000;
  static const chatMaxLength = 300;

  static final state = ValueNotifier<ObaState>(const ObaState());

  /// Oba sohbeti (eskiden yeniye). Sistem satırlarının oyuncusu boş.
  static final chat = ValueNotifier<List<ChatMessage>>(const []);

  static SupabaseClient? _db;
  static String? _me;
  static RealtimeChannel? _mine;
  static RealtimeChannel? _obaLive;
  static int? _liveOba;
  static Timer? _debounce;

  static String? get myId => _me;

  static void start(SupabaseClient db, String? playerId) {
    if (playerId == null || _mine != null) return;
    _db = db;
    _me = playerId;
    void changed() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 250), refresh);
    }

    _mine = db
        .channel('oba-me:$playerId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'oba_members',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'player_id',
            value: playerId,
          ),
          callback: (_) => changed(),
        )
        // Silme olayları süzülemez: yalnız birincil anahtar gelir.
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'oba_members',
          callback: (p) {
            if (p.oldRecord['player_id'] == playerId) changed();
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'oba_requests',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'player_id',
            value: playerId,
          ),
          callback: (_) => changed(),
        )
        .subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            unawaited(refresh());
          }
        });
  }

  /// Obanın kendi kanalı: ayar/üye/başvuru değişince (rev), teklifler ve
  /// sohbet.
  static void _listenOba(int? obaId) {
    if (obaId == _liveOba) return;
    _obaLive?.unsubscribe();
    _obaLive = null;
    _liveOba = obaId;
    chat.value = const [];
    final db = _db;
    if (db == null || obaId == null) return;
    PostgresChangeFilter by(String column) => PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: column,
      value: obaId,
    );
    _obaLive = db
        .channel('oba:$obaId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'obalar',
          filter: by('id'),
          callback: (_) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 250), refresh);
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'oba_offers',
          filter: by('oba_id'),
          callback: (_) => unawaited(refreshOffers()),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'oba_messages',
          filter: by('oba_id'),
          callback: (p) => _addChat(p.newRecord),
        )
        .subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            unawaited(refreshChat());
            unawaited(refreshOffers());
          }
        });
  }

  static Future<Map<String, (String, int, int, bool)>> _profiles(
    SupabaseClient db,
    Iterable<String> ids,
  ) async {
    final list = ids.toSet().toList();
    if (list.isEmpty) return const {};
    final rows = await db
        .from('profiles')
        .select('id, display_name, war_power, san, prologue_done')
        .inFilter('id', list);
    return {
      for (final r in rows)
        r['id'] as String: (
          (r['display_name'] as String?) ?? '?',
          (r['war_power'] as num?)?.toInt() ?? 0,
          (r['san'] as num?)?.toInt() ?? ObaMember.baseSan,
          r['prologue_done'] == true,
        ),
    };
  }

  /// Oyuncunun obasını, üyeleri, başvuru/davetleri yeniden çeker.
  static Future<void> refresh() async {
    final db = _db;
    final me = _me;
    if (db == null || me == null) return;
    try {
      final mine = await db
          .from('oba_members')
          .select('oba_id, role')
          .eq('player_id', me)
          .maybeSingle();
      if (mine == null) {
        // Obasız: gelen davetler ve kendi başvuruları.
        final reqs = await db
            .from('oba_requests')
            .select('id, oba_id, kind, obalar(name)')
            .eq('player_id', me)
            .eq('status', 'bekliyor')
            .order('created_at', ascending: false);
        ObaRequest req(Map<String, dynamic> r) => ObaRequest(
          id: (r['id'] as num).toInt(),
          obaId: (r['oba_id'] as num).toInt(),
          obaName: ((r['obalar'] as Map?)?['name'] as String?) ?? '?',
          playerId: me,
          playerName: '',
          power: 0,
          isInvite: r['kind'] == 'davet',
        );
        _listenOba(null);
        ChatService.setTag(me, '');
        state.value = ObaState(
          loaded: true,
          invites: [
            for (final r in reqs)
              if (r['kind'] == 'davet') req(r),
          ],
          myApplications: [
            for (final r in reqs)
              if (r['kind'] == 'basvuru') req(r),
          ],
        );
        return;
      }
      final obaId = (mine['oba_id'] as num).toInt();
      final role = ObaRole.fromDb(mine['role'] as String?);
      final obaRow = await db
          .from('obalar')
          .select(Oba.columns)
          .eq('id', obaId)
          .maybeSingle();
      if (obaRow == null) return;
      final oba = Oba.fromRow(obaRow);
      final memberRows = await db
          .from('oba_members')
          .select('player_id, role, joined_at')
          .eq('oba_id', obaId);
      List<Map<String, dynamic>> reqRows = const [];
      if (role.staff) {
        reqRows = await db
            .from('oba_requests')
            .select('id, player_id, kind')
            .eq('oba_id', obaId)
            .eq('status', 'bekliyor')
            .order('created_at', ascending: true);
      }
      final names = await _profiles(db, [
        for (final r in memberRows) r['player_id'] as String,
        for (final r in reqRows) r['player_id'] as String,
      ]);
      final members =
          [
            for (final r in memberRows)
              ObaMember(
                playerId: r['player_id'] as String,
                name: names[r['player_id']]?.$1 ?? '?',
                power: names[r['player_id']]?.$2 ?? 0,
                san: names[r['player_id']]?.$3 ?? ObaMember.baseSan,
                role: ObaRole.fromDb(r['role'] as String?),
                joinedAt: DateTime.parse(r['joined_at'] as String).toLocal(),
                prologueDone: names[r['player_id']]?.$4 ?? false,
              ),
          ]..sort((a, b) {
            final r = a.role.index - b.role.index;
            return r != 0 ? r : b.power.compareTo(a.power);
          });
      ObaRequest req(Map<String, dynamic> r) => ObaRequest(
        id: (r['id'] as num).toInt(),
        obaId: obaId,
        obaName: oba.name,
        playerId: r['player_id'] as String,
        playerName: names[r['player_id']]?.$1 ?? '?',
        power: names[r['player_id']]?.$2 ?? 0,
        isInvite: r['kind'] == 'davet',
      );
      final prev = state.value;
      state.value = ObaState(
        loaded: true,
        oba: oba,
        myRole: role,
        members: members,
        applications: [
          for (final r in reqRows)
            if (r['kind'] == 'basvuru') req(r),
        ],
        sentInvites: [
          for (final r in reqRows)
            if (r['kind'] == 'davet') req(r),
        ],
        offers: prev.oba?.id == obaId ? prev.offers : const [],
      );
      _listenOba(obaId);
      // Kendi kısa adım: boy kurunca/değişince genel sohbette hemen görünsün.
      // Boydaşların kısa adı da aynı.
      for (final m in members) {
        ChatService.setTag(m.playerId, oba.tag);
      }
      ChatService.setTag(me, oba.tag);
    } catch (e) {
      debugPrint('Oba: okunamadı: $e');
      if (!state.value.loaded) state.value = const ObaState(loaded: true);
    }
  }

  static Future<void> refreshOffers() async {
    final db = _db;
    final obaId = state.value.oba?.id;
    if (db == null || obaId == null) return;
    try {
      final rows = await db
          .from('oba_offers')
          .select(
            'id, seller_id, give_kind, give_id, give_qty, want_kind, '
            'want_id, want_qty, created_at',
          )
          .eq('oba_id', obaId)
          .eq('status', 'acik')
          .order('created_at', ascending: false)
          .limit(200);
      final names = {for (final m in state.value.members) m.playerId: m.name};
      final offers = <ObaOffer>[];
      for (final r in rows) {
        final give = tradeItemFromKey(
          r['give_kind'] as String?,
          r['give_id'] as String?,
        );
        final want = tradeItemFromKey(
          r['want_kind'] as String?,
          r['want_id'] as String?,
        );
        if (give == null || want == null) continue;
        offers.add(
          ObaOffer(
            id: (r['id'] as num).toInt(),
            sellerId: r['seller_id'] as String,
            sellerName: names[r['seller_id']] ?? '?',
            give: give,
            giveQty: (r['give_qty'] as num).toInt(),
            want: want,
            wantQty: (r['want_qty'] as num).toInt(),
            at: DateTime.parse(r['created_at'] as String).toLocal(),
          ),
        );
      }
      final s = state.value;
      if (s.oba?.id != obaId) return;
      state.value = ObaState(
        loaded: true,
        oba: s.oba,
        myRole: s.myRole,
        members: s.members,
        applications: s.applications,
        sentInvites: s.sentInvites,
        offers: offers,
      );
    } catch (e) {
      debugPrint('Oba: teklifler okunamadı: $e');
    }
  }

  // ---------------------------------------------------------------- sohbet

  static ChatMessage _chatRow(Map<String, dynamic> r) => ChatMessage(
    id: (r['id'] as num).toInt(),
    playerId: r['kind'] == 'sistem' ? '' : (r['player_id'] as String? ?? ''),
    name: (r['sender_name'] as String?) ?? '',
    body: r['body'] as String,
    at: DateTime.parse(r['created_at'] as String).toLocal(),
  );

  static void _addChat(Map<String, dynamic> r) {
    final m = _chatRow(r);
    if (chat.value.any((x) => x.id == m.id)) return;
    final list = [...chat.value, m];
    chat.value = list.length > 100 ? list.sublist(list.length - 100) : list;
  }

  static Future<void> refreshChat() async {
    final db = _db;
    final obaId = state.value.oba?.id;
    if (db == null || obaId == null) return;
    try {
      final rows = await db
          .from('oba_messages')
          .select('id, player_id, sender_name, kind, body, created_at')
          .eq('oba_id', obaId)
          .order('id', ascending: false)
          .limit(100);
      chat.value = [for (final r in rows.reversed) _chatRow(r)];
    } catch (e) {
      debugPrint('Oba: sohbet okunamadı: $e');
    }
  }

  static Future<ChatSendResult> sendChat(String text) async {
    final db = _db;
    final me = _me;
    final obaId = state.value.oba?.id;
    final body = text.trim();
    if (body.isEmpty) return ChatSendResult.empty;
    if (db == null || me == null || obaId == null) {
      return ChatSendResult.offline;
    }
    try {
      final row = await db
          .from('oba_messages')
          .insert({
            'oba_id': obaId,
            'player_id': me,
            'body': body.length > chatMaxLength
                ? body.substring(0, chatMaxLength)
                : body,
          })
          .select('id')
          .single();
      PushService.chatSent(
        'boy',
        (row['id'] as num).toInt(),
        every: const Duration(minutes: 2),
      );
      return ChatSendResult.ok;
    } on PostgrestException catch (e) {
      if (e.code == 'OB013') return ChatSendResult.tooFast;
      if (e.code == 'ST001') return ChatSendResult.locked;
      if (e.code == 'MU001') return ChatService.muted(e);
      return ChatSendResult.failed;
    } catch (_) {
      return ChatSendResult.failed;
    }
  }

  // --------------------------------------------------------------- işlemler

  /// game işlevindeki oba işlemi; hata metni ya da null.
  static Future<String?> _call(
    String action, [
    Map<String, Object?> args = const {},
  ]) async {
    if (_db == null) return _noConnection();
    final r = await GameServer.instance.call(action, args);
    if (!r.ok) {
      debugPrint('Oba: $action: ${r.error}');
      return obaErrorText(r.error!);
    }
    // Kurma bedeli ve geri dönen teklifler envanteri değiştirir.
    unawaited(InventorySync.instance.pull());
    await refresh();
    return null;
  }

  /// Oba arama: ada göre (boşsa en kalabalık obalar).
  static Future<List<Oba>> search(String query) async {
    final db = _db;
    if (db == null) return const [];
    final q = query.trim();
    try {
      var f = db.from('obalar').select(Oba.columns);
      if (q.isNotEmpty) {
        final safe = q.replaceAllMapped(RegExp(r'[\\%_]'), (m) => '\\${m[0]}');
        f = f.ilike('name', '%$safe%');
      }
      final rows = await f
          .order('member_count', ascending: false)
          .order('created_at', ascending: true)
          .limit(30);
      return [for (final r in rows) Oba.fromRow(r)];
    } catch (e) {
      debugPrint('Oba: arama başarısız: $e');
      return const [];
    }
  }

  /// Bir obanın üyeleri (başka oba önizlemesi için).
  static Future<List<ObaMember>> membersOf(int obaId) async {
    final db = _db;
    if (db == null) return const [];
    try {
      final rows = await db
          .from('oba_members')
          .select('player_id, role, joined_at')
          .eq('oba_id', obaId);
      final names = await _profiles(db, [
        for (final r in rows) r['player_id'] as String,
      ]);
      return [
        for (final r in rows)
          ObaMember(
            playerId: r['player_id'] as String,
            name: names[r['player_id']]?.$1 ?? '?',
            power: names[r['player_id']]?.$2 ?? 0,
            san: names[r['player_id']]?.$3 ?? ObaMember.baseSan,
            role: ObaRole.fromDb(r['role'] as String?),
            joinedAt: DateTime.parse(r['joined_at'] as String).toLocal(),
            prologueDone: names[r['player_id']]?.$4 ?? false,
          ),
      ]..sort((a, b) {
        final r = a.role.index - b.role.index;
        return r != 0 ? r : b.power.compareTo(a.power);
      });
    } catch (_) {
      return const [];
    }
  }

  /// Bir oyuncunun obasının adı (profil için; obasızsa null).
  static Future<(int, String)?> obaOfPlayer(String playerId) async {
    final db = _db;
    if (db == null) return null;
    try {
      final r = await db
          .from('oba_members')
          .select('oba_id, obalar(name)')
          .eq('player_id', playerId)
          .maybeSingle();
      if (r == null) return null;
      return (
        (r['oba_id'] as num).toInt(),
        ((r['obalar'] as Map?)?['name'] as String?) ?? '?',
      );
    } catch (_) {
      return null;
    }
  }

  /// Kurar (akçe sunucu envanterinden düşer).
  static Future<String?> create({
    required String name,
    required String tag,
    required String motto,
    required ObaJoinMode mode,
    required String banner,
    int minPower = 0,
  }) async {
    if (_db == null) return _noConnection();
    final r = await GameServer.instance.call('oba_create', {
      'name': name.trim(),
      'tag': normalizeObaTag(tag),
      'motto': motto.trim(),
      'join_mode': mode.db,
      'banner': banner,
      'min_power': minPower,
    });
    if (!r.ok) {
      debugPrint('Oba: kurulamadı: ${r.error}');
      if (r.error == 'OB007') {
        return tx(
          'Boy kurmak için $createCost akçe gerekir.',
          'Founding a clan costs $createCost akçe.',
        );
      }
      return obaErrorText(r.error!);
    }
    unawaited(InventorySync.instance.pull());
    await refresh();
    return null;
  }

  /// Katıl/başvur. Dönüş: (hata, katıldı mı).
  static Future<(String?, bool)> join(int obaId) async {
    if (_db == null) return (_noConnection(), false);
    final r = await GameServer.instance.call('oba_join', {'oba': obaId});
    if (!r.ok) return (obaErrorText(r.error!), false);
    await refresh();
    return (null, r.result['status'] == 'katildi');
  }

  static Future<String?> answer(ObaRequest r, bool accept) =>
      _call('oba_answer', {'request': r.id, 'accept': accept});

  static Future<String?> invite(String playerId) =>
      _call('oba_invite', {'player': playerId});

  static Future<String?> leave() async {
    // Açık teklifler sunucuda geri döner; envanteri yenile.
    return _call('oba_leave');
  }

  static Future<String?> kick(String playerId) =>
      _call('oba_kick', {'player': playerId});

  static Future<String?> setRole(String playerId, ObaRole role) =>
      _call('oba_set_role', {'player': playerId, 'role': role.db});

  static Future<String?> disband() async {
    return _call('oba_disband');
  }

  static Future<String?> update({
    String? name,
    String? tag,
    String? motto,
    ObaJoinMode? mode,
    String? banner,
    int? minPower,
  }) => _call('oba_update', {
    'name': name?.trim(),
    'tag': tag == null ? null : normalizeObaTag(tag),
    'motto': motto,
    'join_mode': mode?.db,
    'banner': banner,
    'min_power': minPower,
  });

  static Future<String?> sendMail(String title, String body) =>
      _call('oba_send_mail', {'title': title.trim(), 'body': body.trim()});

  // ------------------------------------------------------------------ takas

  static Future<String?> _trade(
    String action,
    Map<String, Object?> args,
  ) async {
    if (_db == null) return _noConnection();
    // Envanter değişikliği game cevabında değil, Realtime ile gelir; yine de
    // hemen yeniden okunur.
    final r = await GameServer.instance.call(action, args);
    unawaited(InventorySync.instance.pull());
    if (!r.ok) {
      debugPrint('Oba: $action: ${r.error}');
      return obaErrorText(r.error!);
    }
    await refreshOffers();
    return null;
  }

  static Future<String?> createOffer(
    TradeItem give,
    int giveQty,
    TradeItem want,
    int wantQty,
  ) {
    final (gk, gi) = tradeItemKey(give);
    final (wk, wi) = tradeItemKey(want);
    return _trade('oba_offer_create', {
      'give_kind': gk,
      'give_id': gi,
      'give_qty': giveQty,
      'want_kind': wk,
      'want_id': wi,
      'want_qty': wantQty,
    });
  }

  static Future<String?> cancelOffer(ObaOffer o) =>
      _trade('oba_offer_cancel', {'offer': o.id});

  static Future<String?> buyOffer(ObaOffer o) =>
      _trade('oba_offer_buy', {'offer': o.id});

  /// Testler için.
  @visibleForTesting
  static void debugSet(ObaState s, {String? me, List<ChatMessage>? messages}) {
    _me = me ?? _me;
    state.value = s;
    if (messages != null) chat.value = messages;
  }
}

/// Kısa adın kuralı (sunucuyla aynı): 2-4 harf ya da rakam.
final obaTagPattern = RegExp(r'^[A-ZÇĞİÖŞÜ0-9]{2,4}$');

/// Kısa adı Türkçe kurala göre büyük harfe çevirir (i → İ, ı → I).
String normalizeObaTag(String s) =>
    s.trim().replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

/// Kısa ad geçerli mi.
bool isValidObaTag(String s) => obaTagPattern.hasMatch(normalizeObaTag(s));
