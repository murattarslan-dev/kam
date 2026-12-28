/// Uygulama etkileşimi kayıtları (Murat 28 Ara): oturum, gezilen ekranlar ve
/// bölüm oynanışı. Nerede sıkılındığını, takılındığını ve hangi ekranın
/// arandığını görmek için; oyuncuya bir şey göstermez, oyunu bekletmez.
///
/// Kayıtlar bellekte birikir, `play_log` eylemiyle toplu gider
/// (supabase/functions/game/play_log.ts). Süreler yalnız uygulama
/// ekrandayken sayılır. Gizlilik politikasında "Uygulama etkileşimi".
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../reports.dart' show kamVersion;
import '../server/game_server.dart';

/// Kayıtta görünen ekran adı: `settings: const Seen('profil')`. Yolun adı
/// (`name`) boş kalır, yoksa web'de adres çubuğu değişir.
class Seen extends RouteSettings {
  const Seen(this.screen);

  final String screen;
}

/// Bir bölümün bir kez oynanışı.
class ChapterPlay {
  ChapterPlay._(this.id, this.chapter, this.replay, this._started);

  final String id;
  final String chapter;

  /// Daha önce bitirilmiş bölüm yeniden oynanıyor.
  final bool replay;
  final int _started;

  /// Hikaye ekranında ve savaşta geçen süre (ms).
  int readMs = 0;
  int battleMs = 0;

  /// "Geç"e basılan sahneler, gelinen son yer ve öğretici adımı.
  final Set<int> skipped = {};
  int scene = 0;
  int line = 0;
  int? tutorial;

  /// 'acik' (sürüyor ya da uygulama kapandı), 'bitti', 'cikti'.
  String outcome = 'acik';

  Map<String, Object?> _json(int now) => {
    'id': id,
    'chapter': chapter,
    'replay': replay,
    'age': (now - _started) ~/ 1000,
    'read': readMs ~/ 1000,
    'battle': battleMs ~/ 1000,
    'skipped': skipped.toList(),
    'scene': scene,
    'line': line,
    'tutorial': tutorial,
    'outcome': outcome,
  };
}

class PlayLog extends NavigatorObserver {
  PlayLog._() {
    _restart();
  }

  @visibleForTesting
  PlayLog.fresh(int Function() clock) : debugClock = clock {
    _restart();
  }

  static final PlayLog instance = PlayLog._();

  /// Bu kadar arka planda kalan uygulamanın dönüşü yeni oturumdur.
  static const _newSessionMs = 30 * 60 * 1000;
  static const _flushEvery = Duration(minutes: 5);

  /// Sunucuya ulaşılamazken bellekte en çok bu kadar ekran birikir.
  static const _maxPath = 1000;

  static const story = 'bolum';
  static const battle = 'savas';

  @visibleForTesting
  int Function()? debugClock;

  // Kronometre telefon uyurken durabilir; arka planda geçen süre de gerekli.
  int _now() => debugClock?.call() ?? DateTime.now().millisecondsSinceEpoch;

  bool _on = false;
  bool _wasReady = false;
  bool _sending = false;
  Timer? _timer;

  late String _session;
  late int _started;
  int _activeMs = 0;

  /// Açık yollar ve adları; en üstteki şu anki ekran.
  final List<(Route<dynamic>, String)> _stack = [];

  /// Şu an ekranda olan ve başladığı an; arka plandayken null.
  String? _screen;
  int _since = 0;
  int _screenMs = 0;
  bool _hidden = false;

  /// Kapanan ekranlar: "ad:saniye", uygulamadan bu ekranda çıkıldıysa
  /// sonunda "!". [_sent]: sunucunun aldığı sayı.
  final List<String> _path = [];
  int _sent = 0;

  ChapterPlay? _chapter;
  final List<ChapterPlay> _ended = [];

  @visibleForTesting
  List<String> get path => List.unmodifiable(_path);

  @visibleForTesting
  ChapterPlay? get chapter => _chapter;

  /// Uygulama açılırken bir kez (testlerde çağrılmaz, kayıt gitmez).
  void install() {
    if (_on) return;
    _on = true;
    AppLifecycleListener(onHide: hide, onShow: show);
    _timer = Timer.periodic(_flushEvery, (_) => unawaited(flush()));
    GameServer.instance.addListener(_serverChanged);
  }

  // Hesap değişince önceki oyuncunun kaydı yenisine yazılmasın.
  void _serverChanged() {
    final ready = GameServer.instance.ready;
    if (_wasReady && !ready) _restart();
    _wasReady = ready;
  }

  void _restart() {
    _session = _uuid();
    _started = _now();
    _since = _started;
    _activeMs = _screenMs = 0;
    _path.clear();
    _sent = 0;
    _ended.clear();
    _chapter = null;
  }

