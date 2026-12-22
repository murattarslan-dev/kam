/// Reklamlar: yalnız ödüllü, oyuncu isterse izler. Sınırları sunucu tutar.
/// Bölüm arası (geçiş) reklamı yok (Murat 22 Ara).
///
/// AdMob bağlantısı e4ed759'da hazır; Play beyanlarıyla birlikte geri
/// gelecek. O zamana kadar yalnız deneme sürümünde yer tutucu oynar.
library;

import 'package:flutter/widgets.dart';

import '../preview.dart';
import 'ad_backend_api.dart';
import 'preview_ad.dart';

enum AdResult { earned, skipped, unavailable }

class Ads extends ChangeNotifier {
  Ads._();

  static final Ads instance = Ads._();

  AdBackend? _backend;
  bool _started = false;
  bool _ready = false;
  bool _privacy = false;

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
      return r ? AdResult.earned : AdResult.skipped;
    } catch (e) {
      debugPrint('Ödüllü reklam: $e');
      return AdResult.unavailable;
    }
  }

  Future<void> showPrivacyOptions() async => _backend?.showPrivacyOptions();

  @visibleForTesting
  void debugReset() {
    _backend = null;
    _started = _ready = _privacy = false;
  }
}
