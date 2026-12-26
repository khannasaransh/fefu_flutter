import 'dart:async';

import 'package:airapp_flutter/data/purchases.dart';
import 'package:airapp_flutter/services/google_play_shop.dart';
import 'package:airapp_flutter/services/lung_shop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';

/// Google Play as its plugin shows it.
class _Play implements InAppPurchase {
  final heard = StreamController<List<PurchaseDetails>>();
  var missing = const <String>[];
  var opened = <String>[];

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => heard.stream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(
        productDetails: [
          for (final id in ids)
            if (!missing.contains(id))
              ProductDetails(
                id: id,
                title: id,
                description: '',
                price: 'price of $id',
                rawPrice: 1,
                currencyCode: 'INR',
              ),
        ],
        notFoundIDs: missing,
      );

  @override
  Future<bool> buyConsumable({
    required PurchaseParam purchaseParam,
    bool autoConsume = true,
  }) async {
    expect(autoConsume, isFalse, reason: 'our server does that');
    opened.add(purchaseParam.productDetails.id);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PurchaseDetails _said(PurchaseStatus status, {String id = '', String? error}) =>
    PurchaseDetails(
        productID: id,
        verificationData: PurchaseVerificationData(
          localVerificationData: '',
          serverVerificationData: 'token',
          source: 'google_play',
        ),
        transactionDate: null,
        status: status,
      )
      ..error = error == null
          ? null
          : IAPError(source: 'google_play', code: 'x', message: error);

void main() {
  late _Play play;
  late GooglePlayShop shop;
  setUp(() => shop = GooglePlayShop(play = _Play()));

  test('gives the prices in the words of the store', () async {
    final prices = await shop.prices();
    expect(prices.keys, LungItem.values);
    expect(prices[LungItem.later], 'price of lung_more');
  });

  test('has no prices while an item is missing', () async {
    play.missing = ['lung_3'];
    await expectLater(shop.prices(), throwsException);
    // Lungs are sold without gifts.
    play.missing = ['lung_gift'];
    expect((await shop.prices()).keys, LungItem.own);
    expect(await shop.buy(LungItem.gift), Payment.failed);
  });

  for (final (what, said, payment) in [
    ('paid', _said(PurchaseStatus.purchased, id: 'lung_2'), Payment.paid),
    ('waits', _said(PurchaseStatus.pending, id: 'lung_2'), Payment.waiting),
    ('went back', _said(PurchaseStatus.canceled), Payment.cancelled),
    ('was refused', _said(PurchaseStatus.error, error: 'x'), Payment.failed),
    (
      'has it already',
      _said(PurchaseStatus.error, error: '${BillingResponse.itemAlreadyOwned}'),
      Payment.paid,
    ),
  ]) {
    test('says when the user $what', () async {
      final paying = shop.buy(LungItem.second);
      await pumpEventQueue();
      expect(play.opened, ['lung_2']);
      play.heard.add([said]);
      expect(await paying, payment);
    });
  }

  test('tells of a payment that nobody waited for', () async {
    final late = expectLater(shop.paidLate, emits(null));
    play.heard.add([_said(PurchaseStatus.purchased, id: 'lung_1')]);
    await late;
  });
}
