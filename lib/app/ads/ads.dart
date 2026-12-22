/// Reklamlar (Murat 8 Ara: ödüllü reklam + bölüm arası geçiş reklamı).
///
/// - Ödüllü: oyuncu isterse izler. Günlük sınırı sunucu tutar.
/// - Bölüm arası: hikaye bölümü bitince. İlk [freeChapters] bölümde yok,
///   iki reklam arası en az [gap], kristal satın almış oyuncuya hiç yok.
///
/// AdMob bağlantısı e4ed759'da hazır; Play beyanlarıyla birlikte geri
/// gelecek. O zamana kadar yalnız deneme sürümünde yer tutucu oynar.
library;

import 'package:flutter/widgets.dart';

import '../preview.dart';
import '../server/game_server.dart';
import '../story/story_progress.dart';
import 'ad_backend_api.dart';
import 'preview_ad.dart';

enum AdResult { earned, skipped, unavailable }

class Ads extends ChangeNotifier {
  Ads._();

  static final Ads instance = Ads._();

  static const freeChapters = 3;
  static const gap = Duration(minutes: 10);

  AdBackend? _backend;
  bool _started = false;
  bool _ready = false;
  bool _privacy = false;
  int? _lastMs;

  /// Reklam gösterilebiliyor mu; değilse reklam düğmeleri görünmez.
  bool get ready => _ready;

  /// Ayarlar'da reklam izni satırı gösterilsin mi.
  bool get hasPrivacyOptions => _privacy;

  Future<void> start({AdBackend? backend}) async {
    if (_started) return;
    _started = true;
    final b = _backend = backend ?? (kPreview ? PreviewAds() : null);
    if (b == null) return;
    try {
      _ready = await b.start();
      _privacy = await b.needsPrivacyOptions();
      if (_ready && _wantsInterstitial) b.loadInterstitial();
      notifyListeners();
    } catch (e) {
      debugPrint('Reklam aracı açılamadı: $e');
    }
  }

  Future<AdResult> rewarded(BuildContext context) async {
    if (!_ready) return AdResult.unavailable;
    try {
      final r = await _backend!.showRewarded(context);
      if (r == null) return AdResult.unavailable;
      // İstenen reklamın hemen ardından bir de bölüm arası çıkmasın.
      _lastMs = GameServer.instance.now();
      return r ? AdResult.earned : AdResult.skipped;
    } catch (e) {
      debugPrint('Ödüllü reklam: $e');
      return AdResult.unavailable;
    }
  }

  bool get _wantsInterstitial =>
      GameServer.instance.data.crystalsBought == 0 &&
      StoryProgress.instance.done > freeChapters;

  /// Hikaye bölümü bitti; sırası geldiyse reklam gösterir ve kapanmasını
  /// bekler.
  Future<void> afterChapter() async {
    if (!_ready || !_wantsInterstitial) return;
    final now = GameServer.instance.now();
    final last = _lastMs;
    if (last != null && now - last < gap.inMilliseconds) return;
    try {
      if (await _backend!.showInterstitial()) {
        _lastMs = GameServer.instance.now();
      }
      _backend!.loadInterstitial();
    } catch (e) {
      debugPrint('Bölüm arası reklam: $e');
    }
  }

  Future<void> showPrivacyOptions() async => _backend?.showPrivacyOptions();

  @visibleForTesting
  void debugReset() {
    _backend = null;
    _started = _ready = _privacy = false;
    _lastMs = null;
  }
}
