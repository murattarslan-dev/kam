import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'apple_billing.dart';
import 'billing.dart';

Billing? createBilling() => switch (defaultTargetPlatform) {
  TargetPlatform.android => PlayBilling(),
  TargetPlatform.iOS => AppleBilling(),
  _ => null,
};

class PlayBilling implements Billing {
  final InAppPurchase _iap = InAppPurchase.instance;
  final Map<String, ProductDetails> _details = {};

  @override
  String get store => 'google';

  @override
  late final Stream<StoreEvent> events = _iap.purchaseStream
      .expand((list) => list)
      .map(_event);

  static StoreEvent _event(PurchaseDetails p) {
    if (p.status == PurchaseStatus.canceled) {
      return const StoreEvent(StoreEventKind.canceled);
    }
    if (p is! GooglePlayPurchaseDetails || p.status == PurchaseStatus.error) {
      return const StoreEvent(StoreEventKind.error);
    }
    final w = p.billingClientPurchase;
    // Yeniden okunan kayıtta status hep "restored"; gerçek durum buradadır.
    return StoreEvent(
      switch (w.purchaseState) {
        PurchaseStateWrapper.purchased => StoreEventKind.paid,
        PurchaseStateWrapper.pending => StoreEventKind.pending,
        PurchaseStateWrapper.unspecified_state => StoreEventKind.error,
      },
      data: w.originalJson,
      signature: w.signature,
      raw: p,
    );
  }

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
  Future<bool> buy(String id, String accountId) => _iap.buyConsumable(
    purchaseParam: PurchaseParam(
      productDetails: _details[id]!,
      applicationUserName: accountId,
    ),
    // Önce sunucu kristali verir, sonra [consume] kapatır.
    autoConsume: false,
  );

  @override
  Future<void> consume(StoreEvent e) async {
    await _iap
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
        .consumePurchase(e.raw! as PurchaseDetails);
  }

  @override
  Future<void> recheck() => _iap.restorePurchases();
}
