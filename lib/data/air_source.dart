/// Where hourly PM2.5 comes from.
abstract interface class AirSource {
  /// PM2.5 (µg/m³) by hours since the epoch, for the UTC days [fromDay] to
  /// [toDay] inclusive. Hours without data are left out.
  Future<Map<int, double>> hourly(
    String cell, {
    required int fromDay,
    required int toDay,
  });
}
