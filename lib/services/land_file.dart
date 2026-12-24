import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/land.dart';

/// The map that comes with the app, or null when it cannot be read: a missing
/// backdrop must never stop the lung from loading.
Future<LandMap?> loadLand() async {
  try {
    final map = LandMap(await rootBundle.load('assets/land.bin'));
    map.at(90, 179.9); // Its last spot, which fails if the file is not whole.
    return map;
  } catch (e) {
    debugPrint('No map of the land: $e');
    return null;
  }
}
