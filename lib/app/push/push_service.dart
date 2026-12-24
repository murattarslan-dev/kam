import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/tx.dart';
import '../server/game_server.dart';
import '../widgets/parchment.dart';

/// Telefon bildirimleri (Murat 24 Ara): izin, cihazın sunucuya kaydı ve
/// dokunulan bildirimin açacağı yer. Ne zaman, kime gideceği sunucuda
/// (supabase/functions/game/push.ts).
///
/// İzin ilk açılışta istenmez: önsöz bitince, reddedilmediyse ilk turnuva
/// kaydında bir kez daha sorulur; sonrası Ayarlar > Bildirimler'de.
///
/// iPhone'a gönderim için Apple'ın bildirim anahtarı Firebase'e yüklü olmalı
/// (tool/push/README.md). Web test sürümünde bildirim yok.
class PushService extends ChangeNotifier {
  PushService._();

  static final PushService instance = PushService._();

  static bool get supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || _isIos);

  static bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;

  /// Firebase'deki iPhone kaydı (gizli değildir). Android'inki
  /// android/app/src/main/res/values/firebase.xml'de.
  static const _iosOptions = FirebaseOptions(
    apiKey: 'AIzaSyAhAQjj1U4EFODeABMffhNP4JobjI7KWho',
    appId: '1:430093785717:ios:20ddeea321faae240d363c',
    messagingSenderId: '430093785717',
    projectId: 'kam-1a8ab',
    iosBundleId: 'com.murattarslan.kam',
  );

  static const _channel = MethodChannel('kam/push');
  static const _askedKey = 'push_asked';

  bool _started = false;
  bool _ready = false;
  bool _asking = false;
  bool _allowed = false;
  String? _player;
  void Function(Map<String, dynamic> data)? _onOpen;

  /// Telefon bildirime izin veriyor mu.
  bool get allowed => _allowed;

  /// Ana sayfa açılınca: izin varsa cihazı bu hesaba kaydeder, dokunulan
  /// bildirimi [onOpen]'a verir. Hesap değişince yeniden kaydeder.
  Future<void> start(
    String? playerId,
    void Function(Map<String, dynamic> data) onOpen,
  ) async {
    _onOpen = onOpen;
    if (!supported || playerId == null || playerId == _player) return;
    _player = playerId;
    try {
      if (!_started) {
        _started = true;
        await Firebase.initializeApp(options: _isIos ? _iosOptions : null);
        final fm = FirebaseMessaging.instance;
        // Jeton arayüzü eski sayılıyor ama yerine gelen kurulum kimliği
        // ayrı bir manifest anahtarı ister; sunucu jetona gönderir.
        // ignore: deprecated_member_use
        fm.onTokenRefresh.listen((t) => unawaited(_register(t)));
        FirebaseMessaging.onMessageOpenedApp.listen(
          (m) => _onOpen?.call(m.data),
        );
        // Kapalıyken bildirime dokunularak açıldı.
        final first = await fm.getInitialMessage();
        if (first != null) _onOpen?.call(first.data);
      }
      await refresh();
      // İzin durumu artık biliniyor: ana sayfa gerekirse sorar.
      _ready = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Bildirim: başlatılamadı: $e');
    }
  }

  /// Telefondaki izni yeniden okur (ayarlardan dönünce de çağrılır).
  Future<void> refresh() async {
    if (!_started) return;
    try {
      final s = await FirebaseMessaging.instance.getNotificationSettings();
      await _apply(s.authorizationStatus);
    } catch (e) {
      debugPrint('Bildirim: izin okunamadı: $e');
    }
  }

  Future<void> _apply(AuthorizationStatus status) async {
    final was = _allowed;
    _allowed =
        status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;
    if (_allowed != was) notifyListeners();
    if (!_allowed) return;
    if (_isIos && !await _appleReady()) return;
    // ignore: deprecated_member_use
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) await _register(token);
  }

  /// iPhone'da Firebase jetonu ancak Apple'ınki gelince alınır; Apple'a kayıt
  /// izinden sonra başlar (Info.plist'te kapalı). Geç gelirse jeton
  /// onTokenRefresh ile kaydedilir.
  Future<bool> _appleReady() async {
    final fm = FirebaseMessaging.instance;
    await fm.setAutoInitEnabled(true);
    for (var i = 0; i < 20; i++) {
      if (await fm.getAPNSToken() != null) return true;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    debugPrint('Bildirim: Apple jetonu gelmedi');
    return false;
  }

  (String, String?)? _registered;

  Future<void> _register(String token) async {
    final key = (token, _player);
    if (!_allowed || _registered == key) return;
    final r = await GameServer.instance.call('push_register', {
      'token': token,
      'platform': _isIos ? 'ios' : 'android',
      'lang': appIsTurkish ? 'tr' : 'en',
    });
    if (r.ok) {
      _registered = key;
    } else {
      debugPrint('Bildirim: cihaz kaydedilemedi: ${r.error}');
    }
  }

  /// Telefonun izin penceresini açar. Oyuncu daha önce reddettiyse telefon
  /// pencereyi göstermez; o zaman telefonun ayar sayfası açılır.
  Future<void> turnOn() async {
    if (!_started) return;
    final clock = Stopwatch()..start();
    await _request();
    if (!_allowed && clock.elapsedMilliseconds < 400) await openSettings();
  }

  Future<void> _request() async {
    try {
      final s = await FirebaseMessaging.instance.requestPermission();
      await _apply(s.authorizationStatus);
    } catch (e) {
      debugPrint('Bildirim: izin istenemedi: $e');
    }
  }

  Future<void> openSettings() async {
    try {
      await _channel.invokeMethod<void>('openSettings');
    } on PlatformException catch (e) {
      debugPrint('Bildirim: ayarlar açılamadı: $e');
    }
  }

  /// Sırası gelen soru: 1 önsöz bitince, 2 ilk turnuva kaydında. Her biri
  /// hesap başına bir kez.
  Future<void> maybeAsk(BuildContext context, {required int stage}) async {
    final asked = GameServer.instance.setting(_askedKey);
    if (!_ready || _allowed || _asking) return;
    if (asked is num && asked >= stage) return;
    _asking = true;
    try {
      final yes = await showParchmentDialog<bool>(
        context,
        title: tx('Haber verelim mi?', 'Shall we let you know?'),
        message: stage == 2
            ? tx(
                'Finale kalırsan maçından 1 saat önce ve maç başlayınca haber '
                    'veririz. İstediğini Ayarlar\'dan kapatabilirsin.',
                'If you reach the finals, we tell you 1 hour before your match '
                    'and when it opens. You can turn anything off in Settings.',
              )
            : tx(
                'Biri sana meydan okuyunca, mesaj yazınca ya da boyuna '
                    'çağırınca haber veririz. İstediğini Ayarlar\'dan '
                    'kapatabilirsin.',
                'We tell you when someone challenges you, writes to you or '
                    'invites you to a clan. You can turn anything off in '
                    'Settings.',
              ),
        actions: [
          ParchmentAction(tx('Şimdi değil', 'Not now'), false),
          ParchmentAction(tx('Haber ver', 'Let me know'), true, primary: true),
        ],
      );
      unawaited(
        GameServer.instance.saveSetting(_askedKey, yes == true ? 2 : stage),
      );
      if (yes == true) await _request();
    } finally {
      _asking = false;
    }
  }

  static final _lastChat = <String, DateTime>{};

  /// Gönderilen mesajın bildirimini sunucudan ister. Kime gideceğine ve
  /// sıklığa sunucu karar verir; [every] yalnız gereksiz isteği önler.
  static void chatSent(
    String kind,
    int id, {
    String to = '',
    required Duration every,
  }) {
    final key = '$kind:$to';
    final last = _lastChat[key];
    final now = DateTime.now();
    if (last != null && now.difference(last) < every) return;
    _lastChat[key] = now;
    unawaited(GameServer.instance.call('push_chat', {'kind': kind, 'id': id}));
  }
}
