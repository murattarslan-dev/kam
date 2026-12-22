import 'package:flutter/widgets.dart';

/// Reklam aracının uygulamadan görünen yüzü; testte sahtesi takılır.
abstract class AdBackend {
  /// İzin ekranını (gereken ülkelerde) gösterir ve reklam aracını açar.
  /// Reklam gösterilemiyorsa false.
  Future<bool> start();

  /// Reklamı yükleyip gösterir. true: ödül kazanıldı (sonuna kadar izlendi);
  /// null: reklam bulunamadı.
  Future<bool?> showRewarded(BuildContext context);

  void loadInterstitial();

  /// Hazır bölüm arası reklamı gösterir, kapanınca döner; hazır değilse
  /// beklemeden false.
  Future<bool> showInterstitial();

  /// Ayarlar'da "Reklam izinleri" satırı gerekli mi (AB, Birleşik Krallık).
  Future<bool> needsPrivacyOptions();

  Future<void> showPrivacyOptions();
}
