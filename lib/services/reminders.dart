abstract interface class Reminders {
  /// Whether this device can notify while the app is closed.
  bool get available;

  /// Returns whether notifications may be shown.
  Future<bool> askPermission();

  /// Replaces every planned evening check-in with these.
  Future<void> plan(List<DateTime> evenings);
}

/// For platforms that cannot notify while the app is closed.
class NoReminders implements Reminders {
  const NoReminders();
  @override
  bool get available => false;
  @override
  Future<bool> askPermission() async => false;
  @override
  Future<void> plan(List<DateTime> evenings) async {}
}
