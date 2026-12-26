import 'database.dart';
import 'purchases.dart';

/// What Google hands over for one sign-in. The server checks with Google's own
/// keys that it is real, and with the nonce that it was made for this sign-in.
typedef GoogleProof = ({String idToken, String nonce});

/// The Google account that a user signed in with, as the server keeps it.
class GoogleAccount {
  const GoogleAccount({this.email, this.name, this.stored = const {}});
  final String? email, name;

  /// All that Google passed on about the user, for the export.
  final Map<String, dynamic> stored;
}

/// The user's records in the backend. Records never change once written, so
/// pushing one that is already there must do nothing.
abstract interface class RecordCloud {
  /// The account the user has on this device, or null while there is none.
  String? get accountId;

  /// The Google account that opens it, or null while it is a hidden one.
  GoogleAccount? get google;

  /// Gives [accountId], after making a hidden account if there is none.
  Future<String> connect();

  /// Both name the account that is meant and fail for any other, because the
  /// device can lose its account at any moment.
  Future<void> push(String account, List<RecordRow> records);
  Future<List<RecordRow>> pull(String account);

  /// Has bad-air alerts sent to the phone with this address, but not on
  /// [fullDays]. Gives the last day it got one.
  Future<int?> keepAlerts(String address, List<int> fullDays);
  Future<void> stopAlerts(String address);

  /// Has the server check with the stores what the user paid for, and remember
  /// what became of it. [take] also brings back what counts for another
  /// account, which then loses it. [code] is that of a gift, or the one that
  /// brings a gifted lung back.
  Future<PurchaseAnswer> settlePurchases(
    List<StoreClaim> claims,
    List<HeldPurchase> held, {
    required bool take,
    String? payingAt,
    String? code,
  });

  /// Lets this Google account open the hidden one, whose id stays the same.
  /// False, and nothing changed, when it opens an account already.
  Future<bool> linkGoogle(GoogleProof proof);

  /// The account that this Google account opens, beside the one on this device.
  /// [close] it in the end.
  Future<RecordCloud> open(GoogleProof proof);

  /// Makes the account of [other] the one on this device.
  Future<void> become(covariant RecordCloud other);
  Future<void> close();

  /// Forgets the account on this device. It stays on the server.
  Future<void> leave();

  /// Deletes the user's account and with it every record, all or nothing. The
  /// account cannot be named, so it is never someone else's (ADR-0042).
  Future<void> deleteAccount();
}
