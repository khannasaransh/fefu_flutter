import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

/// Bad-air alerts come from the server (ADR-0045), so the phone tells it which
/// days are full, and hears from it what arrived.
void main() {
  late AppDatabase db;
  late DateTime now;
  late AppStore store;
  late FakeCloud cloud;
  final today = dayOf(DateTime(2026, 3, 1));

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1, 8);
    store = AppStore(db: db, clock: () => now, air: FakeAir());
    cloud = FakeCloud();
    await store.completeOnboarding(
      lungName: 'Puff',
      age: 30,
      baseline: 10,
      place: delhi,
    );
    await store.sync(cloud);
  });
  tearDown(() => db.close());

  /// What the phone does each time it has planned its notifications.
  Future<bool> keep([List<Notice>? planned]) async {
    planned ??= (await store.load()).notices;
    await store.noticesPlanned(planned);
    return store.keepAirAlerts(cloud, 'my phone');
  }

  Notice at(NoticeType type, int day, int hour) =>
      Notice(type, DateTime(2026, 3, day, hour), lungName: 'Puff');

  test('the server hears about the phone', () async {
    await keep();
    expect(cloud.server.alerts.keys, ['my phone']);
    expect(cloud.server.alerts['my phone']!.account, cloud.accountId);
    expect(cloud.server.alerts['my phone']!.fullDays, isEmpty);
  });

  test('a day with two notifications has no room for an alert', () async {
    await keep([
      at(NoticeType.milestone, 1, 9),
      at(NoticeType.eveningCheck, 1, 20),
      at(NoticeType.eveningCheck, 2, 20),
      at(NoticeType.step, 3, 9),
      at(NoticeType.eveningCheck, 3, 20),
    ]);
    expect(cloud.server.alerts['my phone']!.fullDays, [today, today + 2]);
  });

  test('one that arrived already still fills its day', () async {
    await keep([
      at(NoticeType.milestone, 1, 9),
      at(NoticeType.eveningCheck, 1, 20),
    ]);
    now = DateTime(2026, 3, 1, 10);
    await keep([at(NoticeType.eveningCheck, 1, 20)]);
    expect(cloud.server.alerts['my phone']!.fullDays, [today]);
  });

  test('an alert that came counts towards the limit of the day', () async {
    expect(await keep(), isFalse);
    cloud.server.alerts['my phone']!.told.day = today;
    now = DateTime(2026, 3, 1, 12);
    expect(await keep(), isTrue, reason: 'the plan has to be made again');
    expect(await keep(), isFalse, reason: 'it is known by now');
    // The evening check-in is the second one, and there is room for no third.
    expect(
      [
        for (final n in withinDailyLimit(
          [
            at(NoticeType.critical, 1, 18),
            at(NoticeType.eveningCheck, 1, 20),
            at(NoticeType.eveningCheck, 2, 20),
          ],
          now: now,
          arrivedToday: const [NoticeType.air],
        ))
          (n.type, n.at.day),
      ],
      [(NoticeType.critical, 1), (NoticeType.eveningCheck, 2)],
    );
    expect(cloud.server.alerts['my phone']!.fullDays, [today]);
  });

  test('a day that had an alert has no room for a second one', () async {
    await keep();
    cloud.server.alerts['my phone']!.told.day = today;
    await keep();
    // Off and on again gives the phone a new address, which the server has
    // told nothing yet.
    await store.dropAirAlerts(cloud);
    await store.forgetAirAlerts();
    await store.keepAirAlerts(cloud, 'its new address');
    expect(cloud.server.alerts['its new address']!.fullDays, [today]);
  });

  test('that Firebase was asked is known before it answers', () async {
    expect(await store.wantAirAlerts(), isTrue);
    expect(await store.hasAirAlerts(), isTrue);
    // There is no address yet that the server could forget.
    await store.dropAirAlerts(cloud);
    expect(cloud.asked, isNot(contains('stopAlerts')));
    expect(await store.hasAirAlerts(), isTrue, reason: 'Firebase knows it');
    await store.forgetAirAlerts();
    expect(await store.hasAirAlerts(), isFalse);
  });

  test('Firebase is not asked once everything is deleted', () async {
    await store.deleteEverything(cloud);
    expect(await store.wantAirAlerts(), isFalse);
    expect(await store.hasAirAlerts(), isFalse);
  });

  test('one of another day does not', () async {
    await keep();
    cloud.server.alerts['my phone']!.told.day = today;
    now = DateTime(2026, 3, 2, 8);
    expect(await keep(), isFalse);
  });

  test('turning them off makes the server forget the phone', () async {
    await keep();
    await store.dropAirAlerts(cloud);
    expect(cloud.server.alerts, isEmpty);
  });

  test('when the server is away, it is told later', () async {
    await keep();
    cloud.offline = true;
    await store.dropAirAlerts(cloud);
    expect(cloud.server.alerts, isNotEmpty);
    cloud.offline = false;
    await store.dropAirAlerts(cloud);
    expect(cloud.server.alerts, isEmpty);
  });

  test('nobody is asked when there never were any', () async {
    cloud.server.broken.add('stopAlerts');
    await store.dropAirAlerts(cloud);
    expect(cloud.asked, isNot(contains('stopAlerts')));
  });

  test('no account is made only for them', () async {
    cloud = FakeCloud();
    expect(await keep(), isFalse);
    expect(cloud.server.accounts, isEmpty);
  });

  test('not after everything is deleted', () async {
    await keep();
    await store.deleteEverything(cloud);
    expect(cloud.server.alerts, isEmpty);
    await store.keepAirAlerts(cloud, 'my phone');
    expect(cloud.server.alerts, isEmpty);
    expect(cloud.accountId, isNull);
  });

  test('never under an account that does not hold the lung', () async {
    // Signed in with Google, and then out.
    await store.signIn(cloud, proofOf('ann'), choose: (_, _) async => null);
    await cloud.leave();
    await cloud.connect();
    await keep();
    expect(cloud.server.alerts, isEmpty);
  });
}
