/// Uygulama içi satın almanın uygulamadan görünen yüzü; testte sahtesi
/// takılır.
library;

/// Mağazadaki bir ürün: kimliği ve oyuncunun para biriminde fiyatı.
class StoreProduct {
  const StoreProduct({required this.id, required this.price});

  final String id;
  final String price;
}

enum StoreEventKind { paid, pending, canceled, error }

/// Mağazadan gelen satın alma haberi.
class StoreEvent {
  const StoreEvent(this.kind, {this.data = '', this.signature = '', this.raw});

  final StoreEventKind kind;

  /// Mağazanın imzalı kaydı ve imzası; sunucu bunları doğrular. Apple'da imza
  /// kaydın içindedir, [signature] boş kalır.
  final String data;
  final String signature;

  /// Mağaza kaydı ([Billing.consume] için).
  final Object? raw;
}

abstract class Billing {
  /// Sunucunun beklediği mağaza adı: google ya da apple.
  String get store;

  Stream<StoreEvent> get events;

  /// Mağazada satışta olan ürünler; mağaza yoksa boş.
  Future<List<StoreProduct>> products(Set<String> ids);

  /// Ödeme ekranını açar; sonuç [events]'ten gelir.
  Future<bool> buy(String id, String accountId);

  /// Verilmiş satın almayı kapatır (yeniden alınabilir olur).
  Future<void> consume(StoreEvent e);

  /// Kapanmamış satın almaları [events]'e yeniden yollar.
  Future<void> recheck();
}
