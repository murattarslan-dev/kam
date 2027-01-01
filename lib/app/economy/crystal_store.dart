/// Kristal satışı (Murat 22 Ara: gerçek parayla yalnız kristal).
///
/// Satış ancak mağazada ürünler açıksa ve sunucu satışı bu oyuncuya açtıysa görünür;
/// ikisinden biri yoksa [offers] boştur ve arayüz Kristal sekmesini hiç
/// göstermez. Kristali sunucu verir: mağazanın imzalı kaydı `iap_claim` ile
/// gider, sunucu doğrular ve ekler, sonra satın alma mağazada kapatılır.
/// Arada bağlantı koparsa ya da gecikmeli ödeme uygulama kapalıyken
/// onaylanırsa kayıt, uygulama açılınca veya öne gelince yeniden gönderilir.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:kam_core/kam_core.dart';

import '../preview.dart';
import '../server/game_server.dart';
import 'billing.dart';
import 'play_billing.dart';

class CrystalOffer {
  const CrystalOffer(this.pack, this.price, {this.preview = false});

  final CrystalPack pack;

  /// Mağazanın verdiği, para birimi dahil fiyat.
  final String price;

  /// Deneme sürümünde satış açılmadan gösterilen örnek; alınamaz.
  final bool preview;
}

/// Onaylı fiyatlar (Murat 22 Ara), yalnız örnek gösterimde. Satışta fiyatı
/// mağaza verir.
const _previewPrices = {
  'kristal_1': '₺49,99',
  'kristal_2': '₺229,99',
  'kristal_3': '₺449,99',
  'kristal_4': '₺899,99',
};

enum CrystalNews { received, pending, failed }

class CrystalStore extends ChangeNotifier {
  CrystalStore._();

  static final CrystalStore instance = CrystalStore._();

  Billing? _billing;
  StreamSubscription<StoreEvent>? _sub;
  String _account = '';
  List<CrystalOffer> _offers = const [];
  String? _buying;
  AppLifecycleListener? _life;

  /// Sunucuya giden kayıtlar; aynı kayıt aynı anda iki kez gönderilmez.
  final _claiming = <String>{};

  /// "Ödemen bekliyor" haberi verilmiş kayıtlar; her açılışta yinelenmez.
  final _pendingTold = <String>{};
  final _news = StreamController<(CrystalNews, int)>.broadcast();

  List<CrystalOffer> get offers => _offers;

  /// Ödemeyi alan mağazanın adı.
  String get storeName =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'App Store' : 'Google Play';

  bool get open => _offers.isNotEmpty;

  /// Ödeme ekranı açık ya da kristali bekleyen paket.
  String? get buying => _buying;

  /// Ekranda gösterilecek haberler (gelen kristal sayısıyla).
  Stream<(CrystalNews, int)> get news => _news.stream;

  /// Hesap açılınca (ve değişince) çağrılır.
  Future<void> start(
    String account, {
    Billing? billing,
    bool preview = kPreview,
  }) async {
    if (_account == account) return;
    _account = account;
    _offers = const [];
    _buying = null;
    if (preview) {
      // Çağrı ekran çizilirken gelebilir; haber çizim bitince verilir.
      await null;
      _offers = [
        for (final p in crystalPacks)
          CrystalOffer(p, _previewPrices[p.id]!, preview: true),
      ];
      notifyListeners();
    }
    try {
      _billing = billing ?? _billing ?? createBilling();
      final b = _billing;
      if (b == null) return;
      await _sub?.cancel();
      _sub = b.events.listen(_onEvent, onError: (_) => _setBuying(null));
      final list = await b.products(crystalPackById.keys.toSet());
      if (list.isEmpty) return;
      final status = await GameServer.instance.call('iap_status', {
        'store': b.store,
      });
      if (_account != account) return;
      if (status.result['open'] == true) {
        final price = {for (final p in list) p.id: p.price};
        _offers = [
          for (final p in crystalPacks)
            if (price[p.id] case final v?) CrystalOffer(p, v),
        ];
        notifyListeners();
      }
      // Satış kapansa da önceden ödenmiş alımın kristali gelsin.
      _life ??= AppLifecycleListener(onResume: _recheck);
      await b.recheck();
    } catch (e) {
      debugPrint('Mağaza açılamadı: $e');
    }
  }

  /// Uygulama öne gelince: arada onaylanmış gecikmeli ödeme alınır.
  Future<void> _recheck() async {
    try {
      await _billing?.recheck();
    } catch (e) {
      debugPrint('Satın almalar okunamadı: $e');
    }
  }

  Future<void> buy(CrystalOffer o) async {
    if (_buying != null || o.preview) return;
    _setBuying(o.pack.id);
    try {
      if (await _billing!.buy(o.pack.id, _account)) return;
      // Ör. önceki alım kapanmamış: yeniden okunup kapatılır.
      await _billing!.recheck();
    } catch (e) {
      debugPrint('Satın alma başlamadı: $e');
    }
    _setBuying(null);
    _news.add((CrystalNews.failed, 0));
  }

  void _setBuying(String? id) {
    _buying = id;
    notifyListeners();
  }

  Future<void> _onEvent(StoreEvent e) async {
    switch (e.kind) {
      case StoreEventKind.canceled:
        _setBuying(null);
      case StoreEventKind.pending:
        _setBuying(null);
        if (_pendingTold.add(e.data)) _news.add((CrystalNews.pending, 0));
      case StoreEventKind.error:
        _setBuying(null);
        _news.add((CrystalNews.failed, 0));
      case StoreEventKind.paid:
        if (!_claiming.add(e.data)) return;
        try {
          await _claim(e);
        } finally {
          _claiming.remove(e.data);
        }
    }
  }

  Future<void> _claim(StoreEvent e) async {
    final r = await GameServer.instance.call('iap_claim', {
      'store': _billing!.store,
      'data': e.data,
      'signature': e.signature,
    });
    _setBuying(null);
    if (!r.ok) {
      debugPrint('Kristal verilemedi: ${r.error}');
      // Bu telefonda başka oyun hesabıyla alınmış: o hesap açılınca gelir.
      if (r.error != 'other_account') _news.add((CrystalNews.failed, 0));
      // Parası geri verilmiş alım ya da sınırı aşan ücretsiz TestFlight
      // denemesi hiç kristal vermez; her açılışta yeniden sorulmasın.
      if (const {'refunded', 'sandbox_limit'}.contains(r.error)) {
        await _close(e);
      }
      return;
    }
    final n = (r.result['crystals'] as num?)?.toInt() ?? 0;
    if (n > 0) _news.add((CrystalNews.received, n));
    await _close(e);
  }

  Future<void> _close(StoreEvent e) async {
    try {
      await _billing!.consume(e);
    } catch (err) {
      // Sonraki açılışta yeniden denenir; sunucu ikinci kez vermez.
      debugPrint('Satın alma kapatılamadı: $err');
    }
  }

  @visibleForTesting
  void debugReset() {
    _sub?.cancel();
    _sub = null;
    _life?.dispose();
    _life = null;
    _claiming.clear();
    _pendingTold.clear();
    _billing = null;
    _account = '';
    _offers = const [];
    _buying = null;
  }

  @visibleForTesting
  void debugSetOffers(List<CrystalOffer> v) {
    _offers = v;
    notifyListeners();
  }
}
