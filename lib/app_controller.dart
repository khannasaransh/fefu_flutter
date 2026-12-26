import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lung_model/lung_model.dart';

import 'data/app_store.dart';
import 'services/air_alerts.dart';
import 'services/file_saver.dart';
import 'services/google_accounts.dart';
import 'services/home_widget.dart';
import 'services/lung_shop.dart';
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
    this.shop = const NoLungShop(),
    this.cloud,
    this.webAddress = '',
  });
  final AppStore store;
  final PlaceFinder places;
  final Reminders reminders;
  final AirAlerts airAlerts;
  final HomeWidget homeWidget;
  final FileSaver files;
  final PictureSharer pictures;
  final GoogleAccounts googleAccounts;
  final LungShop shop;

  /// Null until a Supabase project is configured.
  final RecordCloud? cloud;

  /// Where our web pages are, without a slash at the end. Empty until the owner
  /// has put them there.
  final String webAddress;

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

/// What each lung costs, as the store says it. Asked again each time a screen
/// needs it.
final pricesProvider = FutureProvider.autoDispose<Map<LungItem, String>>(
  retry: (_, _) => null,
  (ref) => ref.watch(servicesProvider).shop.prices(),
);

/// How buying or restoring ended.
enum ShopOutcome {
  /// The lung goes on, or a new one can start.
  done,
  cancelled,
  failed,

  /// The store waits for the money.
  waiting,

  /// It was paid, but our server could not check it yet. The app tries again
  /// by itself.
  unchecked,

  /// Our server or the store cannot be reached, and nothing was paid.
  offline,

  /// This store account has paid for a lung that counts for another account of
  /// ours. "Restore purchase" brings it here.
  elsewhere,

  /// There is nothing to restore.
  nothing,

  /// The next lung is another one than the user was shown, with another price.
  /// Nothing was paid.
  changed,

  /// The user has to sign in with Google again first.
  signedOut,

  /// A gift that was paid for earlier turned up, so nothing was paid now.
  foundGift,
}

/// How using a code ended.
enum CodeOutcome {
  /// The lung goes on, or a new one can start.
  done,
  wrong,
  used,
  refunded,

  /// The user has paid for a lung or used a gift before.
  bought,
  limit,

  /// It was their own, but its lung has died.
  spent,
  offline,
  signedOut,
}

class AppController extends AsyncNotifier<AppSnapshot> {
  Services get _services => ref.read(servicesProvider);

