/// Oyuncu verisinin istemcideki görüntüsü (Murat 20 Ara: telefonda veri
/// tutulmaz, bütün veri ve hesaplar sunucuda).
///
/// Veri yalnız bellekte durur; açılışta sunucudan okunur. Her değişiklik
/// `game` Edge Function'ına eylem olarak gider; sunucu kuralları
/// (packages/kam_core) uygular, yeni veriyi döndürür, burası onu gösterir.
/// Ekranlardaki Wallet, HeroShards, HeroXp... bu verinin okuma yüzleridir.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' show min;

import 'package:flutter/foundation.dart';
import 'package:kam_core/kam_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Sunucu eyleminin yanıtı.
class GameReply {
  const GameReply({this.result = const {}, this.error});

  final Map<String, Object?> result;

  /// Kurala takıldıysa nedeni (ör. `not_enough`, `sold_out`); ağ hatasında
  /// `network`.
  final String? error;

  bool get ok => error == null;

  /// Bu eylemle kendiliğinden açılan kahramanlar.
  Set<String> get opened => {
    for (final s in result['opened'] as List? ?? const []) '$s',
  };
}

/// Eylemi sunucuya ileten katman.
abstract class GameBackend {
  Future<Map<String, Object?>> send(String action, Map<String, Object?> args);
}

/// Supabase Edge Function `game`.
class SupabaseGameBackend implements GameBackend {
  SupabaseGameBackend(this.client);

  final SupabaseClient client;

  @override
  Future<Map<String, Object?>> send(
    String action,
    Map<String, Object?> args,
  ) async {
    try {
      final res = await client.functions.invoke(
        'game',
        // Veritabanının yanında çalışsın: uzaktaki bölgede her eylem
        // 1-1,5 sn, burada 0,3 sn sürüyor.
        queryParameters: const {'forceFunctionRegion': 'eu-central-1'},
        body: {'action': action, 'args': args},
      );
      return _map(res.data);
    } on FunctionException catch (e) {
      // Kurala takılan eylem 400 ile yeni (değişmemiş) veriyi de döndürür.
      final body = _map(e.details);
      if (body.isNotEmpty) return body;
      return {'error': e.status == 401 ? 'auth' : 'server'};
    }
  }

  static Map<String, Object?> _map(Object? data) {
    if (data is Map) return Map<String, Object?>.from(data);
    if (data is String && data.isNotEmpty) {
      try {
        return Map<String, Object?>.from(jsonDecode(data) as Map);
      } catch (_) {}
    }
    return const {};
  }
}

/// Testler için: aynı sunucu kurallarını bellekte çalıştırır. Uygulamada
/// kullanılmaz (telefonda veri tutulmaz).
class LocalGameBackend implements GameBackend {
  LocalGameBackend({Map<String, Object?>? state, this.clock}) : _state = state;

  Map<String, Object?>? _state;
  final int Function()? clock;
  var _seed = 1;

  Map<String, Object?>? get state => _state;

  /// Bellekteki savaşlar (battles satırlarının yerine).
  final Map<String, LocalBattle> battles = {};

  @override
  Future<Map<String, Object?>> send(
    String action,
    Map<String, Object?> args,
  ) async {
    final now = clock?.call() ?? DateTime.now().millisecondsSinceEpoch;
    final a = jsonDecode(jsonEncode(args)) as Map<String, Object?>;
    // Edge işlevinin battles/battle_moves işini bellekte taklit eder.
    String? battleId;
    if (action == 'battle_move') {
      battleId = a['id'] as String?;
      final b = battles[battleId];
      if (b == null || b.over) return {'error': 'no_battle', 'state': _state};
      a['record'] = b.record;
      a['log'] = b.log;
    }
    final out = handleAction(
      state: _state,
      action: action,
      args: a,
      now: now,
      seed: _seed++,
    );
    final res = jsonDecode(jsonEncode(out.result)) as Map<String, Object?>;
    if (out.error == null && action == 'battle_start') {
      battleId = 'local-${battles.length + 1}';
      battles[battleId] = LocalBattle(
        (res['record'] as Map).cast<String, Object?>(),
      );
      res['id'] = battleId;
    }
    if (out.error == null && battleId != null) {
      final b = battles[battleId]!;
      for (final m in res['moves'] as List? ?? const []) {
        b.log.add(((m as Map)['m'] as Map).cast<String, Object?>());
      }
      if (res['over'] == true) b.over = true;
    }
    final json = jsonDecode(jsonEncode(out.data.toJson()));
    if (out.error == null) _state = json as Map<String, Object?>;
    return {'state': json, 'result': res, 'error': out.error, 'now': now};
  }
}

class LocalBattle {
  LocalBattle(this.record);

  final Map<String, Object?> record;
  final List<Map<String, Object?>> log = [];
  bool over = false;
}

class GameServer extends ChangeNotifier {
  GameServer._();

  static final GameServer instance = GameServer._();

  GameBackend? _backend;
  PlayerData _data = PlayerData();
  bool _ready = false;
  int _rev = 0;
  int _offsetMs = 0;
  Future<void> _queue = Future.value();
  int _pending = 0;

  /// Sunucudan okunan son veri (yalnız okumak için; değiştirmek eylemle).
  PlayerData get data => _data;

  /// Sunucudaki verinin sürümü (her yazımda artar).
  int get rev => _rev;

  /// Veri sunucudan en az bir kez okundu mu.
  bool get ready => _ready;

  /// Sunucu saati (ms). Can dolumu, uyum düşüşü gibi zamanla değişen
  /// değerler bununla hesaplanır.
  int now() =>
      debugClock?.call() ?? DateTime.now().millisecondsSinceEpoch + _offsetMs;

