import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

/// A phone with the app on it. Several can use the same server.
class Phone {
  Phone(this.server, this.clock)
    : air = FakeAir(),
      cloud = FakeCloud(server),
      db = AppDatabase(NativeDatabase.memory()) {
    store = AppStore(db: db, clock: clock, air: air);
    addTearDown(db.close);
  }
  final FakeServer server;
  final DateTime Function() clock;
  final FakeAir air;
  final FakeCloud cloud;
  final AppDatabase db;
  late final AppStore store;

  Future<void> onboard(String name, {double baseline = 5}) =>
      store.completeOnboarding(
        lungName: name,
        age: 30,
        baseline: baseline,
        place: delhi,
      );

  /// What the question said, if it was asked.
  (LungSummary here, LungSummary there)? asked;

  Future<SignInOutcome> signIn(String google, {Keep? keep}) => store.signIn(
    cloud,
    proofOf(google),
    choose: (here, there) async {
      asked = (here, there);
      return keep;
    },
  );

  Future<String?> get lung async => (await store.load()).lung?.name;
  Future<bool> get signedOut async => (await store.account(cloud)).signedOut;
  Future<Set<String>> get ids async => {
    for (final r in await store.records()) r.id,
  };
}

void main() {
  late FakeServer server;
  late DateTime now;
  late Phone phone;

  // One for each phone.
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  Phone another() => Phone(server, () => now);

  setUp(() {
    server = FakeServer();
    now = DateTime(2026, 3, 1, 12);
    phone = another();
  });

  Set<String> backedUp(String google) =>
      server.accounts[server.googles[google]]!.keys.toSet();

  group('a hidden account that is gone', () {
    test('is replaced by a new one that gets every record', () async {
      await phone.onboard('Puff');
      expect(await phone.store.sync(phone.cloud), isTrue);
      // Deleted in the dashboard.
      server.accounts.clear();
      phone.cloud.accountId = null;
      await phone.store.logCigarette();
      expect(await phone.store.sync(phone.cloud), isTrue);
      expect(phone.cloud.rows.keys.toSet(), await phone.ids);
    });
  });

  group('signing in', () {
    test('keeps the same account, the lung and all its records', () async {
      await phone.onboard('Puff');
      await phone.store.logCigarette();
      await phone.store.sync(phone.cloud);
      final before = await phone.ids;
      final account = phone.cloud.accountId;

      expect(await phone.signIn('ann'), SignInOutcome.kept);
      expect(phone.cloud.accountId, account);
      expect(await phone.ids, containsAll(before));
      expect(await phone.lung, 'Puff');
      expect(backedUp('ann'), await phone.ids);
      final state = await phone.store.account(phone.cloud);
      expect(state.google!.email, 'ann@example.com');
      expect(state.signedOut, isFalse);
      expect(phone.asked, isNull);
    });

    test('brings the lung back on a phone without one', () async {
      await phone.onboard('Puff');
      await phone.store.logCigarette();
      await phone.signIn('ann');
      final old = await phone.store.load();

      final next = another();
      expect(await next.signIn('ann'), SignInOutcome.restored);
      expect(await next.ids, containsAll(await phone.ids));
      final app = await next.store.load();
      expect(app.lung!.id, old.lung!.id);
      expect(app.lung!.today.logged, 1);
      expect(app.habits.baseline, 5);
      expect(next.asked, isNull);
      expect(server.accounts, hasLength(1), reason: 'no hidden one is left');
      expect(next.cloud.opened, 0);
      // From now on, both add to the same lung.
      await next.store.logCigarette();
      await next.store.sync(next.cloud);
      await phone.store.sync(phone.cloud);
      expect((await phone.store.load()).lung!.today.logged, 2);
    });

    test('says so when the Google account has no lung either', () async {
      expect(await phone.signIn('ann'), SignInOutcome.noLung);
      await phone.onboard('Puff');
      await phone.store.sync(phone.cloud);
      expect(backedUp('ann'), await phone.ids);
    });

    test('gives the lung to a Google account that has none', () async {
      await another().signIn('ann');
      await phone.onboard('Puff');
      await phone.store.sync(phone.cloud);
      expect(await phone.signIn('ann'), SignInOutcome.kept);
      expect(phone.asked, isNull);
      expect(backedUp('ann'), await phone.ids);
      expect(server.accounts, hasLength(1));
    });

    test('has the records there before the hidden account goes', () async {
      await another().signIn('ann');
      await phone.onboard('Puff');
      await phone.store.sync(phone.cloud);
      server.broken.add('become');
      await expectLater(phone.signIn('ann'), throwsException);
      expect(server.accounts, hasLength(1));
      expect(backedUp('ann'), await phone.ids);
    });

    test('does not mix two lungs that began without a connection', () async {
      final next = another();
      await phone.signIn('ann');
      await next.signIn('ann');
      await phone.onboard('First');
      await next.onboard('Second');
      expect(await phone.store.sync(phone.cloud), isTrue);
      expect(await next.store.sync(next.cloud), isFalse);
      expect(backedUp('ann'), await phone.ids);
      expect(await next.lung, 'Second');
      expect(await next.signedOut, isTrue);
      // Signing in again asks.
      expect(await next.signIn('ann', keep: Keep.here), SignInOutcome.kept);
      expect(next.asked, isNotNull);
      expect(backedUp('ann'), await next.ids);
      expect(await phone.lung, 'First');
    });

    group('on two phones that each began a lung offline', () {
      late Phone next;
      late Set<String> first;
      setUp(() async {
        next = another();
        await phone.signIn('ann');
        await next.signIn('ann');
        await phone.onboard('First');
        await next.onboard('Second');
        await phone.store.sync(phone.cloud);
        await next.store.sync(next.cloud);
        first = backedUp('ann');
      });

      for (final hasAccount in [true, false]) {
        test('another Google account leaves the first one alone '
            '(${hasAccount ? 'with' : 'without'} an account here)', () async {
          if (hasAccount) await another().signIn('bob');
          expect(await next.signIn('bob'), SignInOutcome.kept);
          expect(backedUp('ann'), first);
          expect(backedUp('bob'), await next.ids);
        });
      }

      test('deleting on one leaves the backup of the other', () async {
        await next.store.deleteEverything(next.cloud);
        expect(await next.ids, isEmpty);
        expect(backedUp('ann'), first);
      });
    });

    test('says that the lung is not there yet when sending fails', () async {
      await phone.onboard('Puff');
      server.broken.add('push');
      expect(await phone.signIn('ann'), SignInOutcome.linkedOnly);
      server.broken.clear();
      await phone.store.sync(phone.cloud);
      expect(backedUp('ann'), await phone.ids);
    });

    test('never puts a new lung over one that came back', () async {
      await phone.onboard('Puff');
      await phone.signIn('ann');
      final next = another();
      await next.signIn('ann');
      final before = await next.ids;
      await next.onboard('New');
      expect(await next.lung, 'Puff');
      expect(await next.ids, before);
    });

    test('works again after the answer about linking got lost', () async {
      await phone.onboard('Puff');
      server.googles['ann'] = await phone.cloud.connect();
      expect(await phone.signIn('ann'), SignInOutcome.kept);
      expect(phone.asked, isNull);
      expect(backedUp('ann'), await phone.ids);
    });

    // Records made in the same millisecond come back in any order, and a lung
    // is judged by the habits it was born with.
    test(
      'restores the habits before the lung that was born with them',
      () async {
        for (var i = 0; i < 8; i++) {
          final old = another(), next = another();
          await old.onboard('Puff', baseline: 9);
          await old.signIn('g$i');
          await next.signIn('g$i');
          final kinds = [for (final r in await next.store.records()) r.kind];
          expect(kinds.indexOf('born'), greaterThan(kinds.indexOf('habits')));
        }
      },
    );
  });

  group('with another lung in the Google account', () {
    late Set<String> theirs, mine;
    setUp(() async {
      final old = another();
      await old.onboard('Old');
      await old.signIn('ann');
      theirs = backedUp('ann');
      now = DateTime(2026, 3, 5, 12);
      await phone.onboard('New');
      await phone.store.sync(phone.cloud);
      mine = await phone.ids;
    });

    test('asks, and changes nothing when the user cancels', () async {
      final account = phone.cloud.accountId;
      expect(await phone.signIn('ann'), SignInOutcome.cancelled);
      final (here, there) = phone.asked!;
      expect((here.name, there.name), ('New', 'Old'));
      expect((there.startAge, there.city), (30, 'Delhi'));
      expect(there.bornDay, dayOf(DateTime(2026, 3)));
      expect(await phone.ids, mine);
      expect(backedUp('ann'), theirs);
      expect(phone.cloud.accountId, account);
      expect(phone.cloud.opened, 0);
      expect(await phone.signedOut, isFalse);
    });

    test('keeps only the one on the phone', () async {
      expect(await phone.signIn('ann', keep: Keep.here), SignInOutcome.kept);
      expect(await phone.lung, 'New');
      expect(await phone.ids, containsAll(mine));
      expect(backedUp('ann'), await phone.ids);
      expect(backedUp('ann').intersection(theirs), isEmpty);
      expect(server.accounts, hasLength(1));
    });

    test('keeps only the one of the Google account', () async {
      expect(
        await phone.signIn('ann', keep: Keep.there),
        SignInOutcome.restored,
      );
      expect(await phone.ids, containsAll(theirs));
      expect((await phone.ids).intersection(mine), isEmpty);
      expect(backedUp('ann'), await phone.ids);
      expect(server.accounts, hasLength(1));
      // Last used four days ago, so the days since are asked about.
      expect((await phone.store.load()).phase, AppPhase.catchUp);
    });

    test('gifts stay, whichever lung goes', () async {
      final claim = server.pay(LungItem.gift, DateTime(2026, 3, 9));
      await phone.store.settlePurchases(phone.cloud, [claim]);
      await phone.signIn('ann', keep: Keep.there);
      expect(await phone.lung, 'Old');
      final kept = (await phone.store.load()).gifts.single;
      // Another account has it now, and only this phone can tell the server.
      server.payments[claim.token] = (
        purchase: server.payments[claim.token]!.purchase,
        account: null,
      );
      await phone.store.settlePurchases(phone.cloud, []);
      expect(server.payments[claim.token]!.account, phone.cloud.accountId);
      expect((await phone.store.load()).gifts.single.code, kept.code);
    });

    for (final (step, keep) in [
      ('open', Keep.there),
      ('pull', Keep.there),
      ('deleteAccount', Keep.there),
      ('deleteAccount', Keep.here),
    ]) {
      test('loses nothing when $step fails, keeping ${keep.name}', () async {
        server.broken.add(step);
        await expectLater(phone.signIn('ann', keep: keep), throwsException);
        expect(await phone.ids, mine);
        expect(backedUp('ann'), theirs);
        server.broken.clear();
        await phone.signIn('ann', keep: keep);
        expect(await phone.lung, keep == Keep.here ? 'New' : 'Old');
      });
    }

    test('goes on after it stopped just before the end', () async {
      server.broken.add('become');
      await expectLater(phone.signIn('ann', keep: Keep.there), throwsException);
      expect(await phone.lung, isNot('New'));
      expect(await phone.signedOut, isTrue);
      expect(await phone.store.sync(phone.cloud), isFalse);
      server.broken.clear();
      phone.asked = null;
      expect(await phone.signIn('ann'), SignInOutcome.kept);
      expect(phone.asked, isNull, reason: 'it is the same lung by now');
      expect(await phone.signedOut, isFalse);
    });
  });

  group('signed out by the server', () {
    setUp(() async {
      await phone.onboard('Puff');
      await phone.signIn('ann');
      phone.cloud.accountId = null;
      await phone.store.logCigarette();
    });

    test('backs nothing up into a hidden account', () async {
      expect(await phone.signedOut, isTrue);
      // Asking for air makes one.
      await phone.cloud.connect();
      expect(await phone.store.sync(phone.cloud), isFalse);
      expect(phone.cloud.rows, isEmpty);
      expect(await phone.signedOut, isTrue);
    });

    test('puts the records together when signing in again', () async {
      final next = another();
      await next.signIn('ann');
      await next.store.logCigarette();
      await next.store.sync(next.cloud);

      expect(await phone.signIn('ann'), SignInOutcome.kept);
      expect(phone.asked, isNull);
      expect((await phone.store.load()).lung!.today.logged, 2);
      expect(backedUp('ann'), await phone.ids);
      expect(await phone.signedOut, isFalse);
    });

    test('gives everything to a Google account that was emptied', () async {
      // Deleted on another phone.
      server.accounts.clear();
      server.googles.clear();
      expect(await phone.signIn('ann'), SignInOutcome.kept);
      expect(backedUp('ann'), await phone.ids);
    });
  });

  group('the primary phone', () {
    Future<String?> placeOn(Phone p) async =>
        (await p.store.load()).place?.label;

    test('is the only one there is before anybody signs in', () async {
      await phone.onboard('Puff');
      await phone.store.follow(goa);
      expect(await placeOn(phone), 'Goa');
      expect((await phone.store.load()).isPrimary, isTrue);
    });

    test('is the one that began the lung, if both had signed in', () async {
      final next = another();
      await phone.signIn('ann');
      await next.signIn('ann');
      await phone.onboard('Puff');
      await phone.store.sync(phone.cloud);
      await next.store.sync(next.cloud);
      expect((await phone.store.load()).isPrimary, isTrue);
      expect((await next.store.load()).isPrimary, isFalse);
    });

    test('is the last one signed in, and no other adds its location', () async {
      await phone.onboard('Puff');
      await phone.signIn('ann');
      final next = another();
      await next.signIn('ann');
      await phone.store.sync(phone.cloud);
      expect((await phone.store.load()).isPrimary, isFalse);
      expect((await next.store.load()).isPrimary, isTrue);

      await phone.store.follow(goa);
      expect(await placeOn(phone), 'Delhi');
      await next.store.follow(goa);
      expect(await placeOn(next), 'Goa');
    });

    test('is another one once the user says so there', () async {
      await phone.onboard('Puff');
      await phone.signIn('ann');
      final next = another();
      await next.signIn('ann');
      await phone.store.sync(phone.cloud);
      // "Follow my location" on the first phone.
      now = now.add(const Duration(minutes: 1));
      await phone.store.setPlace(goa);
      expect((await phone.store.load()).isPrimary, isTrue);
      await phone.store.sync(phone.cloud);
      await next.store.sync(next.cloud);
      expect((await next.store.load()).isPrimary, isFalse);
      expect(await placeOn(next), 'Goa');
    });

    test('does not replace a place that was picked by hand', () async {
      await phone.onboard('Puff');
      await phone.store.setPlace(
        const Place(
          lat: 48.9,
          lon: 2.4,
          label: 'Paris',
          country: 'FR',
          manual: true,
        ),
      );
      await phone.store.follow(goa);
      expect(await placeOn(phone), 'Paris');
    });
  });

  group('the air of a lung that came back', () {
    late Phone next;
    setUp(() async {
      await phone.onboard('Puff', baseline: 0);
      await phone.signIn('ann');
      now = DateTime(2026, 9, 1, 12);
      next = another();
      await next.signIn('ann');
    });

    test('goes back to its birth, further than the provider does', () async {
      expect(await next.store.refreshAir(), isTrue);
      final days = (await next.store.load()).lung!.days;
      expect(days, hasLength(185));
      expect(
        days.where((d) => d.airEstimated && d.day != days.last.day),
        isEmpty,
      );
      for (final call in next.air.calls) {
        expect(call.toDay - call.fromDay, lessThan(93));
      }
      // Only once.
      next.air.calls.clear();
      now = now.add(const Duration(hours: 4));
      await next.store.refreshAir();
      expect(next.air.calls, hasLength(1));
    });

    test('is asked for again when it could not be reached', () async {
      next.air.offline = true;
      expect(await next.store.refreshAir(), isFalse);
      next.air.offline = false;
      expect(await next.store.refreshAir(), isTrue);
      expect((await next.store.load()).lung!.days[3].airEstimated, isFalse);
    });

    test('is not taken for known because another lung was there', () async {
      final third = another();
      await third.onboard('Other', baseline: 0);
      await third.store.refreshAir();
      await third.signIn('ann', keep: Keep.there);
      await third.store.refreshAir();
      expect((await third.store.load()).lung!.days[100].airEstimated, isFalse);
    });
  });

  group('days away', () {
    late Phone next;
    setUp(() async {
      await phone.onboard('Puff');
      await phone.signIn('ann');
      next = another();
      await next.signIn('ann');
      await next.store.load();
    });

    test('are not asked about when another phone was in use', () async {
      now = DateTime(2026, 3, 6, 12);
      await phone.store.answerCatchUp(3);
      await phone.store.sync(phone.cloud);
      now = DateTime(2026, 3, 7, 12);
      await next.store.sync(next.cloud);
      expect((await next.store.load()).phase, AppPhase.alive);
    });

    test('begin after the last one on any phone', () async {
      now = DateTime(2026, 3, 3, 12);
      await phone.store.setTodayTotal(2);
      await phone.store.sync(phone.cloud);
      now = DateTime(2026, 3, 8, 12);
      await next.store.sync(next.cloud);
      expect((await next.store.load()).phase, AppPhase.catchUp);
      await next.store.answerCatchUp(9);
      final days = (await next.store.load()).lung!.days;
      expect(
        [for (final d in days.take(7)) d.cigarettes],
        [5, 5, 2, 9, 9, 9, 9],
      );
    });

    test('are still asked about when only the location changed', () async {
      now = DateTime(2026, 3, 7, 12);
      await next.store.follow(goa);
      expect((await next.store.load()).phase, AppPhase.catchUp);
    });
  });

  test('old air also comes with a lung that arrives in a backup', () async {
    final next = another();
    await phone.signIn('ann');
    await next.signIn('ann');
    await next.onboard('Puff', baseline: 0);
    await next.store.sync(next.cloud);
    now = DateTime(2026, 9, 1, 12);
    await phone.store.sync(phone.cloud);
    await phone.store.refreshAir();
    expect((await phone.store.load()).lung!.days[3].airEstimated, isFalse);
  });
}
