import '../data/app_state.dart';

abstract interface class PlaceFinder {
  /// The device's coarse position, or null when it is unavailable or refused.
  /// Its country is null when that could not be looked up.
  /// Shows the permission question only when [ask] is true.
  Future<Place?> current({required bool ask});

  Future<List<Place>> search(String query);
}