  /// Testler: bağlı katman (bellekteki savaşlara bakmak için).
  @visibleForTesting
  GameBackend? get debugBackend => _backend;

  /// Bellekteki savaş (yalnız testlerdeki [LocalGameBackend]'de).
  LocalBattle? localBattle(String id) => switch (_backend) {
    LocalGameBackend(:final battles) => battles[id],
    _ => null,
  };

  /// Bellekteki savaşlar (yalnız testlerdeki [LocalGameBackend]'de).
  Map<String, LocalBattle>? get localBattles => switch (_backend) {
    LocalGameBackend(:final battles) => battles,
    _ => null,
  };

  /// Testler için saat.
  @visibleForTesting
  int Function()? debugClock;

  /// Açılışta oturum açıldıktan sonra çağrılır.
  Future<void> attach(GameBackend backend) async {
    _backend = backend;
    final r = await call('state');
    if (!r.ok) throw StateError('Oyuncu verisi okunamadı: ${r.error}');
  }

  /// Eylemi sunucuya gönderir; eylemler sırayla gider. Yanıttaki veri
  /// ekrana yansır.
  Future<GameReply> call(
    String action, [
    Map<String, Object?> args = const {},
  ]) {
    final c = Completer<GameReply>();
    // Sıra boşsa kuyruk çağıranın bölgesinde yeniden başlar (testlerin
    // sahte saatinde de ilerlesin).
    if (_pending == 0) _queue = Future<void>.value();
    _pending++;
    _queue = _queue.then((_) async {
      try {
        c.complete(await _send(action, args));
      } catch (e) {
        debugPrint('game $action: $e');
        c.complete(const GameReply(error: 'network'));
      } finally {
        _pending--;
      }
    });
    return c.future;
  }

  /// Savaş hamlesi gibi kaybolmaması gereken eylem: bağlantı yoksa gelene
  /// dek, sunucu hatasında birkaç kez yeniden denenir. Eylem ilk denemede
  /// işlenip yalnız cevabı kaybolduysa sunucu tekrarını reddeder (hamle
  /// numarası); çağıran o zaman günlüğe bakar. [alive] false olunca durur.
  Future<GameReply> callUntilDelivered(
    String action,
    Map<String, Object?> args, {
    required bool Function() alive,
    void Function()? onRetry,
  }) async {
    var serverErrors = 0;
    for (var wait = 1; ; wait = min(wait * 2, 8)) {
      final r = await call(action, args);
      final again =
          r.error == 'network' || (r.error == 'server' && ++serverErrors < 3);
      if (!again || !alive()) return r;
      onRetry?.call();
      await Future<void>.delayed(Duration(seconds: wait));
      if (!alive()) return r;
    }
  }

  Future<GameReply> _send(String action, Map<String, Object?> args) async {
    final backend = _backend;
    if (backend == null) return const GameReply(error: 'offline');
    final sent = DateTime.now().millisecondsSinceEpoch;
    // Kahramanı oyuncu açar ('hero_open'); bunu bildirmeyen eski paketlerde
    // sunucu kendiliğinden açar.
    final body = await backend.send(action, {...args, 'manualOpen': true});
    final state = body['state'];
    if (state is Map) {
      _data = PlayerData.fromJson(Map<String, Object?>.from(state));
      _ready = true;
      _rev = (body['rev'] as num?)?.toInt() ?? _rev;
      final serverNow = (body['now'] as num?)?.toInt();
      if (serverNow != null) {
        final local = (sent + DateTime.now().millisecondsSinceEpoch) ~/ 2;
        _offsetMs = serverNow - local;
      }
      notifyListeners();
    }
    return GameReply(
      result: Map<String, Object?>.from(body['result'] as Map? ?? const {}),
      error:
          body['error'] as String? ??
          (state is Map || body['result'] is Map ? null : 'server'),
    );
  }

  /// Hata kaydı ya da geri bildirim. Oyun eylemlerinin sırasına girmez,
  /// oyuncu verisini değiştirmez. true: ulaştı.
  Future<bool> report(Map<String, Object?> args) => note('client_report', args);

  /// Oyunu etkilemeyen kayıt ([report] ve analytics/play_log.dart).
  Future<bool> note(String action, Map<String, Object?> args) async {
    try {
      final body = await _backend?.send(action, args);
      return body != null && body['error'] == null;
    } catch (e) {
      debugPrint('$action: $e');
      return false;
    }
  }

  /// Oyuncu ayarı (dil, ses...); sunucuda saklanır.
  Object? setting(String key) => _data.settings[key];

  /// Ayarı sunucuya yazar (ekranda hemen geçerli olur).
  Future<void> saveSetting(String key, Object? value) async {
    if (_backend == null) return;
    _data.settings[key] = value;
    await call('settings', {
      'values': {key: value},
    });
  }

  /// Testler: verilen veriyle bellekte çalışan sunucu.
  @visibleForTesting
  Future<void> debugUseLocal({
    Map<String, Object?>? state,
    int Function()? clock,
  }) async {
    _queue = Future.value();
    _pending = 0;
    _offsetMs = 0;
    _data = PlayerData();
    _ready = false;
    await attach(LocalGameBackend(state: state, clock: clock));
  }

  /// Testler: veriyi doğrudan değiştirir (sunucudan yeni veri gelmiş gibi).
  @visibleForTesting
  void debugSetData(PlayerData data) {
    _data = data;
    _ready = true;
    notifyListeners();
  }

  /// Hesap değişince (başka hesaba geçiş) veri sıfırlanır.
  void reset() {
    _backend = null;
    _data = PlayerData();
    _ready = false;
    notifyListeners();
  }
}
