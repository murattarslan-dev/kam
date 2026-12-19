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
  });

  final int rank;
  final String id;
  final String name;
  final int power;
}

/// Sıralama ekranının verisi. [available] false ise sunucuda savaş gücü
/// sütunu yok (ya da bağlantı yok): yalnız oyuncunun kendisi gösterilir.
class RankingData {
  const RankingData({
    required this.top,
    required this.me,
    required this.available,
  });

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
  static Future<RankingData> fetch({required String myName}) async {
    final db = _db, id = _playerId;
    final myPower = accountWarPower();
    RankingData local() => RankingData(
      top: const [],
      me: RankEntry(rank: 0, id: id ?? '', name: myName, power: myPower),
      available: false,
    );
    if (db == null || id == null) return local();
    await pushNow();
    try {
      final rows = await db
          .from('profiles')
          .select('id, display_name, war_power')
          .order('war_power', ascending: false)
          .order('created_at')
          .limit(pageSize);
      final top = <RankEntry>[
        for (final (i, r) in rows.indexed)
          RankEntry(
            rank: i + 1,
            id: r['id'] as String,
            name: r['display_name'] as String,
            power: (r['war_power'] as num?)?.toInt() ?? 0,
          ),
      ];
      var me = top.where((e) => e.id == id).firstOrNull;
      if (me == null) {
        // İlk sayfada değil: kendinden güçlü oyuncu sayısı + 1.
        final above = await db
            .from('profiles')
            .select('id')
            .gt('war_power', myPower)
            .count(CountOption.exact);
        me = RankEntry(
          rank: above.count + 1,
          id: id,
          name: myName,
          power: myPower,
        );
      }
      return RankingData(top: top, me: me, available: true);
    } on PostgrestException catch (e) {
      debugPrint('Sıralama okunamadı: ${e.message}');
      return local();
    } catch (e) {
      debugPrint('Sıralama okunamadı: $e');
      return local();
    }
  }
}
