import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/app_store.dart';
import 'services/file_saver.dart';
import 'services/home_widget.dart';
import 'services/places.dart';
import 'services/reminders.dart';

/// Everything the app needs from outside the widget tree.
class Services {
  const Services({
    required this.store,
    required this.places,
    required this.reminders,
    required this.homeWidget,
    required this.files,
    this.cloud,
  });
  final AppStore store;
  final PlaceFinder places;
  final Reminders reminders;
  final HomeWidget homeWidget;
  final FileSaver files;

  /// Null until a Supabase project is configured.
  final RecordCloud? cloud;
}

final servicesProvider = Provider<Services>(
  (ref) => throw StateError('Overridden in LungApp'),
);

final appProvider = AsyncNotifierProvider<AppController, AppSnapshot>(
  AppController.new,
);

/// Whether the device lets the app notify. Asked again on every change, and so
/// also when the user comes back from the device's own settings.
final mayNotifyProvider = FutureProvider.autoDispose<bool>((ref) async {
  ref.watch(appProvider);
  try {
    return await ref.watch(servicesProvider).reminders.allowed();
  } catch (e) {
    debugPrint('Not known whether notifications are allowed: $e');
    return true; // Better to say nothing than something wrong.
  }
});

class AppController extends AsyncNotifier<AppSnapshot> {
  Services get _services => ref.read(servicesProvider);

  @override
  Future<AppSnapshot> build() async {
    final AppSnapshot first;
    try {
      first = await _services.store.load();
    } catch (e, stack) {
      // The screen only says that loading failed; keep the reason findable.
      debugPrint('Could not load the lung: $e\n$stack');
      rethrow;
    }
    unawaited(Future(refresh));
    return first;
  }

  /// Makes a change, then works everything out again.
  Future<void> run(Future<void> Function(AppStore store) change) async {
    await change(_services.store);
    await _reload();
  }

  /// Deletes all there is about the user, here and on the server, and goes back
  /// to the beginning. False when it could not be done, and nothing is lost.
  Future<bool> deleteEverything() async {
    _deleting = true;
    try {
      await _services.store.deleteEverything(_services.cloud);
    } catch (e) {
      debugPrint('Could not delete everything: $e');
      return false;
    } finally {
      _deleting = false;
    }
    await _reload();
    return true;
  }

  var _deleting = false;

  /// Catches up with the outside world: position, air quality and backup.
  Future<void> refresh() async {
    final store = _services.store;
    if (!_deleting && await store.deletionWasCutShort()) {
      if (await deleteEverything()) return;
    }
    final before = await store.load();
    unawaited(_showOutside(before));
    if (before.phase == AppPhase.onboarding) {
      // The app may have been closed right after deleting everything.
      unawaited(_plan(const []));
      return;
    }
    // Days may have passed. Show that at once: finding the position is slow.
    if (!ref.mounted) return;
    state = AsyncData(before);
    // What it shows now needs no notification any more.
    unawaited(_plan(before.notices));
    if (before.place case final place? when !place.manual) {
      final found = await _services.places.current(ask: false);
      // Without a lookup, the last known country is the best guess. The next
      // refresh tries again.
      final here = found?.inCountry(found.country ?? place.country);
      if (here != null &&
          (here.cell != place.cell || here.country != place.country)) {
        await store.setPlace(here);
      }
    }
    await store.refreshAir();
    if (_services.cloud case final cloud?) await store.sync(cloud);
    await _reload();
  }

  Future<void> _reload() async {
    final next = await _services.store.load();
    if (!ref.mounted) return;
    state = AsyncData(next);
    unawaited(_showOutside(next));
    await _plan(next.notices);
  }

  Future<void> _plan(List<Notice> notices) => _remind((r) async {
    await r.plan(notices);
    await _services.store.noticesPlanned(notices);
  });

  Future<void> askForReminders() => _remind((r) => r.askPermission());

  /// For someone who wants notifications that the device does not allow.
  Future<void> allowReminders() async {
    await _remind((r) async {
      if (!await r.askPermission()) await r.openSettings();
    });
    await _reload();
  }

  final _reminding = _OneByOne('Reminders');
  final _showing = _OneByOne('The home-screen widget');

  Future<void> _remind(Future<void> Function(Reminders) change) =>
      _reminding.run(() => change(_services.reminders));

  Future<void> _showOutside(AppSnapshot app) =>
      _showing.run(() => _services.homeWidget.show(app));
}

/// Runs one at a time, so that two quick changes cannot mix. A failure is only
/// logged: what happens outside the app must never stop the lung from working.
class _OneByOne {
  _OneByOne(this.what);
  final String what;
  Future<void> _last = Future.value();

  Future<void> run(Future<void> Function() job) =>
      _last = _last.then((_) async {
        try {
          await job();
        } catch (e) {
          debugPrint('$what failed: $e');
        }
      });
}
