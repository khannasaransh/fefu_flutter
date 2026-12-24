import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/app_store.dart';
import 'services/places.dart';
import 'services/reminders.dart';

/// Everything the app needs from outside the widget tree.
class Services {
  const Services({
    required this.store,
    required this.places,
    required this.reminders,
    this.cloud,
  });
  final AppStore store;
  final PlaceFinder places;
  final Reminders reminders;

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

  /// Catches up with the outside world: position, air quality and backup.
  Future<void> refresh() async {
    final store = _services.store;
    final before = await store.load();
    if (before.phase == AppPhase.onboarding) return;
    // Days may have passed. Show that at once: finding the position is slow.
    if (!ref.mounted) return;
    state = AsyncData(before);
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
    await _remind((r) => r.plan(next.notices));
  }

  Future<void> askForReminders() => _remind((r) => r.askPermission());

  /// For someone who wants notifications that the device does not allow.
  Future<void> allowReminders() async {
    await _remind((r) async {
      if (!await r.askPermission()) await r.openSettings();
    });
    await _reload();
  }

  Future<void> _lastReminder = Future.value();

  /// Runs one at a time, so that two quick changes cannot mix. A failure is
  /// only logged: a missing reminder must never stop the lung from working.
  Future<void> _remind(Future<void> Function(Reminders) change) =>
      _lastReminder = _lastReminder.then((_) async {
        try {
          await change(_services.reminders);
        } catch (e) {
          debugPrint('Reminders failed: $e');
        }
      });
}