  @override
  Future<AppSnapshot> build() async {
    final late = _services.shop.paidLate.listen((_) => _checkPayments());
    ref.onDispose(late.cancel);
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

  /// For an answer about the day on the screen. When that is over by now, the
  /// answer is not taken for the new day, which is shown first.
  /// [day] is that day, where it was asked about some time ago.
  Future<void> runToday(
    Future<void> Function(AppStore store) change, {
    int? day,
  }) async {
    final shown = state.value?.at;
    day ??= shown == null ? null : dayOf(shown);
    if (day != null && day < dayOf(_services.store.now)) {
      return refresh();
    }
    await run(change);
  }

  /// Sends what is new to the server as the user leaves the app, which may not
  /// be opened again on this phone.
  Future<void> backUp() async {
    final Services(:store, :cloud) = _services;
    if (cloud == null || _deleting || await store.deletionWasCutShort()) return;
    if (await store.hasUnsent()) await store.sync(cloud);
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
    // Or what comes back would be deleted along with what was here.
    if (await store.deletionWasCutShort() && !await deleteEverything()) {
      return SignInOutcome.serverFailed;
    }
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
    if (app.lung == null) return;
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
      // The user said yes twice, so nothing goes to the server any more. The
      // next refresh tries again.
      return _reload();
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
    // The store can take long to answer, and nothing else needs it.
    unawaited(_checkPayments(anew: false));
  }

  /// Buys [item], the next lung as the user saw it, unless one is paid for
  /// already. Before any money moves, our server has to be there and reach the
  /// store, because only it can unlock the lung.
  Future<ShopOutcome> buyLung(LungItem item) async {
    // Everything here is about to be deleted, and a lung just paid for as well.
    if (await _services.store.deletionWasCutShort()) return ShopOutcome.offline;
    final PurchaseAnswer? before;
    try {
      before = await _settle(payingAt: _services.shop.store);
    } on SignedOut {
      return ShopOutcome.signedOut;
    } catch (e) {
      debugPrint('Buying has to wait: $e');
      return ShopOutcome.offline;
    }
    final now = await _services.store.load();
    if (_isPaidFor(now)) return ShopOutcome.done;
    if (before?.waiting ?? false) return ShopOutcome.waiting;
    if (before?.elsewhere ?? false) return ShopOutcome.elsewhere;
    if (now.owned.next != item) return ShopOutcome.changed;
    final Payment payment;
    try {
      payment = await _services.shop.buy(item);
    } catch (e) {
      debugPrint('The store did not sell: $e');
      return ShopOutcome.failed;
    }
    switch (payment) {
      case Payment.cancelled:
        return ShopOutcome.cancelled;
      case Payment.failed:
        return ShopOutcome.failed;
      case Payment.waiting:
        return ShopOutcome.waiting;
      case Payment.paid:
        try {
          final answer = await _settle();
          if (_isPaidFor(await _services.store.load())) return ShopOutcome.done;
          if (answer?.elsewhere ?? false) return ShopOutcome.elsewhere;
          if (answer?.waiting ?? false) return ShopOutcome.waiting;
        } catch (e) {
          debugPrint('Paid, but not checked yet: $e');
        }
        return ShopOutcome.unchecked;
    }
  }

  /// "Restore purchase": brings here what this store account has paid for, also
  /// from another account of ours.
  Future<ShopOutcome> restorePurchases() async {
    try {
      final answer = await _settle(take: true);
      if (_isPaidFor(await _services.store.load())) return ShopOutcome.done;
      return answer?.waiting ?? false
          ? ShopOutcome.waiting
          : ShopOutcome.nothing;
    } on SignedOut {
      return ShopOutcome.signedOut;
    } catch (e) {
      debugPrint('Could not restore: $e');
      return ShopOutcome.offline;
    }
  }

  /// Buys a lung for someone else, and gives it (ADR-0054). What the user has
  /// or has paid for themselves makes no difference.
  Future<(ShopOutcome, GivenGift?)> buyGift() async {
    final store = _services.store;
    if (await store.deletionWasCutShort()) return (ShopOutcome.offline, null);
    final seen = {for (final g in (await store.load()).gifts) g.id};
    Future<GivenGift?> newOne() async => (await store.load()).gifts
        .where((g) => g.state == GiftState.unused && !seen.contains(g.id))
        .lastOrNull;
    try {
      final before = await _settle(payingAt: _services.shop.store);
      // One that the user paid for when the app was closed too early.
      if (await newOne() case final gift?) return (ShopOutcome.foundGift, gift);
      if (before?.giftWaiting ?? false) return (ShopOutcome.waiting, null);
    } on SignedOut {
      return (ShopOutcome.signedOut, null);
    } catch (e) {
      debugPrint('Buying a gift has to wait: $e');
      return (ShopOutcome.offline, null);
    }
    final Payment payment;
    try {
      payment = await _services.shop.buy(LungItem.gift);
    } catch (e) {
      debugPrint('The store did not sell: $e');
      return (ShopOutcome.failed, null);
    }
    switch (payment) {
      case Payment.cancelled:
        return (ShopOutcome.cancelled, null);
      case Payment.failed:
        return (ShopOutcome.failed, null);
      case Payment.waiting:
        return (ShopOutcome.waiting, null);
      case Payment.paid:
        try {
          final answer = await _settle();
          if (await newOne() case final gift?) return (ShopOutcome.done, gift);
          if (answer?.giftWaiting ?? false) return (ShopOutcome.waiting, null);
        } catch (e) {
          debugPrint('Paid, but not checked yet: $e');
        }
        return (ShopOutcome.unchecked, null);
    }
  }

  /// Uses the code of a gift, or the one that brings a gifted lung back.
  Future<CodeOutcome> useCode(String code) async {
    if (await _services.store.deletionWasCutShort()) return CodeOutcome.offline;
    final PurchaseAnswer? answer;
    try {
      answer = await _settle(code: code);
    } on SignedOut {
      return CodeOutcome.signedOut;
    } catch (e) {
      debugPrint('The code could not be checked: $e');
      return CodeOutcome.offline;
    }
    switch (answer?.code) {
      case null:
        return CodeOutcome.offline;
      case CodeResult.wrong:
        return CodeOutcome.wrong;
      case CodeResult.used:
        return CodeOutcome.used;
      case CodeResult.refunded:
        return CodeOutcome.refunded;
      case CodeResult.bought:
        return CodeOutcome.bought;
      case CodeResult.limit:
        return CodeOutcome.limit;
      case CodeResult.done:
        if (_isPaidFor(await _services.store.load())) return CodeOutcome.done;
        final isBack = answer!.purchases.any(
          (p) => p.isGift && p.state == PurchaseState.refunded,
        );
        return isBack ? CodeOutcome.refunded : CodeOutcome.spent;
    }
  }

  /// Asks what became of the gifts, for someone who is looking at them.
  Future<void> checkGifts() async =>
      _checkPayments(anew: (await _services.store.load()).gifts.isNotEmpty);

  static bool _isPaidFor(AppSnapshot app) =>
      app.owned.isBought || app.owned.hasRight;

  /// False when the store did not agree to the free days.
  Future<bool> startTrial() async {
    try {
      return await _services.shop.startTrial();
    } catch (e) {
      debugPrint('The store did not start the free days: $e');
      return false;
    }
  }

  /// Tells our server what the store on this phone knows was paid.
  Future<PurchaseAnswer?> _settle({
    bool take = false,
    bool anew = true,
    String? payingAt,
    String? code,
  }) async {
    final Services(:store, :shop, :cloud) = _services;
    if (cloud == null) throw StateError('No server');
    // Without the store a gift can still be used: our server knows it.
    final claims = code == null
        ? await shop.payments()
        : await shop.payments().catchError((_) => const <StoreClaim>[]);
    final answer = await store.settlePurchases(
      cloud,
      claims,
      take: take,
      anew: anew,
      payingAt: payingAt,
      code: code,
    );
    if (anew || answer != null) await _reload();
    // One that the server did not find stays open, to be asked about again.
    final known = [
      for (final c in claims)
        if (answer?.known.contains(c.token) ?? false) c,
    ];
    if (known.isNotEmpty) await shop.finish(known);
    return answer;
  }

  /// Finds payments that arrived while the app was closed, and refunds. It can
  /// wait for a connection.
  Future<void> _checkPayments({bool anew = true}) async {
    if (_deleting || _services.cloud == null) return;
    try {
      await _settle(anew: anew);
    } catch (e) {
      debugPrint('Payments are not checked: $e');
    }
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
        // Today's air is there for everyone, also without a lung for now.
        final hasNews =
            app.phase != AppPhase.onboarding && app.phase != AppPhase.dead;
        if (hasNews &&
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