  // ------------------------------------------------------------ ekranlar

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _drop(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _drop(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) _stack.removeWhere((e) => e.$1 == oldRoute);
    if (newRoute != null) _add(newRoute);
    _moved();
  }

  void _add(Route<dynamic> route) {
    final name = switch (route.settings) {
      Seen(:final screen) => screen,
      // `home:` olarak verilen açılış ekranı.
      RouteSettings(name: '/') => 'acilis',
      _ => null,
    };
    // Adsız pencereler (onay kutusu vb.) alttaki ekrandan sayılır.
    if (name == null) return;
    _stack.add((route, name));
    _moved();
  }

  void _drop(Route<dynamic> route) {
    _stack.removeWhere((e) => e.$1 == route);
    _moved();
  }

  /// [context]'in ekranında sekme değişti: ekran artık bu adla sayılır.
  void tab(BuildContext context, String name) {
    final route = ModalRoute.of(context);
    final i = _stack.indexWhere((e) => e.$1 == route);
    if (i < 0) return;
    _stack[i] = (_stack[i].$1, name);
    _moved();
  }

  void _moved() {
    final next = _stack.isEmpty ? null : _stack.last.$2;
    if (next == _screen) return;
    _close();
    _screen = next;
  }

  /// Geçen süreyi oturuma, ekrana ve bölüme ekler.
  void _tick() {
    final now = _now();
    final ms = _hidden ? 0 : max(0, now - _since);
    _since = now;
    _activeMs += ms;
    _screenMs += ms;
    final c = _chapter;
    if (c == null) return;
    if (_screen == battle) {
      c.battleMs += ms;
    } else {
      c.readMs += ms;
    }
  }

  void _close({bool left = false}) {
    _tick();
    final s = _screen;
    if (s != null && _path.length - _sent < _maxPath) {
      _path.add('$s:${(_screenMs / 1000).round()}${left ? '!' : ''}');
    }
    _screenMs = 0;
  }

  // ------------------------------------------------------ arka plan

  int _hiddenAt = 0;

  @visibleForTesting
  void hide() {
    if (_hidden) return;
    _close(left: true);
    _hidden = true;
    _hiddenAt = _now();
    unawaited(flush());
  }

  @visibleForTesting
  void show() {
    if (!_hidden) return;
    _hidden = false;
    _since = _now();
    if (_since - _hiddenAt < _newSessionMs) return;
    // Açık bölüm yeni oturumda da sürer.
    final c = _chapter;
    final ended = [..._ended];
    _restart();
    _chapter = c;
    _ended.addAll(ended);
  }

  // ---------------------------------------------------------- bölüm

  ChapterPlay chapterStart(String chapter, {required bool replay}) {
    _tick();
    return _chapter = ChapterPlay._(_uuid(), chapter, replay, _now());
  }

  void chapterAt(int scene, int line) => _chapter
    ?..scene = scene
    ..line = line;

  void chapterSkip(int scene) => _chapter?.skipped.add(scene);

  void tutorialAt(int step) => _chapter?.tutorial = step;

  /// Son sahne geçildi; ganimet ekranı bölüm süresine girmez. Kapanan
  /// ekran geç yok edilirse, bu arada başlayan bölüme dokunmaz.
  void chapterEnd(ChapterPlay c, {required bool finished}) {
    if (c != _chapter) return;
    _tick();
    c.outcome = finished ? 'bitti' : 'cikti';
    _chapter = null;
    _ended.add(c);
    unawaited(flush());
  }

  // ------------------------------------------------------- gönderme

  @visibleForTesting
  Map<String, Object?> payload() {
    _tick();
    final now = _now();
    return {
      'session': _session,
      'age': (now - _started) ~/ 1000,
      'active': _activeMs ~/ 1000,
      'version': kamVersion,
      'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      'from': _sent,
      'path': _path.sublist(_sent),
      'chapters': [
        for (final c in _ended) c._json(now),
        if (_chapter case final c?) c._json(now),
      ],
    };
  }

  Future<void> flush() async {
    if (!_on || _sending || !GameServer.instance.ready) return;
    _sending = true;
    final session = _session;
    final upTo = _path.length;
    final ended = _ended.length;
    try {
      final ok = await GameServer.instance.note('play_log', payload());
      // Ulaşmadıysa sonraki gönderimde yeniden gider; sunucu tekrarı atlar.
      if (!ok || session != _session) return;
      _sent = upTo;
      _ended.removeRange(0, ended);
    } finally {
      _sending = false;
    }
  }

  static final _rng = Random.secure();

  static String _uuid() {
    final b = List.generate(16, (_) => _rng.nextInt(256));
    b[6] = b[6] & 0x0f | 0x40;
    b[8] = b[8] & 0x3f | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// Testler: baştan.
  @visibleForTesting
  void debugReset() {
    _timer?.cancel();
    _stack.clear();
    _screen = null;
    _hidden = false;
    _restart();
  }
}
