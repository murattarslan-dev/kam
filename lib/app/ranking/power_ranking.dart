import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../heroes/hero_catalog.dart';
import '../heroes/hero_progress.dart';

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
/// gücüne göre. Güç telefonda hesaplanır ([accountWarPower]); oyuncu kendi
/// değerini `profiles.war_power`a yazar, herkes okur.
class PowerRanking {
  PowerRanking._();

  /// İlk sayfada gösterilen oyuncu sayısı.
  static const pageSize = 100;

  static SupabaseClient? _db;
  static String? _playerId;
  static int? _pushed;
  static Timer? _debounce;
  static bool _columnMissing = false;

  /// Ana sayfa açılınca çağrılır: güç değiştikçe anında sunucuya yazar
  /// (aynı anda gelen değişiklikler kısa bir bekleyişle tek yazıya iner). Sütun yoksa ya da bağlantı yoksa sessizce vazgeçer.
  static void startSync(SupabaseClient db, String? playerId) {
    if (playerId == null) return;
    final first = _db == null;
    _db = db;
    _playerId = playerId;
    if (!first) return;
    HeroProgress.listenable.addListener(_schedule);
    _schedule();
  }

  static void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 300),
      () => unawaited(pushNow()),
    );
  }

  /// Güncel gücü hemen yazar (sıralama ekranı açılırken de çağrılır ki
  /// oyuncu kendini güncel değeriyle görsün).
  static Future<void> pushNow() async {
    final db = _db, id = _playerId;
    if (db == null || id == null || _columnMissing) return;
    final power = accountWarPower();
    if (power == _pushed) return;
    try {
      await db.from('profiles').update({'war_power': power}).eq('id', id);
      _pushed = power;
    } on PostgrestException catch (e) {
      // 42703 / PGRST204: sütun yok (şema henüz güncellenmedi).
      if (e.code == '42703' || e.code == 'PGRST204') _columnMissing = true;
      debugPrint('Sıralama: güç yazılamadı: ${e.message}');
    } catch (e) {
      debugPrint('Sıralama: güç yazılamadı: $e');
    }
  }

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
        .subscribe();
  }

  static Future<void> unwatch(RealtimeChannel? channel) async {
    final db = _db;
    if (db == null || channel == null) return;
    await db.removeChannel(channel);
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
          .order(column, ascending: false)
          .order('created_at')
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
