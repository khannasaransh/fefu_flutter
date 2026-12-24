import '../data/notices.dart';

abstract interface class Reminders {
  /// Whether this device can notify while the app is closed.
  bool get available;

  /// Whether the user lets the app notify, without asking.
  Future<bool> allowed();

  /// Returns whether notifications may be shown.
  Future<bool> askPermission();

  /// Opens the device's own settings for this app's notifications. After a
  /// clear no, the system does not ask again, and this is the only way.
  Future<void> openSettings();

  /// The type of each notification that the user taps. The first can be the one
  /// that started the app.
  Stream<NoticeType> tapped();

  /// Replaces every planned notification with these.
  Future<void> plan(List<Notice> notices);
}

/// For platforms that cannot notify while the app is closed.
class NoReminders implements Reminders {
  const NoReminders();
  @override
  bool get available => false;
  @override
  Future<bool> allowed() async => false;
  @override
  Future<bool> askPermission() async => false;
  @override
  Future<void> openSettings() async {}
  @override
  Stream<NoticeType> tapped() => const Stream.empty();
  @override
  Future<void> plan(List<Notice> notices) async {}
}
