import 'package:firebase_app_installations/firebase_app_installations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../data/notices.dart';
import '../firebase_options.dart';
import '../ui/words.dart';
import 'air_alerts.dart';
import 'air_api.dart';

/// On Android, and on an iPhone once its push key is set up (README.md). The
/// phone shows the message itself, also while the app is closed.
class DeviceAirAlerts implements AirAlerts {
  static bool get supported =>
      !kIsWeb &&
      switch (defaultTargetPlatform) {
        TargetPlatform.android => true,
        TargetPlatform.iOS => const bool.fromEnvironment('IPHONE_ALERTS'),
        _ => false,
      };

  /// Sends nothing yet: the manifest and Info.plist keep Firebase from asking
  /// for an address by itself.
  late final Future<void> _ready = Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  @override
  bool get available => supported;

  @override
  Future<String> turnOn() async {
    await _ready;
    // Android shows a message only under a channel that is there already.
    await FlutterLocalNotificationsPlugin()
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          AndroidNotificationChannel(
            // The server uses this name (supabase/functions/alerts).
            NoticeType.air.name,
            noticeTypeName(NoticeType.air),
          ),
        );
    // Told each time, also when Firebase knew the phone already.
    final address = FirebaseMessaging.instance.onRegistered.first;
    await FirebaseMessaging.instance.register();
    return address.timeout(serverPatience);
  }

  @override
  Future<void> turnOff() async {
    await _ready;
    await FirebaseMessaging.instance.unregister();
    // The address itself, which Firebase would keep otherwise.
    await FirebaseInstallations.instance.delete();
  }

  @override
  Stream<NoticeType> tapped() async* {
    await _ready;
    final start = await FirebaseMessaging.instance.getInitialMessage();
    if (start != null) yield* _typeOf(start);
    yield* FirebaseMessaging.onMessageOpenedApp.asyncExpand(_typeOf);
  }

  Stream<NoticeType> _typeOf(RemoteMessage message) => Stream.fromIterable([
    ?NoticeType.values.asNameMap()[message.data['type']],
  ]);
}
