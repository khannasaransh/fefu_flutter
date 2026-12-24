import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

import '../data/record_cloud.dart';
import 'google_accounts.dart';

/// Google's account chooser on Android. The app uses only that part of the
/// google_sign_in package, because its web part loads a script from Google as
/// soon as the page opens (ADR-0044).
class DeviceGoogleAccounts implements GoogleAccounts {
  const DeviceGoogleAccounts(this._clientId);

  /// Of the server, not of the app: the proof is made for whoever checks it.
  final String _clientId;

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  bool get available => true;

  @override
  Future<GoogleProof?> ask() async {
    final random = Random.secure();
    final nonce = base64Url.encode([
      for (var i = 0; i < 32; i++) random.nextInt(256),
    ]);
    final google = GoogleSignInPlatform.instance;
    await google.init(
      InitParameters(
        serverClientId: _clientId,
        // Google sees only the hash. Supabase makes the same one to compare.
        nonce: sha256.convert(utf8.encode(nonce)).toString(),
      ),
    );
    try {
      final answer = await google.authenticate(const AuthenticateParameters());
      final token = answer.authenticationTokens.idToken;
      if (token == null) throw Exception('Google gave no proof');
      return (idToken: token, nonce: nonce);
    } on GoogleSignInException catch (e) {
      if (e.code != GoogleSignInExceptionCode.canceled) rethrow;
      // Android says the same when the app is not set up at Google.
      debugPrint('No Google account was chosen: $e');
      return null;
    }
  }

  @override
  Future<void> forget() =>
      GoogleSignInPlatform.instance.disconnect(const DisconnectParams());
}
