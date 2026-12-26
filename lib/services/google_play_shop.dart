import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../data/purchases.dart';
import 'lung_shop.dart';

/// Google Play. Our server confirms each payment there, so nothing is confirmed
/// or used up on the phone.
class GooglePlayShop implements LungShop {
  GooglePlayShop([InAppPurchase? play])
    : _play = play ?? InAppPurchase.instance {
    _play.purchaseStream.listen(_heard);
  }

  final InAppPurchase _play;
  final _late = StreamController<void>.broadcast();

  /// The payment screen that is open now.
  Completer<Payment>? _paying;

  @override
  String get store => 'google';
  @override
  bool get available => true;

  @override
  Stream<void> get paidLate => _late.stream;

  void _heard(List<PurchaseDetails> heard) {
    final paying = _paying;
    if (paying == null || paying.isCompleted) {
      if (heard.any((p) => p.productID.isNotEmpty)) _late.add(null);
      return;
    }
    // It says nothing about the item when the user went back.
    paying.complete(switch (heard.firstOrNull) {
      PurchaseDetails(status: PurchaseStatus.canceled) => Payment.cancelled,
      PurchaseDetails(status: PurchaseStatus.pending) => Payment.waiting,
      PurchaseDetails(status: PurchaseStatus.purchased) ||
      PurchaseDetails(status: PurchaseStatus.restored) => Payment.paid,
      // Our server finds out whose it is.
      PurchaseDetails(:final error?)
          when error.message == '${BillingResponse.itemAlreadyOwned}' =>
        Payment.paid,
      _ => Payment.failed,
    });
  }

  @override
  Future<Map<LungItem, String>> prices() async => {
    for (final MapEntry(key: item, value: product)
        in (await _products()).entries)
      item: product.price,
  };

  Future<Map<LungItem, ProductDetails>> _products() async {
    final answer = await _play
        .queryProductDetails({for (final item in LungItem.values) item.id})
        .timeout(storePatience);
    final missing = {...answer.notFoundIDs}..remove(LungItem.gift.id);
    if (answer.error != null || missing.isNotEmpty) {
      throw Exception(
        'Google Play has no prices: '
        '${answer.error?.message ?? 'it does not know $missing'}',
      );
    }
    return {
      for (final product in answer.productDetails)
        ?LungItem.byId(product.id): product,
    };
  }

  @override
  Future<Payment> buy(LungItem item) async {
    final product = (await _products())[item];
    if (product == null) return Payment.failed;
    final paying = _paying = Completer();
    try {
      final isOpen = await _play.buyConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
        autoConsume: false,
      );
      return isOpen ? await paying.future : Payment.failed;
    } finally {
      _paying = null;
    }
  }

  @override
  Future<bool> startTrial() async => true;

  @override
  Future<List<StoreClaim>> payments() async {
    final answer = await _play
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
        .queryPastPurchases()
        .timeout(storePatience);
    if (answer.error case final error?) {
      throw Exception('Google Play knows no payments: ${error.message}');
    }
    return [
      for (final p in answer.pastPurchases)
        if (LungItem.byId(p.productID) case final item?)
          StoreClaim(
            store: store,
            item: item,
            token: p.verificationData.serverVerificationData,
          ),
    ];
  }

  @override
  Future<void> finish(List<StoreClaim> claims) async {}
}
