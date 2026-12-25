import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../heroes/hero_catalog.dart';
import '../oba/oba_service.dart';
import '../server/game_server.dart';

/// Sıralamadaki bir oyuncu.
class RankEntry {
  const RankEntry({
    required this.rank,
    required this.id,
    required this.name,
    required this.power,
    this.san = 1000,
  });

  final int rank;
  final String id;
  final String name;
  final int power;

  /// Arena puanı (Murat 19 Ara): meydan okumalarla değişir.
  final int san;
}

/// Sıralamanın ölçüsü: savaş gücü ya da Şan.
enum RankBy { power, san }

/// Kimler sıralanıyor (Murat 23 Ara): bütün oyuncular, boylar arası ya da
/// oyuncunun kendi boyunun üyeleri.
enum RankScope { players, clans, myClan }

/// Boy sıralamasındaki bir boy. [san] Boy Şanı'dır (üyelerin 1000'in üstünde
/// kazandıklarının toplamı).
class ClanRankEntry {
  const ClanRankEntry({
    required this.rank,
    required this.oba,
    required this.power,
    required this.san,
  });

  factory ClanRankEntry.fromJson(Map<String, dynamic> r) => ClanRankEntry(
    rank: (r['rank'] as num).toInt(),
    oba: Oba.fromRow(r),
    power: (r['power'] as num).toInt(),
    san: (r['san'] as num).toInt(),
  );

  final int rank;
  final Oba oba;
  final int power;
  final int san;
}

/// Boylar arası sıralamanın verisi.
class ClanRankingData {
  const ClanRankingData({
    required this.top,
    required this.mine,
    required this.available,
    this.by = RankBy.power,
  });

  final RankBy by;
  final List<ClanRankEntry> top;

  /// Oyuncunun boyu (ilk sayfada olmasa da; boyu yoksa null).
  final ClanRankEntry? mine;
  final bool available;
}

/// Sıralama ekranının verisi. [available] false ise sunucuda savaş gücü
/// sütunu yok (ya da bağlantı yok): yalnız oyuncunun kendisi gösterilir.
class RankingData {
  const RankingData({
    required this.top,
    required this.me,
    required this.available,
    this.by = RankBy.power,
  });

  final RankBy by;
  final List<RankEntry> top;

  /// Oyuncunun kendi satırı (ilk sayfada olmasa da gösterilir).
  final RankEntry? me;
  final bool available;
}

/// Genel güç sıralaması (Murat 19 Ara): oyundaki tüm oyuncular savaş
/// gücüne göre. Gücü sunucu hesaplar ve her eylemde `profiles.war_power`a
/// yazar (Murat 20 Ara: hesaplar sunucuda); herkes okur.
class PowerRanking {
  PowerRanking._();

  /// İlk sayfada gösterilen oyuncu sayısı.
  static const pageSize = 100;

  static SupabaseClient? _db;
  static String? _playerId;

  /// Ana sayfa açılınca çağrılır: sıralama sorguları bu bağlantıyı kullanır.
  static void startSync(SupabaseClient db, String? playerId) {
    if (playerId == null) return;
    _db = db;
    _playerId = playerId;
  }

  /// Gücü sunucu yazar; geriye uyum için boş.
  static Future<void> pushNow() async {}

