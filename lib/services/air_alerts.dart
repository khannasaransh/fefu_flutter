import '../data/notices.dart';

/// Bad-air alerts, which the server sends through Firebase (ADR-0045).
abstract interface class AirAlerts {
  /// Whether they can reach this device.
  bool get available;

  /// Gives the address for messages to this phone. Firebase does not know the
  /// phone before the first time.
  Future<String> turnOn();

  /// Lets Firebase forget the phone.
  Future<void> turnOff();

  /// Whenever the user taps one. The first can be the one that started the app.
  Stream<NoticeType> tapped();
}

/// For devices that they cannot reach.
class NoAirAlerts implements AirAlerts {
  const NoAirAlerts();
  @override
  bool get available => false;
  @override
  Future<String> turnOn() => throw UnsupportedError('No alerts here');
  @override
  Future<void> turnOff() async {}
  @override
  Stream<NoticeType> tapped() => const Stream.empty();
}
