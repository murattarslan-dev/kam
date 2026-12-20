import 'package:flutter/foundation.dart';
import 'package:kam_core/kam_core.dart' show OfferTier, TourRules;
import 'package:kam_engine/kam_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../pvp/pvp_service.dart';
import '../server/battle_room.dart';
import '../l10n/tx.dart';
import '../server/game_server.dart';

/// Etkinlikler (Murat 20 Ara). Turnuva bir şablon: her turnuvanın adı,
/// afişi, takvimi, ödülü ve kuralları sunucudaki satırın config'inde.
class KamEvent {
  const KamEvent({
    required this.id,
    required this.kind,
    required this.startsAt,
    required this.endsAt,
    this.rules = const TourRules(),
    this.name,
    this.leagueEnds,
    this.legs = const {},
    this.windowMin = 60,
    this.copyAfterMin = 10,
  });

  final String id;
  final String kind;
  final DateTime startsAt;
  final DateTime endsAt;

  /// Turnuvanın kuralları (bilet, can anahtarı, kısıtlar, puanlar).
  final TourRules rules;

  /// Sunucudaki ad (tr/en); yoksa kimlikten.
  final Map<String, String>? name;

  int get tickets => rules.tickets;

  /// Lig bitişi (sonrası rövanşlı eleme); null ise final yok.
  final DateTime? leagueEnds;

  /// Final maçlarının açılışı: "tur-ayak" → zaman (1 çeyrek, 2 yarı, 3 final).
  final Map<String, DateTime> legs;
  final int windowMin;
  final int copyAfterMin;

  bool get hasFinal => leagueEnds != null && legs.isNotEmpty;
  bool get leagueOpen =>
      started && DateTime.now().isBefore(leagueEnds ?? endsAt);

  DateTime? legOpens(int round, int leg) => legs['$round-$leg'];
  DateTime? legCloses(int round, int leg) =>
      legOpens(round, leg)?.add(Duration(minutes: windowMin));

  bool get started => DateTime.now().isAfter(startsAt);
  bool get ended => DateTime.now().isAfter(endsAt);
  bool get active => started && !ended;

  static KamEvent fromRow(Map<String, dynamic> r) {
    final c = Map<String, dynamic>.from(r['config'] as Map? ?? const {});
    int n(String k, int d) => (c[k] as num?)?.toInt() ?? d;
    return KamEvent(
      id: r['id'] as String,
      kind: r['kind'] as String,
      startsAt: DateTime.parse(r['starts_at'] as String).toLocal(),
      endsAt: DateTime.parse(r['ends_at'] as String).toLocal(),
      rules: TourRules.fromJson(c.cast<String, Object?>()),
      name: c['name'] is Map
          ? {
              for (final e in (c['name'] as Map).entries)
                '${e.key}': '${e.value}',
            }
          : null,
      leagueEnds: c['league_ends'] is String
          ? DateTime.parse(c['league_ends'] as String).toLocal()
          : null,
      legs: {
        for (final e in (c['legs'] as Map? ?? const {}).entries)
          '${e.key}': DateTime.parse('${e.value}').toLocal(),
      },
      windowMin: n('window_min', 60),
      copyAfterMin: n('copy_after_min', 10),
    );
  }
}

/// Oyuncunun turnuva kaydı (sıralama satırı da bu).
class TournamentEntry {
  const TournamentEntry({
    required this.playerId,
    required this.name,
    required this.points,
    this.rank = 0,
    this.wins = 0,
    this.losses = 0,
    this.streak = 0,
    this.ticketsUsed = 0,
  });

  final String playerId;
  final String name;
  final int points;
  final int rank;
  final int wins;
  final int losses;
  final int streak;

  /// Bugün (Türkiye günü) kullanılan bilet.
  final int ticketsUsed;
}

/// Açılan turnuva savaşı.
class TournamentMatch {
  const TournamentMatch({
    required this.id,
    required this.seed,
    this.opponentId,
    this.opponentName,
    this.opponentPoints,
    this.team,
    required this.ticketsLeft,
  });

  final String id;
  final int seed;

  /// null: rakip yok, oyuncu kendi takımının yansımasıyla (Ayna Bekçisi)
  /// savaşır.
  final String? opponentId;
  final String? opponentName;
  final int? opponentPoints;
  final SideSetup? team;
  final int ticketsLeft;
}

