import 'dart:async';

import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

import 'billing.dart';

/// App Store (StoreKit 2). Kayıt, Apple'ın imzaladığı JWS'tir; sunucu
/// doğrular (supabase/functions/game/iap_apple.ts).
class AppleBilling implements Billing {
  final InAppPurchase _iap = InAppPurchase.instance;
  final Map<String, ProductDetails> _details = {};
  final _unfinished = StreamController<StoreEvent>.broadcast();

  @override
  String get store => 'apple';

  @override
  late final Stream<StoreEvent> events = _merge();

  Stream<StoreEvent> _merge() {
    StreamSubscription<StoreEvent>? a, b;
    late final StreamController<StoreEvent> out;
    out = StreamController<StoreEvent>.broadcast(
      onListen: () {
        a = _iap.purchaseStream
            .expand((list) => list)
            .map(_event)
            .listen(out.add, onError: out.addError);
        b = _unfinished.stream.listen(out.add);
      },
      onCancel: () async {
        await a?.cancel();
        await b?.cancel();
      },
    );
    return out.stream;
  }

  static StoreEvent _event(PurchaseDetails p) => switch (p.status) {
    PurchaseStatus.canceled => const StoreEvent(StoreEventKind.canceled),
    PurchaseStatus.pending => const StoreEvent(StoreEventKind.pending),
    PurchaseStatus.error => const StoreEvent(StoreEventKind.error),
    PurchaseStatus.purchased || PurchaseStatus.restored => _paid(
      p.purchaseID,
      p.verificationData.serverVerificationData,
    ),
  };

  static StoreEvent _paid(String? id, String? jws) =>
      id == null || jws == null || jws.isEmpty
      ? const StoreEvent(StoreEventKind.error)
      : StoreEvent(StoreEventKind.paid, data: jws, raw: id);

  @override
  Future<List<StoreProduct>> products(Set<String> ids) async {
    if (!await _iap.isAvailable()) return const [];
    final r = await _iap.queryProductDetails(ids);
    for (final d in r.productDetails) {
      _details[d.id] = d;
    }
    return [
      for (final d in r.productDetails) StoreProduct(id: d.id, price: d.price),
    ];
  }

  @override
  Future<bool> buy(String id, String accountId) async {
    try {
      return await _iap.buyConsumable(
        purchaseParam: PurchaseParam(
          productDetails: _details[id]!,
          // Apple UUID ister; oyuncu kimliği zaten UUID.
          applicationUserName: accountId,
        ),
      );
    } on PlatformException catch (e) {
      // Aynı paketin kapanmamış alımı var: [recheck] onu yeniden yollar.
      if (e.code == 'storekit_duplicate_product_object') return false;
      rethrow;
    }
  }

  /// Eklenti, kapanmış bir alımı yeniden kapatırken hiç cevap vermez; süre
  /// sınırı onun için.
  @override
  Future<void> consume(StoreEvent e) => SK2Transaction.finish(
    int.parse(e.raw! as String),
  ).timeout(const Duration(seconds: 10));

  /// restorePurchases tüketilen ürünleri (kristal) getirmez; kapanmamış
  /// alımlar ayrıca okunur.
  @override
  Future<void> recheck() async {
    for (final t in await SK2Transaction.unfinishedTransactions()) {
      _unfinished.add(_paid(t.id, t.receiptData));
    }
  }
}