  /// Sunucudaki profil değişikliklerini dinler (Supabase Realtime): herhangi
  /// bir oyuncunun gücü ya da adı değişince [onChange] çağrılır. Dönen kanal
  /// ekran kapanınca [unwatch] ile kapatılmalı.
  static RealtimeChannel? watch(VoidCallback onChange) {
    final db = _db;
    if (db == null) return null;
    return db
        .channel('ranking')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'profiles',
          callback: (_) => onChange(),
        )
        // Boy ayarı ya da üyeleri değişince (rev artar) boy sıralaması da
        // değişir.
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'obalar',
          callback: (_) => onChange(),
        )
        .subscribe();
  }

  static Future<void> unwatch(RealtimeChannel? channel) async {
    final db = _db;
    if (db == null || channel == null) return;
    await db.removeChannel(channel);
  }

  /// Boylar arası sıralama; toplamları sunucu hesaplar (game/ranking.ts).
  static Future<ClanRankingData> fetchClans({RankBy by = RankBy.power}) async {
    ClanRankingData none() =>
        ClanRankingData(top: const [], mine: null, available: false, by: by);
    if (_db == null) return none();
    final r = await GameServer.instance.call('boy_ranking', {'by': by.name});
    if (!r.ok) return none();
    try {
      final mine = r.result['mine'];
      return ClanRankingData(
        top: [
          for (final e in r.result['top'] as List)
            ClanRankEntry.fromJson(Map<String, dynamic>.from(e as Map)),
        ],
        mine: mine == null
            ? null
            : ClanRankEntry.fromJson(Map<String, dynamic>.from(mine as Map)),
        available: true,
        by: by,
      );
    } catch (e) {
      debugPrint('Boy sıralaması okunamadı: $e');
      return none();
    }
  }

  /// Boy içi sıralama: [obaId] boyunun üyeleri.
  static Future<RankingData> fetchClanMembers(
    int obaId, {
    RankBy by = RankBy.power,
  }) async =>
      rankMembers(await ObaService.membersOf(obaId), myId: _playerId, by: by);

  /// Üyeleri [by] ölçüsüne göre sıralar; eşitlikte öteki ölçü, sonra eski üye
  /// öndedir.
  static RankingData rankMembers(
    List<ObaMember> members, {
    required String? myId,
    RankBy by = RankBy.power,
  }) {
    // Önsöz'ü bitirmeyen üye sıralanmaz (Murat 25 Ara).
    final sorted = members.where((m) => m.prologueDone).toList()
      ..sort((a, b) {
        final power = b.power.compareTo(a.power);
        final san = b.san.compareTo(a.san);
        final (first, second) = by == RankBy.san ? (san, power) : (power, san);
        if (first != 0) return first;
        return second != 0 ? second : a.joinedAt.compareTo(b.joinedAt);
      });
    final top = [
      for (final (i, m) in sorted.indexed)
        RankEntry(
          rank: i + 1,
          id: m.playerId,
          name: m.name,
          power: m.power,
          san: m.san,
        ),
    ];
    return RankingData(
      top: top,
      me: top.where((e) => e.id == myId).firstOrNull,
      available: top.isNotEmpty,
      by: by,
    );
  }

  /// İlk [pageSize] oyuncu + oyuncunun kendi sırası.
  static Future<RankingData> fetch({
    required String myName,
    RankBy by = RankBy.power,
  }) async {
    final db = _db, id = _playerId;
    final myPower = accountWarPower();
    RankingData local() => RankingData(
      top: const [],
      me: RankEntry(rank: 0, id: id ?? '', name: myName, power: myPower),
      available: false,
      by: by,
    );
    if (db == null || id == null) return local();
    await pushNow();
    final column = by == RankBy.san ? 'san' : 'war_power';
    try {
      final rows = await db
          .from('profiles')
          .select('id, display_name, war_power, san')
          // Önsöz'ü bitirmeyen oyuncu sıralamada görünmez (Murat 25 Ara).
          .eq('prologue_done', true)
          .order(column, ascending: false)
          .order('created_at', ascending: true)
          .limit(pageSize);
      RankEntry entry(int rank, Map<String, dynamic> r) => RankEntry(
        rank: rank,
        id: r['id'] as String,
        name: r['display_name'] as String,
        power: (r['war_power'] as num?)?.toInt() ?? 0,
        san: (r['san'] as num?)?.toInt() ?? 1000,
      );
      final top = <RankEntry>[
        for (final (i, r) in rows.indexed) entry(i + 1, r),
      ];
      var me = top.where((e) => e.id == id).firstOrNull;
      if (me == null) {
        // İlk sayfada değil: kendinden üstte olan oyuncu sayısı + 1.
        final mine = await db
            .from('profiles')
            .select('id, display_name, war_power, san')
            .eq('id', id)
            .single();
        final value = by == RankBy.san
            ? (mine['san'] as num?)?.toInt() ?? 1000
            : myPower;
        final above = await db
            .from('profiles')
            .select('id')
            .eq('prologue_done', true)
            .gt(column, value)
            .count(CountOption.exact);
        final e = entry(above.count + 1, mine);
        me = RankEntry(
          rank: e.rank,
          id: id,
          name: myName,
          power: myPower,
          san: e.san,
        );
      }
      return RankingData(top: top, me: me, available: true, by: by);
    } on PostgrestException catch (e) {
      debugPrint('Sıralama okunamadı: ${e.message}');
      return local();
    } catch (e) {
      debugPrint('Sıralama okunamadı: $e');
      return local();
    }
  }
}