/// Final ağacında bir maç (ayak).
class BracketLeg {
  const BracketLeg({
    required this.round,
    required this.slot,
    required this.leg,
    required this.ready,
    this.playerA,
    this.playerB,
    this.seedA,
    this.seedB,
    this.winner,
    this.decidedBy,
    this.battleId,
    this.copyMatch,
    this.battle,
  });

  final int round;
  final int slot;
  final int leg;
  final bool ready;
  final String? playerA;
  final String? playerB;
  final int? seedA;
  final int? seedB;
  final String? winner;

  /// canli | kopya | berabere | bay
  final String? decidedBy;
  final String? battleId;
  final String? copyMatch;

  /// Maçın savaş satırı (id, status, phase, setup, winner); yoksa null.
  final Map<String, dynamic>? battle;

  bool get decided => decidedBy != null;

  String? get battleStatus => battle?['status'] as String?;
  String? get battlePhase => battle?['phase'] as String?;

  /// Botun tarafı: 'a', 'b', bot-bot için 'ab'; canlı maçta null.
  String? get bot => (battle?['setup'] as Map?)?['bot'] as String?;

  /// İzlenebilir mi: savaş sürüyor ya da bitti.
  bool get watchable =>
      battle != null && (battlePhase == 'savas' || battleStatus == 'bitti');

  BracketLeg withBattle(Map<String, dynamic>? b) => BracketLeg(
    round: round,
    slot: slot,
    leg: leg,
    ready: ready,
    playerA: playerA,
    playerB: playerB,
    seedA: seedA,
    seedB: seedB,
    winner: winner,
    decidedBy: decidedBy,
    battleId: battleId,
    copyMatch: copyMatch,
    battle: b,
  );

  static BracketLeg fromRow(Map<String, dynamic> r) => BracketLeg(
    round: (r['round'] as num).toInt(),
    slot: (r['slot'] as num).toInt(),
    leg: (r['leg'] as num).toInt(),
    ready: r['ready'] as bool? ?? false,
    playerA: r['player_a'] as String?,
    playerB: r['player_b'] as String?,
    seedA: (r['seed_a'] as num?)?.toInt(),
    seedB: (r['seed_b'] as num?)?.toInt(),
    winner: r['winner'] as String?,
    decidedBy: r['decided_by'] as String?,
    battleId: r['battle_id'] as String?,
    copyMatch: r['copy_match'] as String?,
  );
}

/// Final ağacı ve oyuncu adları.
class Bracket {
  const Bracket(this.legs, this.names);

  final List<BracketLeg> legs;
  final Map<String, String> names;

  List<BracketLeg> tie(int round, int slot) => [
    for (final l in legs)
      if (l.round == round && l.slot == slot) l,
  ]..sort((a, b) => a.leg.compareTo(b.leg));

  /// Oyuncunun penceresi açık (ya da en yakın) kararsız maçı.
  BracketLeg? nextFor(String me) {
    final mine =
        [
          for (final l in legs)
            if (l.ready && !l.decided && (l.playerA == me || l.playerB == me))
              l,
        ]..sort(
          (a, b) => a.round != b.round
              ? a.round.compareTo(b.round)
              : a.leg.compareTo(b.leg),
        );
    return mine.isEmpty ? null : mine.first;
  }

  String nameOf(String? id) => id == null ? '—' : names[id] ?? '?';
}

/// Bir biletle sunulan rakip (Murat 20 Ara 13:36): seçip kopyasına karşı
/// savaşılır; puan rakibin gücüne göre.
class TourOffer {
  const TourOffer({
    required this.id,
    required this.name,
    required this.tier,
    required this.points,
    required this.power,
    required this.win,
    required this.loss,
  });

  final String id;
  final String name;
  final OfferTier tier;
  final int points;
  final int power;

  /// Kazanınca alınacak, kaybedince gidecek puan.
  final int win;
  final int loss;

  factory TourOffer.fromJson(Map<String, dynamic> j) => TourOffer(
    id: j['id'] as String,
    name: j['name'] as String? ?? '?',
    tier: OfferTier.values.asNameMap()[j['tier']] ?? OfferTier.even,
    points: (j['points'] as num?)?.toInt() ?? 0,
    power: (j['power'] as num?)?.toInt() ?? 0,
    win: (j['win'] as num?)?.toInt() ?? 0,
    loss: (j['loss'] as num?)?.toInt() ?? 0,
  );
}

