// Writes assets/land.bin, the map behind the automatic backdrop (ADR-0037).
//
//   dart run tool/build_land.dart <folder>
//
// The folder holds public data that is not kept in this project:
//
// - ne_10m_land.geojson, ne_10m_lakes.geojson, ne_10m_urban_areas.geojson and
//   ne_10m_populated_places_simple.geojson from Natural Earth 5 (public
//   domain): https://github.com/nvkelso/natural-earth-vector/tree/master/geojson
// - etopo.nc, the heights of NOAA's ETOPO1, every 2 arc-minutes (free to use
//   and pass on, not for legal use; Amante and Eakins, 2009):
//   https://coastwatch.pfeg.noaa.gov/erddap/griddap/etopo180.nc?altitude[(-90):2:(90)][(-180):2:(180)]
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:airapp_flutter/data/land.dart';

const _kmPerDegree = 111.2;

/// Near the sea: a walk or a short ride away.
const _coastKm = 10.0;

/// High ground, in metres: this high anywhere, or lower where the land also
/// rises by [_steep] within about 10 km. A high plain is not a mountain.
const _high = 2500, _hilly = 1000, _steep = 400;

/// A large city has a million people. Its cells are those near its middle, and
/// the built-up ones around it.
const _large = 1000000, _middleKm = 10.0, _suburbsKm = 40.0;

void main(List<String> args) {
  final folder = args.single;
  List<dynamic> features(String name) =>
      (jsonDecode(File('$folder/$name.geojson').readAsStringSync())
              as Map<String, dynamic>)['features']
          as List;

  final land = _Shapes(features('ne_10m_land'), perDegree: 50);
  final builtUp = _Shapes(features('ne_10m_urban_areas'), perDegree: 50);
  final lakes = _Shapes(features('ne_10m_lakes'), perDegree: 50);
  final heights = _Heights(File('$folder/etopo.nc').readAsBytesSync(), lakes);
  final cities = [
    for (final f in features('ne_10m_populated_places_simple'))
      if ((f['properties']['pop_max'] as num) >= _large)
        (
          lat: (f['properties']['latitude'] as num).toDouble(),
          lon: (f['properties']['longitude'] as num).toDouble(),
        ),
  ];

  final starts = ByteData(LandMap.rows * 4);
  final runs = BytesBuilder();
  final count = [0, 0, 0];
  for (var row = 0; row < LandMap.rows; row++) {
    starts.setUint32(row * 4, starts.lengthInBytes + runs.length);
    final lat = row / 10 - 90;
    final nearCities = [
      for (final c in cities)
        if ((c.lat - lat).abs() * _kmPerDegree <= _suburbsKm) c,
    ];
    int cell(int column) {
      final lon = column / 10 - 180;
      final (height, rise) = heights.around(lat, lon);
      final coast = land.hasGapWithin(lat, lon, _coastKm);
      final high = height >= _high || height >= _hilly && rise >= _steep;
      final city = nearCities.any((c) => _isIn(c, builtUp, lakes, lat, lon));
      if (coast) count[0]++;
      if (high) count[1]++;
      if (city) count[2]++;
      // All that fits is kept: the app decides which comes first.
      return (coast ? LandMap.coast : 0) |
          (high ? LandMap.high : 0) |
          (city ? LandMap.city : 0);
    }

    var now = cell(0), length = 1;
    for (var column = 1; column <= LandMap.columns; column++) {
      final next = column < LandMap.columns ? cell(column) : -1;
      if (next == now) {
        length++;
        continue;
      }
      var run = length << LandMap.bits | now;
      while (run >= 0x80) {
        runs.addByte(run & 0x7f | 0x80);
        run >>= 7;
      }
      runs.addByte(run);
      now = next;
      length = 1;
    }
  }
  final out = File('assets/land.bin')
    ..writeAsBytesSync([...starts.buffer.asUint8List(), ...runs.takeBytes()]);
  stdout.writeln(
    '${out.lengthSync()} bytes; cells by the sea or in it: ${count[0]}, '
    'high: ${count[1]}, in ${cities.length} large cities: ${count[2]}',
  );
}

bool _isIn(
  ({double lat, double lon}) city,
  _Shapes builtUp,
  _Shapes lakes,
  double lat,
  double lon,
) {
  final east = ((city.lon - lon + 540) % 360 - 180) * cos(lat * pi / 180);
  final km = sqrt(pow(city.lat - lat, 2) + east * east) * _kmPerDegree;
  return km <= _middleKm ||
      km <= _suburbsKm && builtUp.shareAround(lat, lon, without: lakes) >= 0.5;
}

/// Outlines, filled in on a grid.
class _Shapes {
  _Shapes(List<dynamic> features, {required this.perDegree})
    : _wide = 360 * perDegree,
      _tall = 180 * perDegree {
    _filled = Uint8List(_wide * _tall);
    for (final f in features) {
      final shape = f['geometry'] as Map<String, dynamic>;
      final parts = shape['coordinates'] as List;
      for (final p in shape['type'] == 'Polygon' ? [parts] : parts) {
        _fill(p as List);
      }
    }
  }

