import 'dart:async';
import 'dart:typed_data';

import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/services/file_saver.dart';
import 'package:airapp_flutter/services/home_widget.dart';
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

  /// Set to make the answer take until this completes.
  Future<void>? slow;
  final calls = <({String cell, int fromDay, int toDay})>[];

  @override
  Future<Map<int, double>> hourly(
    String cell, {
    required int fromDay,
    required int toDay,
  }) async {
    calls.add((cell: cell, fromDay: fromDay, toDay: toDay));
    await slow;
    if (offline) throw Exception('offline');
    final level = levels[cell];
    return {
      if (level != null)
        for (var h = fromDay * 24; h < (toDay + 1) * 24; h++)
          h: level * shape(h),
    };
  }
}

/// The backend, with one hidden account.
class FakeCloud implements RecordCloud {
  final rows = <String, RecordRow>{};
  bool offline = false;

  /// Null before the first contact and after deleting.
  @override
  String? accountId;

  /// Set to make every answer take until this completes.
  Future<void>? slow;

  Future<void> _reach() async {
    await slow;
    if (offline) throw Exception('offline');
  }

  @override
  Future<void> push(List<RecordRow> records) async {
    await _reach();
    accountId ??= 'account';
    for (final r in records) {
      rows.putIfAbsent(r.id, () => r);
    }
  }

  @override
  Future<List<RecordRow>> pull() async {
    await _reach();
    accountId ??= 'account';
    return rows.values.toList();
  }

  @override
  Future<void> deleteAccount() async {
    await _reach();
    accountId = null;
    rows.clear();
  }
}

class FakePlaces implements PlaceFinder {
  /// What the device reports; null when permission is refused.
  Place? here = delhi;

  /// Set to make finding the position take until this completes.
  Future<void>? slow;

  @override
  bool hasSettings = true;
  var settingsOpened = 0;

  @override
  Future<void> openSettings() async => settingsOpened++;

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

class FakeHomeWidget implements HomeWidget {
  /// Null until the app shows something.
  AppSnapshot? shown;
  bool broken = false;

  @override
  Future<void> show(AppSnapshot app) async {
    if (broken) throw StateError('the widget is broken');
    shown = app;
  }
}

class FakeReminders implements Reminders {
  @override
  bool available = true;
  List<Notice> planned = [];
  int asked = 0;

  /// What the user has decided on the device, and what they say when asked.
  bool isAllowed = true, saysYes = true;
  int openedSettings = 0;

  /// The type of the notification that started the app.
  NoticeType? startedBy;
  final taps = StreamController<NoticeType>.broadcast();
  bool broken = false;

  @override
  Future<bool> askPermission() async {
    asked++;
    if (broken) throw StateError('notifications are broken');
    return isAllowed = isAllowed || saysYes;
  }

  @override
  Future<bool> allowed() async {
    if (broken) throw StateError('notifications are broken');
    return isAllowed;
  }

  @override
  Future<void> openSettings() async => openedSettings++;

  @override
  Stream<NoticeType> tapped() async* {
    if (startedBy case final type?) yield type;
    yield* taps.stream;
  }

  @override
  Future<void> plan(List<Notice> notices) async {
    if (broken) throw StateError('notifications are broken');
    planned = notices;
  }
}

class FakeFileSaver implements FileSaver {
  ({String name, Uint8List bytes})? saved;

  /// What the user does when asked where to keep the file.
  bool cancels = false;
  bool broken = false;

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    if (broken) throw StateError('no space left');
    if (cancels) return false;
    saved = (name: name, bytes: bytes);
    return true;
  }
}