/// Bugünkü liste, kalan bilet, reklam bileti ve yenileme bedeli.
class TourOffers {
  const TourOffers({
    required this.offers,
    required this.ticketsLeft,
    required this.adLeft,
    required this.refreshCost,
  });

  final List<TourOffer> offers;
  final int ticketsLeft;
  final int adLeft;
  final int refreshCost;

  factory TourOffers.fromJson(Map<String, dynamic> j) => TourOffers(
    offers: [
      for (final o in j['offers'] as List? ?? const [])
        TourOffer.fromJson(Map<String, dynamic>.from(o as Map)),
    ],
    ticketsLeft: (j['tickets_left'] as num?)?.toInt() ?? 0,
    adLeft: (j['ad_left'] as num?)?.toInt() ?? 0,
    refreshCost: (j['refresh_cost'] as num?)?.toInt() ?? 0,
  );
}

/// Rakibin gücünün etiketi.
String offerTierLabel(OfferTier t) => switch (t) {
  OfferTier.strong => tx('Çok güçlü', 'Much stronger'),
  OfferTier.above => tx('Güçlü', 'Stronger'),
  OfferTier.even => tx('Denk', 'Even'),
  OfferTier.weak => tx('Zayıf', 'Weaker'),
};

class TournamentError implements Exception {
  const TournamentError(this.code);

  /// notStarted, ended, noEntry, noTicket, other
  final String code;

  @override
  String toString() => 'TournamentError($code)';
}

class EventService {
  EventService._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// Bitmemiş etkinlikler (en yakın biten önce); hata olursa boş.
  static Future<List<KamEvent>> fetchEvents() async {
    try {
      final rows = await _db
          .from('events')
          .select()
          .gt('ends_at', DateTime.now().toUtc().toIso8601String())
          .order('ends_at');
      return [for (final r in rows) KamEvent.fromRow(r)];
    } catch (e) {
      debugPrint('Etkinlik: liste okunamadı: $e');
      return const [];
    }
  }

