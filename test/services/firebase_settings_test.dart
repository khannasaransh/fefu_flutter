import 'dart:convert';
import 'dart:io';

import 'package:airapp_flutter/firebase_options.dart';
import 'package:flutter_test/flutter_test.dart';

/// The settings files come from Firebase and are read by three different
/// builds. If they disagree, reports of one phone end up somewhere else.
void main() {
  const project = 'fefu-37eaf', appId = 'com.app.fefu';
  String read(String path) => File(path).readAsStringSync();

  /// The value of [name] in an Apple settings file.
  String? plist(String path, String name) {
    return RegExp(
      '<key>$name</key>\\s*<string>([^<]*)',
    ).firstMatch(read(path))?.group(1);
  }

  test('Android belongs to the project, under the app’s id', () {
    final settings =
        jsonDecode(read('android/app/google-services.json'))
            as Map<String, dynamic>;
    final app = (settings['client'] as List).single as Map<String, dynamic>;
    final info = app['client_info'] as Map<String, dynamic>;
    expect((settings['project_info'] as Map)['project_id'], project);
    expect((info['android_client_info'] as Map)['package_name'], appId);
    expect(info['mobilesdk_app_id'], DefaultFirebaseOptions.android.appId);
    expect(DefaultFirebaseOptions.android.projectId, project);
    expect(
      read('android/app/build.gradle.kts'),
      contains('applicationId = "$appId"'),
    );
  });

  test('the iPhone belongs to the project, under the app’s id', () {
    const file = 'ios/Runner/GoogleService-Info.plist';
    expect(plist(file, 'PROJECT_ID'), project);
    expect(plist(file, 'BUNDLE_ID'), appId);
    expect(plist(file, 'GOOGLE_APP_ID'), DefaultFirebaseOptions.ios.appId);
    expect(DefaultFirebaseOptions.ios.iosBundleId, appId);
    final xcode = read('ios/Runner.xcodeproj/project.pbxproj');
    expect(xcode, contains('PRODUCT_BUNDLE_IDENTIFIER = $appId;'));
    expect(xcode, contains('GoogleService-Info.plist in Resources'));
  });

  test('Firebase does not get to know a phone by itself', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');
    final plist = read('ios/Runner/Info.plist');
    for (final name in [
      'firebase_messaging_auto_init_enabled',
      'firebase_analytics_collection_enabled',
    ]) {
      expect(
        manifest,
        contains(RegExp('android:name="$name"\\s+android:value="false"')),
      );
    }
    for (final name in [
      'FirebaseMessagingAutoInitEnabled',
      'FIREBASE_ANALYTICS_COLLECTION_ENABLED',
    ]) {
      expect(plist, contains(RegExp('<key>$name</key>\\s*<false/>')));
    }
  });

  test('the app reads no advertising ID and offers nothing for ads', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');
    for (final permission in [
      'com.google.android.gms.permission.AD_ID',
      'android.permission.ACCESS_ADSERVICES_AD_ID',
      'android.permission.ACCESS_ADSERVICES_ATTRIBUTION',
    ]) {
      expect(
        manifest,
        contains(RegExp('android:name="$permission"\\s+tools:node="remove"')),
      );
    }
    for (final name in [
      'google_analytics_adid_collection_enabled',
      'google_analytics_default_allow_ad_personalization_signals',
    ]) {
      expect(
        manifest,
        contains(RegExp('android:name="$name"\\s+android:value="false"')),
      );
    }
    for (final name in [
      'GOOGLE_ANALYTICS_DEFAULT_ALLOW_AD_PERSONALIZATION_SIGNALS',
      'GOOGLE_ANALYTICS_REGISTRATION_WITH_AD_NETWORK_ENABLED',
    ]) {
      expect(
        read('ios/Runner/Info.plist'),
        contains(RegExp('<key>$name</key>\\s*<false/>')),
      );
    }
  });
}
