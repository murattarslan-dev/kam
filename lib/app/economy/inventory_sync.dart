/// Sunucu envanteri eşitlemesi (Murat 20 Ara, oba takası için).
///
/// Akçe, altı cevher ve kahraman parçaları sunucuda `player_inventory`
/// satırında tutulur (supabase/migrations/20261220140000_inventory.sql).
/// Telefon bir kopyasını [Wallet] ve [HeroShards]'ta tutar; kendi kazanç
/// ve harcamalarını fark olarak `inv_apply` ile bildirir, sunucunun
/// döndürdüğü toplamı esas alır. Oyuncular arası takas (oba teklifleri)
/// yalnız sunucuda olur; satır değişince Realtime ile telefona yansır.
///
/// Murat'ın 20 Ara kararıyla (tüm veri ve hesap sunucuda) ganimet ve
/// harcamalar da sunucuya taşınınca bu ara katman sadeleşir.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../heroes/hero_progress.dart';
import '../heroes/hero_shards.dart';
import 'wallet.dart';

/// Envanterin bir anlık görüntüsü.
@immutable
class InvSnapshot {
  const InvSnapshot({
    this.akce = 0,
    this.ore = const {},
    this.shards = const {},
  });

  factory InvSnapshot.fromJson(Map<String, dynamic> j) => InvSnapshot(
    akce: (j['akce'] as num?)?.toInt() ?? 0,
    ore: _ints(j['ore']),
    shards: _ints(j['shards']),
  );

  static Map<String, int> _ints(Object? v) => {
    if (v is Map)
      for (final e in v.entries)
        if (e.value is num) e.key as String: (e.value as num).toInt(),
  };

  /// Telefondaki değerler.
  factory InvSnapshot.local() {
    final shards = <String, int>{};
    for (final id in HeroShards.instance.shardIds) {
      final n = HeroShards.instance.shardsOf(id);
      if (n != 0) shards[id] = n;
    }
    return InvSnapshot(
      akce: Wallet.instance.akce,
      ore: {
        for (final e in HeroElement.values) e.name: Wallet.instance.oreOf(e),
      },
      shards: shards,
    );
  }

  final int akce;
  final Map<String, int> ore;
  final Map<String, int> shards;

  Map<String, dynamic> toJson() => {
    'akce': akce,
    'ore': ore,
    'shards': shards,
  };

  static Map<String, int> _diff(Map<String, int> a, Map<String, int> b) {
    final out = <String, int>{};
    for (final k in {...a.keys, ...b.keys}) {
      final d = (a[k] ?? 0) - (b[k] ?? 0);
      if (d != 0) out[k] = d;
    }
    return out;
  }

  static Map<String, int> _sum(Map<String, int> a, Map<String, int> b) {
    final out = <String, int>{};
    for (final k in {...a.keys, ...b.keys}) {
      final v = (a[k] ?? 0) + (b[k] ?? 0);
      out[k] = v < 0 ? 0 : v;
    }
    return out;
  }

  /// this - other.
  InvSnapshot minus(InvSnapshot o) => InvSnapshot(
    akce: akce - o.akce,
    ore: _diff(ore, o.ore),
    shards: _diff(shards, o.shards),
  );

  /// this + delta (sıfırın altı sıfır).
  InvSnapshot plus(InvSnapshot d) => InvSnapshot(
    akce: akce + d.akce < 0 ? 0 : akce + d.akce,
    ore: _sum(ore, d.ore),
    shards: _sum(shards, d.shards),
  );

  bool get isZero =>
      akce == 0 &&
      ore.values.every((v) => v == 0) &&
      shards.values.every((v) => v == 0);
}

class InventorySync {
  InventorySync._();

  static final InventorySync instance = InventorySync._();

  static const _baseKey = 'inventory_server_base';

  SupabaseClient? _db;
  String? _me;
  RealtimeChannel? _live;

  /// Sunucudan bilinen son toplam (null: henüz eşitlenmedi).
  InvSnapshot? _base;
  bool _applying = false;
  Timer? _debounce;
  Future<void> _queue = Future.value();

  /// Sunucuyla en az bir kez eşitlendi mi.
  final ready = ValueNotifier<bool>(false);

