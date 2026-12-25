import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/app_store.dart';
import 'services/air_alerts.dart';
import 'services/file_saver.dart';
import 'services/google_accounts.dart';
import 'services/home_widget.dart';
import 'services/picture_sharer.dart';
import 'services/places.dart';
import 'services/reminders.dart';

/// Everything the app needs from outside the widget tree.
class Services {
  const Services({
    required this.store,
    required this.places,
    required this.reminders,
    required this.airAlerts,
    required this.homeWidget,
    required this.files,
    required this.pictures,
    required this.googleAccounts,
    this.cloud,
  });
  final AppStore store;
  final PlaceFinder places;
  final Reminders reminders;
  final AirAlerts airAlerts;
  final HomeWidget homeWidget;
  final FileSaver files;
  final PictureSharer pictures;
  final GoogleAccounts googleAccounts;

  /// Null until a Supabase project is configured.
  final RecordCloud? cloud;

  /// Whether bad-air alerts can reach this device.
  bool get hasAirAlerts => cloud != null && airAlerts.available;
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

/// Whether the user is signed in. Null where signing in is not offered.
final accountProvider = FutureProvider.autoDispose<Account?>((ref) async {
  ref.watch(appProvider);
  final Services(:store, :googleAccounts, :cloud) = ref.watch(servicesProvider);
  return cloud == null || !googleAccounts.available
      ? null
      : store.account(cloud);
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
    final wasSignedIn = await _services.store.usesGoogle();
    final hadAlerts = await _services.store.hasAirAlerts();
    try {
      await _services.store.deleteEverything(_services.cloud);
    } catch (e) {
      debugPrint('Could not delete everything: $e');
      return false;
    } finally {
      _deleting = false;
    }
    await _forgetPicture();
    if (wasSignedIn) {
      try {
        await _services.googleAccounts.forget();
      } catch (e) {
        debugPrint('Google may still list the app: $e');
      }
    }
    // Firebase is told after this, by [_keepAirAlerts], or at the next start.
    if (hadAlerts || _askedFirebase) await _services.store.noteAirAlerts();
    await _reload();
    return true;
  }

  Future<void> _forgetPicture() async {
    try {
      await _services.pictures.forget();
    } catch (e) {
      debugPrint('A shared picture may still be there: $e');
    }
  }

  /// Signs in with Google. [choose] is asked when there are two lungs.
  Future<SignInOutcome> signIn(ChooseLung choose) async {
    final Services(:store, :googleAccounts, :cloud) = _services;
    final GoogleProof? proof;
    try {
      proof = await googleAccounts.ask();
    } catch (e) {
      debugPrint('Google did not sign in: $e');
      return SignInOutcome.googleFailed;
    }
    if (proof == null) return SignInOutcome.cancelled;
    try {
      final outcome = await store.signIn(cloud!, proof, choose: choose);
      if (outcome == SignInOutcome.restored) {
        // Its past air first, or the lung would look healthier for a moment.
        await store.refreshAir();
      }
      await _reload();
      if (outcome == SignInOutcome.restored) unawaited(_askForPermissions());
      return outcome;
    } catch (e) {
      debugPrint('Could not finish signing in: $e');
      await _reload();
      return SignInOutcome.serverFailed;
    }
  }

  /// A lung that comes back brings its settings, but this phone has not been
  /// asked yet what they need.
  Future<void> _askForPermissions() async {
    final app = await _services.store.load();
    if (app.phase == AppPhase.dead) return;
    if (app.wantsNotices && _services.reminders.available) {
      await askForReminders();
    }
    if (app.place case final place? when !place.manual) {
      final here = await _services.places.current(ask: true);
      if (here != null) await _services.store.follow(here);
    }
    await refresh();
  }

  var _deleting = false;

  /// Catches up with the outside world: position, air quality and backup.
  Future<void> refresh() async {
    final store = _services.store;
    if (!_deleting && await store.deletionWasCutShort()) {
      if (await deleteEverything()) return;
    }
    final cloud = _services.cloud;
    // Another phone may be the one that sets the location by now, so that has
    // to be known first.
    final isShared = cloud?.google != null;
    final synced = isShared && await store.sync(cloud!);
    final before = await store.load();
    unawaited(_showOutside(before));
    if (before.phase == AppPhase.onboarding) {
      // The app may have been closed right after deleting everything.
      unawaited(_plan(const []));
      unawaited(_forgetPicture());
      unawaited(_keepAirAlerts(before, askServer: false));
      return;
    }
    // Days may have passed. Show that at once: finding the position is slow.
    if (!ref.mounted) return;
    state = AsyncData(before);
    // What it shows now needs no notification any more.
    unawaited(_plan(before.notices));
    if (before.isPrimary && !(before.place?.manual ?? true)) {
      final here = await _services.places.current(ask: false);
      if (here != null) await store.follow(here);
    }
    await store.refreshAir();
    if (cloud != null && (!synced || await store.hasUnsent())) {
      await store.sync(cloud);
    }
    await _reload(askServer: true);
  }

  Future<void> _reload({bool askServer = false}) async {
    final next = await _services.store.load();
    if (!ref.mounted) return;
    state = AsyncData(next);
    unawaited(_showOutside(next));
    await _plan(next.notices);
    unawaited(_keepAirAlerts(next, askServer: askServer));
  }

  /// Has the server send bad-air alerts while the user wants them, and stops it
  /// when not. [askServer] also finds out whether one came.
  Future<void> _keepAirAlerts(AppSnapshot app, {required bool askServer}) =>
      _alerting.run(() async {
        final Services(:store, :reminders, :airAlerts, :cloud) = _services;
        if (cloud == null || !_services.hasAirAlerts) return;
        final hasLung =
            app.phase == AppPhase.alive || app.phase == AppPhase.catchUp;
        if (hasLung &&
            !app.switchedOff.contains(NoticeType.air) &&
            await reminders.allowed()) {
          if (!await store.wantAirAlerts()) return;
          _askedFirebase = true;
          final address = await airAlerts.turnOn();
          if (await store.keepAirAlerts(cloud, address, anew: askServer)) {
            // There is less room left today.
            await _reload();
          }
        } else if (await store.hasAirAlerts()) {
          await store.dropAirAlerts(cloud);
          await airAlerts.turnOff();
          _askedFirebase = false;
          await store.forgetAirAlerts();
        }
      });

  var _askedFirebase = false;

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
  final _alerting = _OneByOne('Bad-air alerts');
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