  /// Türkiye günü (bilet sayacı bu günle sıfırlanır).
  static String _istanbulDay() {
    final t = DateTime.now().toUtc().add(const Duration(hours: 3));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)}';
  }

  /// Oyuncunun kaydı ve sırası; katılmadıysa null.
  static Future<TournamentEntry?> myEntry(String eventId) async {
    final me = PvpService.myId;
    if (me == null) return null;
    try {
      final r = await _db
          .from('tournament_entries')
          .select()
          .eq('event_id', eventId)
          .eq('player_id', me)
          .maybeSingle();
      if (r == null) return null;
      final points = (r['points'] as num).toInt();
      final above = await _db
          .from('tournament_entries')
          .select('player_id')
          .eq('event_id', eventId)
          .gt('points', points)
          .count(CountOption.exact);
      final day = r['ticket_day'] as String?;
      return TournamentEntry(
        playerId: me,
        name: await PvpService.nameOf(me),
        points: points,
        rank: above.count + 1,
        wins: (r['wins'] as num).toInt(),
        losses: (r['losses'] as num).toInt(),
        streak: (r['streak'] as num).toInt(),
        ticketsUsed: day == _istanbulDay()
            ? (r['tickets_used'] as num).toInt()
            : 0,
      );
    } catch (e) {
      debugPrint('Turnuva: kayıt okunamadı: $e');
      return null;
    }
  }

  /// İlk 100 (eşit puanda önce o puana ulaşan).
  static Future<List<TournamentEntry>> leaderboard(String eventId) async {
    try {
      final rows = await _db
          .from('tournament_entries')
          .select('player_id, points, wins, losses, profiles(display_name)')
          .eq('event_id', eventId)
          .order('points', ascending: false)
          .order('updated_at')
          .limit(100);
      var rank = 0;
      var shown = 0;
      int? last;
      return [
        for (final r in rows)
          () {
            final p = (r['points'] as num).toInt();
            shown++;
            if (p != last) rank = shown;
            last = p;
            return TournamentEntry(
              playerId: r['player_id'] as String,
              name: (r['profiles'] as Map?)?['display_name'] as String? ?? '?',
              points: p,
              rank: rank,
              wins: (r['wins'] as num).toInt(),
              losses: (r['losses'] as num).toInt(),
            );
          }(),
      ];
    } catch (e) {
      debugPrint('Turnuva: sıralama okunamadı: $e');
      return const [];
    }
  }

  /// Katılır ya da takımı değiştirir; kadroyu sunucu kurar (game işlevi).
  static Future<void> enter(String eventId, List<String> team) async {
    final r = await GameServer.instance.call('tour_enter', {
      'event': eventId,
      'team': team,
    });
    if (!r.ok) throw TournamentError(_gameCode(r.error!));
  }

  /// Bugünkü rakip listesi (yoksa sunucu kurar), bilet ve yenileme bedeli.
  static Future<TourOffers> offers(String eventId) =>
      _offersCall('tour_offers', eventId);

  /// Listeyi akçeyle yeniler (bedel gün içinde artar).
  static Future<TourOffers> refresh(String eventId) =>
      _offersCall('tour_refresh', eventId);

  /// Ödüllü reklamla ek bilet.
  static Future<TourOffers> adTicket(String eventId) =>
      _offersCall('tour_ad_ticket', eventId);

  static Future<TourOffers> _offersCall(String action, String eventId) async {
    final r = await GameServer.instance.call(action, {'event': eventId});
    if (!r.ok) throw TournamentError(_gameCode(r.error!));
    return TourOffers.fromJson(
      Map<String, dynamic>.from(r.result as Map? ?? const {}),
    );
  }

  /// Bilet harcar ve seçilen rakibe karşı lig maçını sunucuda açar
  /// ([opponent] null: başka katılımcı yok, Ayna Bekçisi).
  static Future<BattleRoom> start(String eventId, String? opponent) async {
    final args = {
      'kind': 'tournament',
      'event': eventId,
      if (opponent != null) 'opponent': opponent,
    };
    final r = await GameServer.instance.call('battle_start', args);
    if (!r.ok) throw TournamentError(_gameCode(r.error!));
    final room = await BattleRoom.fromReply(r, args);
    if (room == null) throw const TournamentError('other');
    return room;
  }

  /// Sunucunun yazdığı puan değişimi (yazılmadıysa null).
  static Future<int?> matchDelta(String matchId) async {
    for (var i = 0; i < 4; i++) {
      try {
        final r = await _db
            .from('tournament_matches')
            .select('status, delta')
            .eq('id', matchId)
            .maybeSingle();
        if (r != null && r['status'] != 'suruyor') {
          return (r['delta'] as num?)?.toInt();
        }
      } catch (e) {
        debugPrint('Turnuva: sonuç okunamadı: $e');
      }
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }
    return null;
  }

  static String _gameCode(String code) => switch (code) {
    'not_started' => 'notStarted',
    'ended' => 'ended',
    'no_entry' => 'noEntry',
    'no_ticket' => 'noTicket',
    'not_enough' => 'akce',
    'bad_opponent' => 'opponent',
    'team_rule' => 'teamRule',
    'entry_level' => 'entryLevel',
    'entry_power' => 'entryPower',
    'no_ad_ticket' => 'noAdTicket',
    _ => 'other',
  };

  // ----------------------------------------------------------------- final

  /// Ağacı sunucuda kurar/ilerletir, sonra okur.
  static Future<Bracket> bracket(String eventId) async {
    try {
      await _db.rpc('tournament_final_sync', params: {'p_event': eventId});
    } catch (e) {
      debugPrint('Turnuva: final eşitlenemedi: $e');
    }
    try {
      final rows = await _db
          .from('tournament_bracket')
          .select()
          .eq('event_id', eventId);
      var legs = [for (final r in rows) BracketLeg.fromRow(r)];
      final bids = [
        for (final l in legs)
          if (l.battleId != null) l.battleId!,
      ];
      if (bids.isNotEmpty) {
        final bs = await _db
            .from('battles')
            .select('id, status, phase, setup, winner, player_a, player_b')
            .inFilter('id', bids);
        final byId = {for (final b in bs) b['id'] as String: b};
        legs = [for (final l in legs) l.withBattle(byId[l.battleId])];
      }
      final ids = <String>{
        for (final l in legs) ...[
          if (l.playerA != null) l.playerA!,
          if (l.playerB != null) l.playerB!,
        ],
      };
      final names = <String, String>{};
      if (ids.isNotEmpty) {
        final ps = await _db
            .from('profiles')
            .select('id, display_name')
            .inFilter('id', ids.toList());
        for (final p in ps) {
          names[p['id'] as String] = p['display_name'] as String? ?? '?';
        }
      }
      return Bracket(legs, names);
    } catch (e) {
      debugPrint('Turnuva: final okunamadı: $e');
      return const Bracket([], {});
    }
  }

  /// Maça gir: canlı oda (battle id, evre: davet | hazirlik | savas).
  static Future<(String, String)> finalJoin(
    String eventId,
    SideSetup side,
  ) async {
    try {
      final r = Map<String, dynamic>.from(
        await _db.rpc(
              'tournament_final_join',
              params: {
                'p_event': eventId,
                'p_side': encodeSide(side),
                'p_version': wireVersion,
              },
            )
            as Map,
      );
      return (r['battle_id'] as String, r['phase'] as String? ?? 'davet');
    } on PostgrestException catch (e) {
      throw TournamentError(_code(e));
    }
  }

  /// Rakip gelmedi: rakibin takımıyla oynayan bota karşı maç (savaş satırı).
  static Future<Map<String, dynamic>> finalVsBot(
    String eventId,
    SideSetup side,
  ) async {
    try {
      return Map<String, dynamic>.from(
        await _db.rpc(
              'tournament_final_vs_bot',
              params: {
                'p_event': eventId,
                'p_side': encodeSide(side),
                'p_version': wireVersion,
              },
            )
            as Map,
      );
    } on PostgrestException catch (e) {
      throw TournamentError(_code(e));
    }
  }

  /// Bot maçının sonucunu yazar (bot-bot'ta herkes hesaplayıp yazabilir).
  static Future<void> reportBot(
    String battleId,
    Side? winner,
    int hash,
    int moves,
  ) async {
    try {
      await _db.rpc(
        'tournament_final_report',
        params: {
          'p_battle': battleId,
          'p_winner': winner?.name ?? 'draw',
          'p_hash': hash,
          'p_moves': moves,
        },
      );
    } catch (e) {
      debugPrint('Turnuva: bot maçı sonucu yazılamadı: $e');
    }
  }

  /// Savaşın tüm hamleleri (tekrar oynatma).
  static Future<List<BattleAction>> moves(String battleId) async {
    final rows = await _db
        .from('battle_moves')
        .select('move_no, move')
        .eq('battle_id', battleId)
        .order('move_no');
    return [
      for (final r in rows)
        decodeAction(Map<String, Object?>.from(r['move'] as Map)),
    ];
  }

  /// Rakip gelmedi: kopyasıyla savaş (eski yol, kullanılmıyor).
  static Future<TournamentMatch> finalCopy(String eventId) async {
    try {
      final r = Map<String, dynamic>.from(
        await _db.rpc('tournament_final_copy', params: {'p_event': eventId})
            as Map,
      );
      final t = r['team'];
      return TournamentMatch(
        id: r['match_id'] as String,
        seed: (r['seed'] as num).toInt(),
        opponentId: r['opponent_id'] as String?,
        opponentName: r['opponent_name'] as String?,
        team: t is Map
            ? decodeSide(
                Map<String, Object?>.from(t),
                heroById: PvpService.heroById,
                tozById: PvpService.tozById,
              )
            : null,
        ticketsLeft: 0,
      );
    } on PostgrestException catch (e) {
      throw TournamentError(_code(e));
    }
  }

  /// Final ağacı değişince.
  static RealtimeChannel watchBracket(String eventId, VoidCallback onChange) {
    return _db
        .channel('turnuva-final:$eventId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'tournament_bracket',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'event_id',
            value: eventId,
          ),
          callback: (_) => onChange(),
        )
        .subscribe();
  }

  /// Bir oyuncunun puanı değişince [onChange] çağrılır.
  static RealtimeChannel watch(String eventId, VoidCallback onChange) {
    return _db
        .channel('turnuva:$eventId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'tournament_entries',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'event_id',
            value: eventId,
          ),
          callback: (_) => onChange(),
        )
        .subscribe();
  }

  static Future<void> unwatch(RealtimeChannel? ch) async {
    if (ch == null) return;
    try {
      await _db.removeChannel(ch);
    } catch (_) {}
  }

  static String _code(PostgrestException e) => switch (e.code) {
    'TR003' => 'notStarted',
    'TR002' => 'ended',
    'TR004' => 'noEntry',
    'TR005' => 'noTicket',
    'TR007' => 'noMatch',
    'TR008' => 'copyStarted',
    'TR009' => 'version',
    'TR010' => 'tooEarly',
    'TR011' => 'rivalHere',
    'TR012' => 'botPlaying',
    _ => 'other',
  };
}
