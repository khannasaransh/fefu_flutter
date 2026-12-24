import 'dart:convert';

import 'package:airapp_flutter/services/device_google_accounts.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

/// Google's part of the phone.
class _FakeGoogle extends GoogleSignInPlatform {
  final started = <InitParameters>[];
  GoogleSignInExceptionCode? problem;
  String? token = 'proof';

  @override
  Future<void> init(InitParameters params) async => started.add(params);

  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    if (problem case final code?) throw GoogleSignInException(code: code);
    return AuthenticationResults(
      user: const GoogleSignInUserData(email: 'ann@example.com', id: '1'),
      authenticationTokens: AuthenticationTokenData(idToken: token),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeGoogle google;
  const accounts = DeviceGoogleAccounts('1-a.apps.googleusercontent.com');
  setUp(() => GoogleSignInPlatform.instance = google = _FakeGoogle());

  test('says nothing to Google until it is asked for an account', () async {
    expect(google.started, isEmpty);
    await accounts.ask();
    expect(
      google.started.single.serverClientId,
      '1-a.apps.googleusercontent.com',
    );
  });

  test('ties each proof to one sign-in', () async {
    final first = await accounts.ask(), second = await accounts.ask();
    expect(first!.idToken, 'proof');
    expect(first.nonce, isNot(second!.nonce));
    expect(
      google.started.first.nonce,
      '${sha256.convert(utf8.encode(first.nonce))}',
    );
  });

  test('gives nothing when the user cancels', () async {
    google.problem = GoogleSignInExceptionCode.canceled;
    expect(await accounts.ask(), isNull);
  });

  test('says when it did not work', () async {
    google.problem = GoogleSignInExceptionCode.unknownError;
    await expectLater(accounts.ask(), throwsException);
    google
      ..problem = null
      ..token = null;
    await expectLater(accounts.ask(), throwsException);
  });

  test('is not offered on other systems', () {
    expect(DeviceGoogleAccounts.supported, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(DeviceGoogleAccounts.supported, isFalse);
  });
}
