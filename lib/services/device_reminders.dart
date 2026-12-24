import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/notices.dart';
import '../ui/words.dart';
import 'reminders.dart';

/// Notifications on Android and iOS, planned on the phone itself.
class DeviceReminders implements Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  late final Future<void> _ready = _setUp();

  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  bool get available => supported;

  Future<void> _setUp() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notification'),
        // Asked for later, with an explanation.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();
  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation();

  @override
  Future<bool> allowed() async {
    await _ready;
    return await _android?.areNotificationsEnabled() ??
        (await _ios?.checkPermissions())?.isEnabled ??
        false;
  }

  @override
  Future<bool> askPermission() async {
    await _ready;
    return await _android?.requestNotificationsPermission() ??
        await _ios?.requestPermissions(alert: true, sound: true) ??
        false;
  }

  @override
  Future<void> openSettings() async {
    await _ready;
    await _plugin.openAppNotificationSettings();
  }

  @override
  Future<void> plan(List<Notice> notices) async {
    await _ready;
    await _plugin.cancelAll();
    for (final (id, notice) in notices.indexed) {
      final (title, body) = noticeWords(notice);
      final (channel, name) = switch (notice.type) {
        NoticeType.eveningCheck => ('evening', 'Evening check-in'),
        NoticeType.milestone => ('milestones', 'Milestones'),
      };
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        // An exact moment, so the device's zone name is not needed. Android
        // can report names the time zone database does not know.
        scheduledDate: tz.TZDateTime.from(notice.at, tz.UTC),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(channel, name),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
