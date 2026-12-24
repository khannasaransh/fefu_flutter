import '../data/record_cloud.dart';

/// Google's own question about which account to use.
abstract interface class GoogleAccounts {
  /// Whether this device can ask it. Signing in is only offered where it can.
  bool get available;

  /// Null when the user changed their mind. Throws when Google could not do
  /// it. Nothing is sent to Google before this is called.
  Future<GoogleProof?> ask();

  /// Makes the device forget which account was used.
  Future<void> forget();
}

/// For devices without it, and builds without a client id (README.md).
class NoGoogleAccounts implements GoogleAccounts {
  const NoGoogleAccounts();

  @override
  bool get available => false;

  @override
  Future<GoogleProof?> ask() async => null;

  @override
  Future<void> forget() async {}
}
