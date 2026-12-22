/// Beta takibi: yakalanmamış hatalar ve oyuncunun geri bildirimi sunucuya
/// yazılır (client_reports tablosu; supabase/functions/game/reports.ts).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'server/game_server.dart';

/// Derlemenin sürümü (iş akışları verir); Ayarlar'da görünür.
const kamVersion = String.fromEnvironment('KAM_VERSION', defaultValue: 'dev');

abstract final class Reports {
  /// Bir açılışta gönderilecek en çok hata; aynı hata bir kez gider.
  static const _maxErrors = 10;
  static final _seen = <String>{};
  static final _waiting = <(String, String)>[];

  /// Uygulama açılırken bir kez: yakalanmamış hatalar dinlenir.
  static void install() {
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      before?.call(d);
      error(d.exception, d.stack, d.context?.toDescription());
    };
    PlatformDispatcher.instance.onError = (e, st) {
      debugPrint('Yakalanmamış hata: $e\n$st');
      error(e, st);
      return true;
    };
    GameServer.instance.addListener(_flush);
  }

  static void error(Object e, StackTrace? st, [String? where]) {
    final message = '$e';
    if (_seen.length >= _maxErrors || !_seen.add(message)) return;
    _waiting.add((message, [?where, ?st?.toString()].join('\n')));
    _flush();
  }

  /// Oturum açılmadan yakalananlar bağlanınca gider.
  static void _flush() {
    if (!GameServer.instance.ready || _waiting.isEmpty) return;
    final list = List.of(_waiting);
    _waiting.clear();
    for (final (m, d) in list) {
      unawaited(_send('hata', m, d));
    }
  }

  /// true: ulaştı.
  static Future<bool> feedback(String text) => _send('geri_bildirim', text, '');

  static Future<bool> _send(String kind, String message, String detail) async {
    String cut(String s, int n) => s.length > n ? s.substring(0, n) : s;
    return GameServer.instance.report({
      'kind': kind,
      'message': cut(message, 2000),
      'detail': cut(detail, 6000),
      'version': kamVersion,
      'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
    });
  }
}
