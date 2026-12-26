import '../data/purchases.dart';

/// Some phones have no store at all, and then nothing ever answers.
const storePatience = Duration(seconds: 20);

/// How asking the store for money ended.
enum Payment {
  paid,

  /// For example cash at a shop, or a parent who has to agree. It can still
  /// arrive after days.
  waiting,
  cancelled,
  failed,
}

/// The store on this phone: Google Play or the App Store. It only takes the
/// money. What was paid counts once our server has checked it (ADR-0052).
abstract interface class LungShop {
  /// What our server calls it: "google" or "apple".
  String get store;

  /// Whether this version of the app sells lungs.
  bool get available;

  /// In the user's currency, as the store writes them. Throws when the store
  /// cannot be reached, or does not know one of them. Only the gift may be
  /// missing: lungs are sold without it.
  Future<Map<LungItem, String>> prices();

  /// Shows the store's own payment screen.
  Future<Payment> buy(LungItem item);

  /// Apple wants a free trial to be an item in its store, too. False when the
  /// user did not agree there. Google asks for nothing.
  Future<bool> startTrial();

  /// All that this store account has paid for, as far as the phone knows, also
  /// what the money is still missing for. Throws when that is not known.
  Future<List<StoreClaim>> payments();

  /// Something was paid that [buy] did not wait for.
  Stream<void> get paidLate;

  /// Tells the store that our server knows of these. Until then it repeats them
  /// at each start.
  Future<void> finish(List<StoreClaim> claims);
}

/// For builds that sell nothing: a new lung is free there.
class NoLungShop implements LungShop {
  const NoLungShop();

  @override
  String get store => '';
  @override
  bool get available => false;
  @override
  Future<Map<LungItem, String>> prices() async => const {};
  @override
  Future<Payment> buy(LungItem item) async => Payment.failed;
  @override
  Future<bool> startTrial() async => true;
  @override
  Future<List<StoreClaim>> payments() async => const [];
  @override
  Stream<void> get paidLate => const Stream.empty();
  @override
  Future<void> finish(List<StoreClaim> claims) async {}
}
