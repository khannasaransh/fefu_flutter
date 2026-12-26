import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

import '../data/purchases.dart';
import 'lung_shop.dart';

/// Apple's App Store.
class AppStoreShop implements LungShop {
  AppStoreShop() {
    // Listening also makes the store repeat what is not finished yet.
    InAppPurchase.instance.purchaseStream.listen((heard) {
      if (!_isPaying && heard.any((p) => LungItem.byId(p.productID) != null)) {
        _late.add(null);
      }
    });
  }

  static const _trial = 'trial_7_days';
  final _late = StreamController<void>.broadcast();
  var _isPaying = false;

  @override
  String get store => 'apple';
  @override
  bool get available => true;

  @override
  Stream<void> get paidLate => _late.stream;

  @override
  Future<Map<LungItem, String>> prices() async {
    final products = await SK2Product.products([
      for (final item in LungItem.values) item.id,
    ]).timeout(storePatience);
    final prices = {
      for (final p in products) ?LungItem.byId(p.id): p.displayPrice,
    };
    if (!LungItem.own.every(prices.containsKey)) {
      throw Exception('The App Store does not know every lung');
    }
    return prices;
  }

  @override
  Future<Payment> buy(LungItem item) => _buy(item.id);

  Future<Payment> _buy(String id) async {
    _isPaying = true;
    try {
      return switch (await SK2Product.purchase(id)) {
        SK2ProductPurchaseResult.success => Payment.paid,
        SK2ProductPurchaseResult.pending => Payment.waiting,
        SK2ProductPurchaseResult.userCancelled => Payment.cancelled,
        SK2ProductPurchaseResult.unverified => Payment.failed,
      };
    } on PlatformException catch (e) {
      // Paid before, and not finished yet: our server sorts it out.
      if (e.code == 'storekit_duplicate_product_object') return Payment.paid;
      rethrow;
    } finally {
      _isPaying = false;
    }
  }

  @override
  Future<bool> startTrial() async {
    final known = await SK2Transaction.transactions();
    if (known.any((t) => t.productId == _trial)) return true;
    if (await _buy(_trial) != Payment.paid) return false;
    for (final t in await SK2Transaction.unfinishedTransactions()) {
      if (t.productId == _trial) await SK2Transaction.finish(int.parse(t.id));
    }
    return true;
  }

  @override
  Future<List<StoreClaim>> payments() async {
    final known = {
      for (final t in [
        ...await SK2Transaction.transactions(),
        ...await SK2Transaction.unfinishedTransactions(),
      ])
        t.id: t,
    };
    return [
      for (final t in known.values)
        if (LungItem.byId(t.productId) case final item?)
          StoreClaim(
            store: store,
            item: item,
            token: t.id,
            // To the millisecond, as our server gets it from Apple.
            at:
                ((jsonDecode(t.jsonRepresentation!) as Map)['purchaseDate']
                        as num)
                    .round(),
          ),
    ];
  }

  @override
  Future<void> finish(List<StoreClaim> claims) async {
    final done = {for (final c in claims) c.token};
    for (final t in await SK2Transaction.unfinishedTransactions()) {
      if (done.contains(t.id)) await SK2Transaction.finish(int.parse(t.id));
    }
  }
}
