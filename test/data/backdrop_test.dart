import 'dart:io';
import 'dart:typed_data';

import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/data/land.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

const mumbai = Place(lat: 19.07283, lon: 72.88261, label: 'Mumbai');

void main() {
  // The map that comes with the app.
  final map = LandMap(
    ByteData.sublistView(File('assets/land.bin').readAsBytesSync()),
  );
  final winterNight = DateTime.utc(2026, 1, 10, 22);

  Backdrop at(double lat, double lon, {DateTime? now}) => backdropFor(
    Place(lat: lat, lon: lon, label: 'Here'),
    now ?? DateTime.utc(2026, 3, 1, 10),
    map,
  );

  group('auto picks', () {
    // Positions as the city search gives them.
    for (final (backdrop, places) in const [
      (
        Backdrop.coast,
        {
          'Mumbai': (19.07283, 72.88261),
          'Chennai': (13.08784, 80.27847),
          'New York': (40.71427, -74.00597),
          'Tromsø by day': (69.6489, 18.95508),
          'Malé, on a tiny island': (4.17521, 73.50916),
          'Suva, near the date line': (-18.14161, 178.44149),
          'Taveuni, across the date line': (-16.85, -179.95),
        },
      ),
      (
        Backdrop.mountains,
        {
          'Leh': (34.16504, 77.58402),
          'Shimla': (31.10442, 77.16662),
          'Zermatt': (46.02126, 7.749),
          'Kathmandu': (27.70169, 85.3206),
          'La Paz': (-16.5, -68.15),
        },
      ),
      (
        Backdrop.city,
        {
          'Delhi': (28.65195, 77.23149),
          'Gurugram, beside Delhi': (28.4601, 77.02635),
          'Bengaluru': (12.97194, 77.59369),
          'Kolkata': (22.56263, 88.36304),
          'London': (51.50853, -0.12574),
          'Johannesburg, high but flat': (-26.20227, 28.04363),
          'Kampala, high beside a deep lake': (0.31628, 32.58219),
          // As a phone in the middle of it gives them.
          'Chicago, on its lake': (41.9, -87.6),
          'Toronto, on its lake': (43.6, -79.4),
        },
      ),
      (
        Backdrop.meadow,
        {
          'Sevagram, a village inland': (20.735, 78.6625),
          'Ajmer, a smaller city': (26.4499, 74.63916),
          'Fairbanks by day': (64.83778, -147.71639),
        },
      ),
    ]) {
      for (final MapEntry(key: name, value: (lat, lon)) in places.entries) {
        // Fairbanks and Suva are half a day away from the others.
        final now = DateTime.utc(2026, 3, 1, (12 - lon / 15).round() % 24);
        test('${backdrop.name} for $name', () {
          expect(at(lat, lon, now: now), backdrop);
        });
      }
    }

    test('open sky while the place is not known, or the map is missing', () {
      expect(backdropFor(null, winterNight, map), Backdrop.sky);
      expect(backdropFor(delhi, winterNight, null), Backdrop.sky);
    });
  });

  group('when two backdrops fit,', () {
    test('the coast comes before the city', () {
      final land = map.at(mumbai.lat, mumbai.lon);
      expect((land.coast, land.city), (true, true));
      expect(at(mumbai.lat, mumbai.lon), Backdrop.coast);
    });

    test('the coast comes before high ground', () {
      // Peru, where the Andes meet the sea.
      final land = map.at(-17.3, -71.4);
      expect((land.coast, land.high), (true, true));
      expect(at(-17.3, -71.4), Backdrop.coast);
    });

    test('mountains come before the city', () {
      final laPaz = map.at(-16.5, -68.15);
      expect((laPaz.high, laPaz.city), (true, true));
      expect(at(-16.5, -68.15), Backdrop.mountains);
    });

    test('the aurora comes before all of them', () {
      expect(map.at(69.6489, 18.95508).coast, isTrue);
      expect(at(69.6489, 18.95508, now: winterNight), Backdrop.aurora);
    });
  });

  group('the aurora', () {
    const lat = 69.6489, lon = 18.95508;

    test('is only there while it is dark in that place', () {
      expect(at(lat, lon, now: DateTime.utc(2026, 1, 10, 11)), Backdrop.coast);
      // The sun does not set there in June.
      expect(at(lat, lon, now: DateTime.utc(2026, 6, 20, 23)), Backdrop.coast);
    });

    test('goes by the sun over the place, not by the clock of the phone', () {
      // Fairbanks, where it is noon at 22 o’clock in Greenwich.
      expect(at(64.8378, -147.7164, now: winterNight), Backdrop.meadow);
      final night = DateTime.utc(2026, 1, 10, 10);
      expect(at(64.8378, -147.7164, now: night), Backdrop.aurora);
      expect(at(64.8378, -147.7164, now: night.toLocal()), Backdrop.aurora);
    });

    test('does not come as far south as Oslo, or to the far south', () {
      expect(at(59.91273, 10.74609, now: winterNight), isNot(Backdrop.aurora));
      final july = DateTime.utc(2026, 7, 1, 4);
      expect(at(-77.85, 166.67, now: july), isNot(Backdrop.aurora));
    });
  });

  test('there is a backdrop from pole to pole, all the way round', () {
    for (var lat = -90.0; lat <= 90; lat += 7.5) {
      for (var lon = -180.0; lon <= 180; lon += 7.5) {
        expect(at(lat, lon), isNot(Backdrop.sky));
      }
    }
  });

  test('the map is small', () {
    expect(File('assets/land.bin').lengthSync(), lessThan(200 * 1024));
  });

  group('the app', () {
    late AppDatabase db;
    late DateTime now;
    late AppStore store;

    AppStore open() => AppStore(
      db: db,
      clock: () => now,
      air: FakeAir()..offline = true,
      loadLand: () async => map,
    );

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      now = DateTime(2026, 3, 1, 9);
      store = open();
    });
    tearDown(() => db.close());

    Future<void> onboard([Place place = delhi]) => store.completeOnboarding(
      lungName: 'Puff',
      age: 30,
      baseline: 5,
      place: place,
    );

    test('starts new users on auto, also offline', () async {
      await onboard();
      final s = await store.load();
      expect(s.pickedBackdrop, isNull);
      expect(s.backdrop, Backdrop.city);
    });

    test('follows to another place', () async {
      await onboard();
      await store.setPlace(mumbai);
      expect((await store.load()).backdrop, Backdrop.coast);
    });

    test('follows a city picked by hand', () async {
      await onboard();
      await store.setPlace(
        const Place(lat: 34.16504, lon: 77.58402, label: 'Leh').asManual(),
      );
      expect((await store.load()).backdrop, Backdrop.mountains);
    });

    test('keeps one picked by hand wherever the user goes', () async {
      await onboard();
      await store.updatePrefs(backdrop: Backdrop.meadow);
      await store.setPlace(mumbai);
      final s = await open().load();
      expect(
        (s.backdrop, s.pickedBackdrop),
        (Backdrop.meadow, Backdrop.meadow),
      );
      // Still said, for the choice between them.
      expect(s.autoBackdrop, Backdrop.coast);
    });

    test('can go back to auto, and other choices leave it alone', () async {
      await onboard();
      await store.updatePrefs(backdrop: Backdrop.meadow);
      await store.updatePrefs(autoBackdrop: true);
      await store.updatePrefs(look: CharacterLook.nova);
      final s = await store.load();
      expect((s.pickedBackdrop, s.backdrop), (null, Backdrop.city));
    });

    test('keeps what people had who started before there was auto', () async {
      await onboard();
      // Older versions saved no choice until one was made.
      await (db.delete(db.records)..where((r) => r.kind.equals('prefs'))).go();
      expect((await store.load()).backdrop, Backdrop.sky);
      await store.updatePrefs(look: CharacterLook.nova);
      await store.setPlace(mumbai);
      expect((await store.load()).backdrop, Backdrop.sky);
      await store.startNewLung('Second');
      expect((await store.load()).backdrop, Backdrop.sky);
    });
  });
}
