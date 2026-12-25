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
        // The server looks for this name (supabase/functions/alerts).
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

  @override
  bool get hasSettings =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> openSettings() async {
    try {
      final permission = await Geolocator.checkPermission();
      final allowed =
          permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
      await (allowed
          ? Geolocator.openLocationSettings()
          : Geolocator.openAppSettings());
    } catch (e) {
      debugPrint('No settings: $e');
    }
  }

  /// A position from masts and Wi-Fi comes quickly and is close enough for an
  /// 11 km grid. Phones without that service need GPS, which is slower, so it is
  /// only used while the user is waiting for an answer.
  ///
  /// On Android, only Google's location service starts GPS for an app that may
  /// not know the exact position. But when it is off, it asks to be switched on.
  /// Closing that question brings the app back to the front, which looks for the
  /// position again. So only a user who is waiting may see it, and only once.
  Future<Position> _position({required bool patient}) async {
    try {
      return await _fix(LocationAccuracy.low, patient ? 5 : 10, mayAsk: false);
    } catch (_) {
      // Browsers keep no last known position.
      final last = kIsWeb ? null : await Geolocator.getLastKnownPosition();
      if (last != null) return last;
      if (!patient) rethrow;
      final on = await Geolocator.isLocationServiceEnabled();
      // Reading the question takes time too.
      return await _fix(LocationAccuracy.high, on ? 25 : 60, mayAsk: true);
    }
  }

  Future<Position> _fix(
    LocationAccuracy accuracy,
    int seconds, {
    required bool mayAsk,
  }) {
    final limit = Duration(seconds: seconds);
    return Geolocator.getCurrentPosition(
      locationSettings:
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? AndroidSettings(
              accuracy: accuracy,
              timeLimit: limit,
              forceLocationManager: !mayAsk,
            )
          : LocationSettings(accuracy: accuracy, timeLimit: limit),
    );
  }
}