  final int perDegree;
  final int _wide, _tall;
  late final Uint8List _filled;

  /// Fills the spots with an odd number of edges to their west, so that holes
  /// stay empty.
  void _fill(List<dynamic> rings) {
    final edges = <int, List<double>>{};
    for (final ring in rings.cast<List<dynamic>>()) {
      for (var i = 0; i + 1 < ring.length; i++) {
        final [num x1, num y1, ...] = ring[i] as List;
        final [num x2, num y2, ...] = ring[i + 1] as List;
        final a = (y1 + 90) * perDegree - 0.5, b = (y2 + 90) * perDegree - 0.5;
        for (var y = min(a, b).ceil(); y < max(a, b); y++) {
          final x = x1 + (x2 - x1) * (y - a) / (b - a);
          (edges[y] ??= []).add((x + 180) * perDegree - 0.5);
        }
      }
    }
    for (final MapEntry(key: y, value: xs) in edges.entries) {
      if (y < 0 || y >= _tall) continue;
      xs.sort();
      for (var i = 0; i + 1 < xs.length; i += 2) {
        final from = max(0, xs[i].ceil()), to = min(_wide, xs[i + 1].ceil());
        if (from < to) _filled.fillRange(y * _wide + from, y * _wide + to, 1);
      }
    }
  }

  /// Where the spots within [km] are in [_filled].
  Iterable<int> _around(double lat, double lon, double km) sync* {
    final y = (lat + 90) * perDegree - 0.5, x = (lon + 180) * perDegree - 0.5;
    final up = km / _kmPerDegree * perDegree;
    // Near a pole, a circle would go all the way round.
    final across = up / max(0.02, cos(lat * pi / 180));
    for (var i = max(0, (y - up).ceil()); i <= min(_tall - 1, y + up); i++) {
      final half = across * sqrt(max(0, 1 - pow((i - y) / up, 2)));
      for (var j = (x - half).ceil(); j <= x + half; j++) {
        yield i * _wide + j % _wide;
      }
    }
  }

  /// Whether any spot within [km] is in no shape.
  bool hasGapWithin(double lat, double lon, double km) =>
      _around(lat, lon, km).any((spot) => _filled[spot] == 0);

  /// How much of the cell is in a shape, from 0 to 1, leaving out what is in
  /// the other shapes. A shore is as much of a city as the streets behind it.
  /// A place on the shore can be rounded to a cell with nothing but water, so
  /// then the land around that cell counts.
  double shareAround(double lat, double lon, {required _Shapes without}) {
    for (final km in const [_kmPerDegree / 20, _kmPerDegree / 10]) {
      final spots = [
        for (final spot in _around(lat, lon, km))
          if (without._filled[spot] == 0) _filled[spot],
      ];
      if (spots.isNotEmpty) {
        return spots.reduce((a, b) => a + b) / spots.length;
      }
    }
    return 0;
  }
}

/// Heights in metres, every 2 arc-minutes from the south-west corner.
class _Heights {
  /// They are the last thing in the file, whatever is written before them.
  _Heights(Uint8List file, _Shapes lakes)
    : _data = ByteData.sublistView(file, file.length - _tall * _wide * 2) {
    // The heights in a lake are those of its floor, far below the shore. The
    // two sources differ by a few km, so spots beside a lake are left out too.
    for (var i = 0; i < lakes._filled.length; i++) {
      if (lakes._filled[i] == 0) continue;
      final y = i ~/ lakes._wide * _perDegree ~/ lakes.perDegree;
      final x = i % lakes._wide * _perDegree ~/ lakes.perDegree;
      for (var j = max(0, y - 1); j <= min(_tall - 1, y + 2); j++) {
        for (var k = x - 1; k <= x + 2; k++) {
          _wet[j * _wide + k % (_wide - 1)] = 1;
        }
      }
    }
  }
  final ByteData _data;
  final _wet = Uint8List(_tall * _wide);

  static const _perDegree = 30;
  static const _tall = 180 * _perDegree + 1, _wide = 360 * _perDegree + 1;

  /// The mean height within about 5 km, and how far the land rises within 10.
  (double, int) around(double lat, double lon) {
    final near = _within(1.5, lat, lon), far = _within(3, lat, lon);
    return (
      near.reduce((a, b) => a + b) / near.length,
      far.reduce(max) - far.reduce(min),
    );
  }

  /// The heights up to so many [steps] away, without the wet ones unless there
  /// is nothing else.
  List<int> _within(double steps, double lat, double lon) {
    final y = ((lat + 90) * _perDegree).round();
    final x = ((lon + 180) * _perDegree).round();
    final up = steps.floor();
    final across = (steps / max(0.1, cos(lat * pi / 180))).round();
    final all = <int>[], dry = <int>[];
    for (var i = max(0, y - up); i <= min(_tall - 1, y + up); i++) {
      for (var j = x - across; j <= x + across; j++) {
        final spot = i * _wide + j % (_wide - 1);
        final height = _data.getInt16(spot * 2);
        all.add(height);
        if (_wet[spot] == 0) dry.add(height);
      }
    }
    return dry.isEmpty ? all : dry;
  }
}
