import '../data/app_state.dart';

abstract interface class PlaceFinder {
  /// The device's coarse position, or null when it is unavailable or refused.
  /// Its country is null when that could not be looked up.
  /// Shows questions only when [ask] is true.
  Future<Place?> current({required bool ask});

  /// Whether the user allows it in a browser, page by page.
  bool get isBrowser;

  /// Whether [openSettings] works here.
  bool get hasSettings;

  /// Opens the settings that keep the position from being found.
  Future<void> openSettings();

  Future<List<Place>> search(String query);
}
