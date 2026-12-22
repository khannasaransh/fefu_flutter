import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/services/places.dart';
import 'package:airapp_flutter/services/reminders.dart';

const delhi = Place(lat: 28.65, lon: 77.23, label: 'Delhi', country: 'IN');
const goa = Place(lat: 15.3, lon: 74.1, label: 'Goa', country: 'IN');

class FakeAir implements AirSource {
  /// PM2.5 per cell; cells not listed have no data.
  Map<String, double> levels = {delhi.cell: 22};

  /// Multiplies the level by the hour, counted from the epoch.
  double Function(int hour) shape = (_) => 1;
  bool offline = false;
  final calls = <({String cell, int fromDay, int toDay})>[];

  @override
  Future<Map<int, double>> hourly(
    String cell, {
    required int fromDay,
    required int toDay,
  }) async {
    calls.add((cell: cell, fromDay: fromDay, toDay: toDay));
    if (offline) throw Exception('offline');
    final level = levels[cell];
    return {
      if (level != null)
        for (var h = fromDay * 24; h < (toDay + 1) * 24; h++)
          h: level * shape(h),
    };
  }
}

class FakePlaces implements PlaceFinder {
  /// What the device reports; null when permission is refused.
  Place? here = delhi;

  /// Set to make finding the position take until this completes.
  Future<void>? slow;

  @override
  Future<Place?> current({required bool ask}) async {
    await slow;
    return here;
  }

  @override
  Future<List<Place>> search(String query) async => [
    for (final p in [delhi, goa])
      if (p.label.toLowerCase().contains(query.toLowerCase())) p,
  ];
}

class FakeReminders implements Reminders {
  @override
  bool available = true;
  List<DateTime> planned = [];
  int asked = 0;
  bool broken = false;

  @override
  Future<bool> askPermission() async {
    asked++;
    if (broken) throw StateError('notifications are broken');
    return true;
  }

  @override
  Future<void> plan(List<DateTime> evenings) async {
    if (broken) throw StateError('notifications are broken');
    planned = evenings;
  }
}
