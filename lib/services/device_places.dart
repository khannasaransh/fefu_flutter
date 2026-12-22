import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../data/app_state.dart';
import 'air_api.dart';
import 'places.dart';
import 'zone_countries.dart';

class DevicePlaces implements PlaceFinder {
  const DevicePlaces(this._api);
  final AirApi _api;

  @override
  Future<List<Place>> search(String query) => _api.search(query);

  @override
  Future<Place?> current({required bool ask}) async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && ask) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return null;
      }
      final p = await _position(patient: ask);
      // Rounded to the grid cell at once, so nothing finer is ever stored.
      double coarse(double v) => double.parse(v.toStringAsFixed(1));
      final lat = coarse(p.latitude), lon = coarse(p.longitude);
      return Place(
        lat: lat,
        lon: lon,
        label: 'Your area',
        country: await _country(lat, lon),
      );
    } catch (e) {
      // Location is off, unsupported here (Linux) or too slow. The caller
      // offers the city search instead.
      debugPrint('No position: $e');
      return null;
    }
  }

  /// The two-letter code of the country at a position, or null when the lookup
  /// fails. A phone's own service (Google or Apple) does the lookup, so pass it
  /// the rounded position only.
  Future<String?> _country(double lat, double lon) async {
    final canLookUp =
        !kIsWeb &&
        switch (defaultTargetPlatform) {
          TargetPlatform.android ||
          TargetPlatform.iOS ||
          TargetPlatform.macOS => true,
          _ => false,
        };
    try {
      // Browsers, Windows and Linux have no such service, but their time zone
      // names the country. The language does not: English (US) is common far
      // outside the US.
      if (!canLookUp) {
        final zone = await FlutterTimezone.getLocalTimezone();
        return countryOfZone(zone.identifier);
      }
      final found = await Geocoding()
          .placemarkFromCoordinates(lat, lon)
          .timeout(const Duration(seconds: 5));
      final codes = found
          .map((p) => p.isoCountryCode?.toUpperCase())
          .nonNulls
          .where((code) => code.length == 2);
      return codes.firstOrNull;
    } catch (e) {
      debugPrint('No country: $e');
      return null;
    }
  }

  /// A position from masts and Wi-Fi comes quickly and is close enough for an
  /// 11 km grid. Phones without that service need GPS, which is slower, so it is
  /// only used while the user is waiting for an answer.
  Future<Position> _position({required bool patient}) async {
    Future<Position> fix(LocationAccuracy accuracy, int seconds) =>
        Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: accuracy,
            timeLimit: Duration(seconds: seconds),
          ),
        );
    try {
      return await fix(LocationAccuracy.low, patient ? 5 : 10);
    } catch (_) {
      // Browsers keep no last known position.
      final last = kIsWeb ? null : await Geolocator.getLastKnownPosition();
      if (last != null) return last;
      if (!patient) rethrow;
      return await fix(LocationAccuracy.high, 25);
    }
  }
}
