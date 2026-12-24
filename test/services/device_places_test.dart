import 'dart:async';

import 'package:airapp_flutter/services/air_api.dart';
import 'package:airapp_flutter/services/device_places.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakePhone phone;
  const places = DevicePlaces(DevelopmentAirApi());

  setUp(() => GeolocatorPlatform.instance = phone = FakePhone());

  test('finds the rough area', () async {
    final here = await places.current(ask: true);
    expect((here!.lat, here.lon), (19.1, 72.9));
    expect(phone.questions, 0);
  });

  group('with location off', () {
    setUp(() => phone.locationOn = false);

    test('looking in the background asks nothing', () async {
      expect(await places.current(ask: false), isNull);
      expect(phone.questions, 0);
    });

    test(
      'asks someone who wants to be found, and takes no for an answer',
      () async {
        expect(await places.current(ask: true), isNull);
        expect(phone.questions, 1);
      },
    );

    test('finds the area after a yes', () async {
      phone.says = true;
      expect(await places.current(ask: true), isNotNull);
      expect(phone.questions, 1);
    });

    test('opens the settings for location', () async {
      await places.openSettings();
      expect(phone.opened, ['location']);
    });
  });

  group('with Google’s location service off', () {
    setUp(() => phone.googleOn = false);

    test(
      'looking in the background asks nothing, and still finds it',
      () async {
        expect(await places.current(ask: false), isNotNull);
        expect(phone.questions, 0);
      },
    );

    test('the phone’s own way needs no question', () async {
      expect(await places.current(ask: true), isNotNull);
      expect(phone.questions, 0);
    });
  });

  test('in the background, an old Android gives its last position', () async {
    phone.ownWayWorks = false;
    expect(await places.current(ask: false), isNotNull);
    expect(phone.questions, 0);
  });

  group('where only GPS works', () {
    setUp(() => phone.onlyGps = true);

    test('someone who waits is found', () async {
      expect(await places.current(ask: true), isNotNull);
    });

    test('is asked only once', () async {
      phone.googleOn = false;
      expect(await places.current(ask: true), isNull);
      expect(phone.questions, 1);
    });
  });

  test('without permission, opens the settings of the app', () async {
    phone.permission = LocationPermission.deniedForever;
    expect(await places.current(ask: true), isNull);
    await places.openSettings();
    expect(phone.opened, ['app']);
  });
}

/// An Android phone with Google’s location service, which asks by itself to be
/// switched on whenever the app wants a position from it.
class FakePhone extends GeolocatorPlatform {
  var permission = LocationPermission.whileInUse;
  var locationOn = true, googleOn = true;

  /// Before Android 12, the way without Google needs the exact position, which
  /// this app does not ask for.
  var ownWayWorks = true;

  /// No masts or Wi-Fi to go by. Only Google’s service starts GPS for an app
  /// that may not know the exact position.
  var onlyGps = false;

  /// The answer to the question.
  var says = false;
  var questions = 0;
  final opened = <String>[];

  static final _mumbai = Position(
    latitude: 19.0761,
    longitude: 72.8775,
    timestamp: DateTime(2026),
    accuracy: 1000,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async => permission;

  @override
  Future<bool> isLocationServiceEnabled() async => locationOn;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    if (locationSettings case AndroidSettings(forceLocationManager: true)) {
      if (!locationOn) throw const LocationServiceDisabledException();
      if (!ownWayWorks) throw const PermissionDeniedException('exact only');
      if (onlyGps) throw TimeoutException('nothing nearby');
      return _mumbai;
    }
    if (!locationOn || !googleOn) {
      questions++;
      if (!says) throw const LocationServiceDisabledException();
      locationOn = googleOn = true;
    }
    if (onlyGps && locationSettings!.accuracy != LocationAccuracy.high) {
      throw TimeoutException('nothing nearby');
    }
    return _mumbai;
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => locationOn && !ownWayWorks ? _mumbai : null;

  @override
  Future<bool> openAppSettings() async {
    opened.add('app');
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    opened.add('location');
    return true;
  }
}
