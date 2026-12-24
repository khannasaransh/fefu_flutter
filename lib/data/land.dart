import 'dart:math';
import 'dart:typed_data';

import 'app_state.dart';

/// What the land is like around a spot.
typedef Land = ({bool coast, bool high, bool city});

/// The small map from assets/land.bin, written by tool/build_land.dart, with
/// one cell for each tenth of a degree. That is as fine as a [Place] from the
/// device ever is.
///
/// Its rows go from south to north. The file starts with where each row begins,
/// and a row is a list of runs of equal cells from west to east. So a spot is
/// found by reading one row, and nothing has to be unpacked first.
class LandMap {
  const LandMap(this._data);
  final ByteData _data;

  static const rows = 1801, columns = 3600;

  /// The bits of a cell, below the length of its run.
  static const coast = 1, high = 2, city = 4, bits = 3;

  Land at(double lat, double lon) {
    final row = ((lat + 90) * 10).round().clamp(0, rows - 1);
    final column = ((lon + 180) * 10).round() % columns;
    var at = _data.getUint32(row * 4), end = 0, cell = 0;
    while (end <= column) {
      var run = 0, shift = 0, byte = 0;
      do {
        byte = _data.getUint8(at++);
        run |= (byte & 0x7f) << shift;
        shift += 7;
      } while (byte >= 0x80);
      cell = run & ((1 << bits) - 1);
      end += run >> bits;
    }
    return (
      coast: cell & coast != 0,
      high: cell & high != 0,
      city: cell & city != 0,
    );
  }
}

/// The backdrop that suits [place] at this moment. When several do, the rarest
/// sight comes first.
Backdrop backdropFor(Place? place, DateTime now, LandMap? map) {
  if (place == null || map == null) return Backdrop.sky;
  if (place.lat >= _farNorth && _isDark(place, now)) return Backdrop.aurora;
  final land = map.at(place.lat, place.lon);
  if (land.coast) return Backdrop.coast;
  if (land.high) return Backdrop.mountains;
  if (land.city) return Backdrop.city;
  return Backdrop.meadow;
}

/// From here on, the northern lights are a common sight: Reykjavik, Fairbanks
/// and Tromsø, but not Oslo.
const _farNorth = 62;

/// Whether the sun is at least 6 degrees below the horizon. A clock would not
/// do: in the far north, summer has no night and winter hardly any day.
bool _isDark(Place place, DateTime now) {
  const degree = pi / 180;
  final utc = now.toUtc();
  final day = utc.difference(DateTime.utc(utc.year)).inMinutes / (24 * 60);
  // How far north the sun stands, near enough: dusk is within half an hour.
  final sun = -23.44 * degree * cos(2 * pi * (day + 10) / 365.25);
  final fromNoon = (day % 1 - 0.5) * 2 * pi + place.lon * degree;
  final lat = place.lat * degree;
  final height = sin(lat) * sin(sun) + cos(lat) * cos(sun) * cos(fromNoon);
  return height < sin(-6 * degree);
}