  /// Telefon değerleri yerel olarak değişti (Wallet/HeroShards çağırır).
  void markDirty() {
    if (_applying || _db == null || _base == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _enqueue(_flush);
    });
  }

  /// Ana sayfa açılınca bir kez.
  void start(SupabaseClient db, String? playerId) {
    if (playerId == null || _db != null) return;
    _db = db;
    _me = playerId;
    _enqueue(_init);
    _live = db
        .channel('inventory:$playerId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'player_inventory',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'player_id',
            value: playerId,
          ),
          callback: (_) => pull(),
        )
        .subscribe();
  }

  /// Sunucudaki toplamı çekip telefona yansıtır (bekleyen yerel farklar
  /// korunur).
  Future<void> pull() => _enqueue(_pull);

  /// Sunucuda bir işlem çalıştırır (ör. oba teklifi): önce bekleyen
  /// yerel farklar gönderilir, işlemden sonra toplam yeniden çekilir.
  Future<T> run<T>(Future<T> Function(SupabaseClient db) op) {
    final c = Completer<T>();
    _enqueue(() async {
      await _flush();
      try {
        c.complete(await op(_db!));
      } catch (e, s) {
        c.completeError(e, s);
      }
      await _pull();
    });
    return c.future;
  }

  Future<void> _enqueue(Future<void> Function() op) {
    final next = _queue.then((_) => op()).catchError((Object e) {
      debugPrint('Envanter: $e');
    });
    _queue = next;
    return next;
  }

  Future<void> _init() async {
    final db = _db;
    if (db == null) return;
    await Future.wait([Wallet.instance.load(), HeroShards.instance.load()]);
    InvSnapshot? saved;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('${_baseKey}_$_me');
      if (raw != null) {
        saved = InvSnapshot.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      }
    } catch (_) {}
    final local = InvSnapshot.local();
    // Satır yoksa telefondaki değerlerle açılır; varsa sunucu esas.
    final res = await db.rpc(
      'inv_init',
      params: {
        'p_akce': local.akce,
        'p_ore': local.ore,
        'p_shards': local.shards,
      },
    );
    final server = InvSnapshot.fromJson(Map<String, dynamic>.from(res as Map));
    // Önceki oturumdan gönderilemeyen yerel farklar.
    final pending = saved == null ? null : local.minus(saved);
    _base = server;
    await _saveBase();
    _applyLocal(server);
    ready.value = true;
    if (pending != null && !pending.isZero) {
      _applyLocal(server.plus(pending));
      await _flush();
    }
  }

  Future<void> _flush() async {
    final db = _db;
    final base = _base;
    if (db == null || base == null) return;
    final sent = InvSnapshot.local();
    final delta = sent.minus(base);
    if (delta.isZero) return;
    final res = await db.rpc(
      'inv_apply',
      params: {
        'p_akce': delta.akce,
        'p_ore': delta.ore,
        'p_shards': delta.shards,
      },
    );
    final server = InvSnapshot.fromJson(Map<String, dynamic>.from(res as Map));
    // Gönderim sürerken yapılan yerel değişiklikler korunur.
    final during = InvSnapshot.local().minus(sent);
    _base = server;
    await _saveBase();
    _applyLocal(server.plus(during));
    if (!during.isZero) markDirty();
  }

  Future<void> _pull() async {
    final db = _db;
    final me = _me;
    final base = _base;
    if (db == null || me == null || base == null) return;
    final row = await db
        .from('player_inventory')
        .select('akce, ore, shards')
        .eq('player_id', me)
        .maybeSingle();
    if (row == null) return;
    final server = InvSnapshot.fromJson(row);
    final pending = InvSnapshot.local().minus(base);
    _base = server;
    await _saveBase();
    _applyLocal(server.plus(pending));
  }

  void _applyLocal(InvSnapshot s) {
    _applying = true;
    try {
      Wallet.instance.applyServer(
        s.akce,
        {
          for (final e in HeroElement.values) e: s.ore[e.name] ?? 0,
        },
      );
      HeroShards.instance.applyServer(s.shards, owned: HeroProgress.owns);
    } finally {
      _applying = false;
    }
    // 10 parçaya ulaşan kahraman açıldıysa parçalar düştü: sunucuya bildir.
    markDirty();
  }

  Future<void> _saveBase() async {
    final b = _base;
    if (b == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('${_baseKey}_$_me', jsonEncode(b.toJson()));
    } catch (_) {}
  }

  @visibleForTesting
  void debugReset() {
    _live?.unsubscribe();
    _live = null;
    _db = null;
    _base = null;
    ready.value = false;
  }
}
