/// Oyuncu verisinin başka yollardan değişmesini ekrana yansıtır (Murat
/// 20 Ara: bütün veri sunucuda).
///
/// Oyuncular arası işlemler (oba pazarı teklifleri, oba kurma bedeli) Postgres
/// işlevleriyle doğrudan `player_state` üzerinde yapılır (inv_add). Bu sınıf
/// o çağrılardan sonra ve satır başka biri tarafından değiştiğinde
/// (Realtime) sunucudaki son veriyi yeniden okur.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../server/game_server.dart';

class InventorySync {
  InventorySync._();

  static final InventorySync instance = InventorySync._();

  SupabaseClient? _db;
  RealtimeChannel? _channel;
  Timer? _debounce;

  /// Ana sayfa açılınca: satır değişikliklerini dinler.
  void start(SupabaseClient db, String? playerId) {
    if (playerId == null || _db != null) return;
    _db = db;
    _channel = db
        .channel('player_state:$playerId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'player_state',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'player_id',
            value: playerId,
          ),
          callback: (payload) {
            final rev = (payload.newRecord['rev'] as num?)?.toInt();
            if (rev != null && rev <= GameServer.instance.rev) return;
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 300), pull);
          },
        )
        .subscribe();
  }

  /// Sunucudaki son veriyi okur.
  Future<void> pull() async {
    await GameServer.instance.call('state');
  }

  /// Envanteri değiştiren bir sunucu işlevini çağırır, sonra yeniden okur.
  Future<T> run<T>(Future<T> Function(SupabaseClient db) fn) async {
    final db = _db;
    if (db == null) throw StateError('Sunucu bağlantısı yok');
    try {
      return await fn(db);
    } finally {
      unawaited(pull());
    }
  }

  @visibleForTesting
  Future<void> stop() async {
    _debounce?.cancel();
    final c = _channel;
    _channel = null;
    _db = null;
    if (c != null) await c.unsubscribe();
  }
}
