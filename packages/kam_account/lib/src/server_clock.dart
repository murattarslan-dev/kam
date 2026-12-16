import 'package:http/http.dart' as http;

/// Sunucu saatine göre "şimdi".
///
/// Telefon saati oyuncu tarafından ileri alınabilir. Bu yüzden açılışta
/// sunucunun saati bir kez alınır, sonrasında geçen süre telefonun
/// değiştirilemeyen monoton sayacıyla (Stopwatch) eklenir. Can dolumu,
/// antrenman bitişi gibi zamana bağlı değerler [now] ile hesaplanır.
const bool _isWeb = bool.fromEnvironment('dart.library.js_interop');

class ServerClock {
  final Future<DateTime> Function() _fetchServerTime;
  final Stopwatch _sinceSync = Stopwatch();
  DateTime? _serverAtSync;

  ServerClock(this._fetchServerTime);

  /// Supabase'in herhangi bir yanıtındaki `Date` başlığını kullanır
  /// (saniye hassasiyeti oyun için yeterli).
  factory ServerClock.supabase({
    required String supabaseUrl,
    required String publishableKey,
    http.Client? client,
  }) {
    final c = client ?? http.Client();
    return ServerClock(() async {
      final res = await c.get(
        Uri.parse('$supabaseUrl/auth/v1/health'),
        headers: {'apikey': publishableKey},
      );
      final date = res.headers['date'];
      if (date == null) {
        // Tarayıcı, CORS kuralı gereği Date başlığını uygulamaya göstermez.
        // Web sürümü yalnız test için; orada cihaz saatiyle devam edilir.
        if (_isWeb) return DateTime.now().toUtc();
        throw StateError('Sunucu yanıtında Date başlığı yok');
      }
      return parseHttpDate(date);
    });
  }

  bool get isSynced => _serverAtSync != null;

  Future<void> sync() async {
    final server = await _fetchServerTime();
    _serverAtSync = server.toUtc();
    _sinceSync
      ..reset()
      ..start();
  }

  /// Sunucu saatine göre şimdiki an (UTC). [sync] çağrılmadan kullanılamaz.
  DateTime now() {
    final base = _serverAtSync;
    if (base == null) {
      throw StateError('ServerClock.sync() önce çağrılmalı');
    }
    return base.add(_sinceSync.elapsed);
  }
}

/// RFC 7231 tarih başlığını (ör. "Tue, 15 Dec 2026 13:30:00 GMT") çözer.
DateTime parseHttpDate(String value) {
  const months = {
    'Jan': 1,
    'Feb': 2,
    'Mar': 3,
    'Apr': 4,
    'May': 5,
    'Jun': 6,
    'Jul': 7,
    'Aug': 8,
    'Sep': 9,
    'Oct': 10,
    'Nov': 11,
    'Dec': 12,
  };
  final m = RegExp(
    r'(\d{1,2}) (\w{3}) (\d{4}) (\d{2}):(\d{2}):(\d{2})',
  ).firstMatch(value);
  final month = m == null ? null : months[m.group(2)];
  if (m == null || month == null) {
    throw FormatException('Geçersiz tarih başlığı', value);
  }
  return DateTime.utc(
    int.parse(m.group(3)!),
    month,
    int.parse(m.group(1)!),
    int.parse(m.group(4)!),
    int.parse(m.group(5)!),
    int.parse(m.group(6)!),
  );
}
