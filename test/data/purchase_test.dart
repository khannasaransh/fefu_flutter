import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late DateTime now;
  late FakeServer server;
  late AppDatabase db;
  late AppStore store;
  late FakeCloud cloud;

  AppStore open(AppDatabase db, {bool sells = true}) => AppStore(
    db: db,
    clock: () => now,
    air: FakeAir()..levels = {delhi.cell: 11},
    sells: sells,
  );

  setUp(() {
    now = DateTime(2026, 3, 1, 12);
    server = FakeServer();
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    store = open(db);
    cloud = FakeCloud(server, () => now);
  });

  /// The app on another phone, or here after it was installed again.
  (AppStore, FakeCloud) anotherPhone() {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    return (open(db), FakeCloud(server, () => now));
  }

  Future<void> begin({double baseline = 0, AppStore? on}) =>
      (on ?? store).completeOnboarding(
        lungName: 'Puff',
        age: 30,
        baseline: baseline,
        place: delhi,
      );

  Future<AppSnapshot> load() async {
    await store.refreshAir();
    return store.load();
  }

  Future<Ownership> owned() async => (await load()).owned;

  /// Pays for the next lung and tells the server.
  Future<StoreClaim> buy() async {
    final claim = server.pay((await owned()).next, now);
    await store.settlePurchases(cloud, [claim]);
    return claim;
  }

  /// As if the lung had just died like this, on the day before.
  Future<void> die(DeathCause cause, {int daysAgo = 1}) async {
    final lung = (await load()).lung!;
    await letDie(db, lung, cause, at: now, daysAgo: daysAgo);
    expect((await load()).phase, AppPhase.dead);
  }

  void days(int count) =>
      now = DateTime(now.year, now.month, now.day + count, now.hour);

  group('the first seven days', () {
    test('are free, and then the lung stands still', () async {
      await begin();
      expect((await owned()).trialEnd, DateTime(2026, 3, 8, 12));
      now = DateTime(2026, 3, 8, 11, 59);
      expect((await owned()).paused, isNull);
      now = DateTime(2026, 3, 8, 12);
      final then = (await load()).lung!;
      now = DateTime(2026, 6, 1);
      final app = await load();
      expect(app.phase, AppPhase.alive);
      expect(app.owned.paused, PauseReason.notBought);
      expect(app.lung!.state.lungAge, then.state.lungAge);
      expect(app.lung!.state.health, then.state.health);
    });

    test('a paused lung cannot die, whatever is logged', () async {
      await begin(baseline: 20);
      days(8);
      for (var i = 0; i < 40; i++) {
        await store.setTodayTotal(200);
        days(1);
      }
      final app = await load();
      expect(app.phase, AppPhase.alive);
      expect(app.lung!.state.isCritical, isFalse);
      // But the user's own days are kept.
      expect(app.lung!.finishedDays.last.logged, 200);
    });

    test('are not there where nothing is sold', () async {
      store = open(db, sells: false);
      await begin();
      days(100);
      final own = await owned();
      expect((own.paused, own.trialEnd, own.sells), (null, null, false));
    });

    test('do not come to a lung from before the prices', () async {
      store = open(db, sells: false);
      await begin();
      // The update that sells.
      store = open(db);
      days(100);
      final own = await owned();
      expect((own.paused, own.trialEnd), (null, null));
      expect(own.next, LungItem.first);
    });
  });

  group('buying', () {
    test('lets the same lung go on, and the pause does not count', () async {
      await begin();
      days(7);
      final before = (await load()).lung!;
      days(10);
      expect((await load()).lung!.state.lungAge, before.state.lungAge);
      await buy();
      expect((await owned()).isBought, isTrue);
      days(2);
      final after = (await load()).lung!;
      expect(after.id, before.id);
      // Two real days are twenty sim days.
      expect(
        after.state.lungAge - before.state.lungAge,
        closeTo(20 / 365, 1e-9),
      );
    });

    test('is looked for again when the last answer got lost', () async {
      await begin();
      final first = await buy();
      final claims = [first];
      server.refund(first);
      server.broken.add('settlePurchases');
      final asked = store.settlePurchases(cloud, claims);
      await expectLater(asked, throwsException);
      server.broken.clear();
      await store.settlePurchases(cloud, claims, anew: false);
      expect((await owned()).next, LungItem.first);
    });

    test('in the free days leaves no pause at all', () async {
      await begin();
      days(3);
      await buy();
      final own = await owned();
      expect((own.trialEnd, own.isBought), (null, true));
      days(30);
      final app = await load();
      expect(app.owned.paused, isNull);
      expect(app.lung!.days.any((d) => d.paused), isFalse);
    });

    test('lasts without a connection', () async {
      await begin();
      await buy();
      cloud.offline = true;
      days(300);
      await expectLater(store.settlePurchases(cloud, []), throwsException);
      expect((await owned()).paused, isNull);
    });

    test('unlocks nothing until our server has seen the payment', () async {
      await begin();
      days(8);
      final claim = server.pay(LungItem.first, now);
      cloud.offline = true;
      await expectLater(store.settlePurchases(cloud, [claim]), throwsException);
      expect((await owned()).paused, PauseReason.notBought);
      // The app is closed, and opened again later.
      store = open(db);
      cloud.offline = false;
      await store.settlePurchases(cloud, [claim], anew: false);
      expect((await owned()).paused, isNull);
    });

    test('a slow payment unlocks the lung when the money is there', () async {
      await begin();
      days(8);
      const slow = StoreClaim(
        store: 'google',
        item: LungItem.first,
        token: 'token0',
      );
      final answer = await store.settlePurchases(cloud, [slow]);
      expect(answer!.waiting, isTrue);
      expect((await owned()).paused, isNotNull);
      server.pay(LungItem.first, now);
      await store.settlePurchases(cloud, [slow], anew: false);
      expect((await owned()).paused, isNull);
    });

    test('the server is only asked when there is something to say', () async {
      await begin();
      int asked() => cloud.asked.where((a) => a == 'settlePurchases').length;
      await store.settlePurchases(cloud, [], anew: false);
      expect(asked(), 0);
      final claim = await buy();
      expect(asked(), 1);
      await store.settlePurchases(cloud, [claim], anew: false);
      expect(asked(), 1);
      days(1);
      await store.settlePurchases(cloud, [claim], anew: false);
      expect(asked(), 2, reason: 'a refund is looked for once a day');
    });
  });

  group('a refund', () {
    test('pauses the lung and says why', () async {
      await begin();
      final claim = await buy();
      days(20);
      server.refund(claim);
      await store.settlePurchases(cloud, [claim]);
      final own = await owned();
      expect(own.paused, PauseReason.refunded);
      expect(own.next, LungItem.first, reason: 'the price does not go up');
      final before = (await load()).lung!.state;
      days(20);
      expect((await load()).lung!.state.lungAge, before.lungAge);
      await buy();
      expect((await owned()).paused, isNull);
    });

    test('in the free days leaves the rest of them', () async {
      await begin();
      final claim = await buy();
      server.refund(claim);
      await store.settlePurchases(cloud, [claim]);
      expect((await owned()).paused, isNull);
      expect((await owned()).trialEnd, DateTime(2026, 3, 8, 12));
      days(8);
      expect((await owned()).paused, PauseReason.refunded);
    });
  });

  group('after installing the app again', () {
    test('a purchase brings back the right to a lung', () async {
      await begin();
      final claim = await buy();
      final (store2, cloud2) = anotherPhone();
      // By itself it takes nothing from another phone.
      final answer = await store2.settlePurchases(cloud2, [claim]);
      expect(answer, isNull);
      await store2.settlePurchases(cloud2, [claim], take: true);
      expect((await store2.load()).phase, AppPhase.onboarding);
      await begin(on: store2);
      final own = (await store2.load()).owned;
      expect((own.isBought, own.trialEnd), (true, null));

      // It pays for one lung, so the other phone's stands still.
      days(8);
      await store.settlePurchases(cloud, []);
      expect((await owned()).paused, PauseReason.moved);
      // And back again.
      await store.settlePurchases(cloud, [claim], take: true);
      expect((await owned()).paused, isNull);
      await store2.settlePurchases(cloud2, []);
      expect((await store2.load()).owned.paused, PauseReason.moved);
    });

    test('a dead lung does not come back for free', () async {
      await begin();
      final claim = await buy();
      days(40);
      await die(DeathCause.crisis);
      await store.settlePurchases(cloud, []);

      final (store2, cloud2) = anotherPhone();
      await store2.settlePurchases(cloud2, [claim], take: true);
      await begin(on: store2);
      final own = (await store2.load()).owned;
      expect(own.paused, PauseReason.notBought, reason: 'no second trial');
      expect(own.next, LungItem.second, reason: 'the same price step');
    });

    test('a phone that lost its hidden account keeps its lung', () async {
      await begin();
      final claim = await buy();
      cloud.accountId = null;
      await store.settlePurchases(cloud, [claim]);
      expect((await owned()).isBought, isTrue);
      days(8);
      expect((await owned()).paused, isNull);
    });

    test('counts from the same moment on two phones', () async {
      await begin(baseline: 10);
      Future<Keep?> choose(_, _) async => Keep.there;
      await store.signIn(cloud, proofOf('ann'), choose: choose);
      final (other, otherCloud) = anotherPhone();
      await other.signIn(otherCloud, proofOf('ann'), choose: choose);
      days(10);
      final claim = await buy();
      // The other one hears of it from the store, before the records arrive.
      days(2);
      await other.settlePurchases(otherCloud, [claim]);
      for (final (phone, cloud) in [(store, cloud), (other, otherCloud)]) {
        expect(await phone.sync(cloud), isTrue);
      }
      Future<List<int>> steps(AppStore phone) async => [
        for (final d in (await phone.load()).lung!.days) d.steps,
      ];
      expect(await steps(other), await steps(store));
    });

    test('signing in with Google takes the purchase along', () async {
      await begin();
      await buy();
      // The Google account is there already, without a lung.
      server.googles['ann'] = server.add();
      await store.signIn(
        cloud,
        proofOf('ann'),
        choose: (_, _) async => fail('There is only one lung'),
      );
      await store.settlePurchases(cloud, []);
      days(8);
      expect((await owned()).paused, isNull);
      expect(server.payments.values.single.account, cloud.accountId);
    });
  });

  group('a new lung after a death', () {
    /// The first one was bought and has died of a crisis, too late for a free
    /// replacement.
    Future<void> lost({int count = 1}) async {
      await begin();
      for (var i = 0; i < count; i++) {
        await buy();
        if (i > 0) expect(await store.startNewLung('Next'), isTrue);
        days(40);
        await die(DeathCause.crisis);
      }
    }

    test('costs the next price each time, until it goes up no more', () async {
      await begin();
      final prices = <LungItem>[];
      for (var i = 0; i < 6; i++) {
        final next = (await owned()).next;
        prices.add(next);
        expect(next.hasLastPrice, i >= 3);
        if (i > 0) {
          expect((await owned()).mustBuy, isTrue);
          expect(await store.startNewLung('Too early'), isFalse);
          expect((await load()).phase, AppPhase.dead);
        }
        await buy();
        if (i > 0) expect(await store.startNewLung('Next'), isTrue);
        final lung = (await load()).lung!;
        expect(lung.state.health, greaterThan(99), reason: 'it is new');
        expect((await owned()).isBought, isTrue);
        days(40);
        await die(DeathCause.crisis);
      }
      expect(prices, [
        LungItem.first,
        LungItem.second,
        LungItem.third,
        LungItem.fourth,
        LungItem.later,
        LungItem.later,
      ]);
      expect((await load()).memorials, hasLength(6));
    });

    test('is free after old age, however often', () async {
      await begin();
      await buy();
      for (var i = 0; i < 3; i++) {
        days(1000);
        await die(DeathCause.lifespan);
        expect((await owned()).hasRight, isTrue);
        expect(await store.startNewLung('Next'), isTrue);
        final own = await owned();
        expect((own.isBought, own.next), (true, LungItem.second));
      }
    });

    for (final (day, isFree) in [(30, true), (31, false)]) {
      test('after a crisis on day $day is ${isFree ? '' : 'not '}'
          'free', () async {
        await begin();
        await buy();
        days(day);
        await die(DeathCause.crisis, daysAgo: 0);
        expect((await owned()).hasRight, isFree);
        expect((await owned()).next, LungItem.second);
      });
    }

    test('is replaced for free only once', () async {
      await begin();
      await buy();
      days(5);
      await die(DeathCause.crisis);
      expect((await owned()).hasRight, isTrue);
      expect(await store.startNewLung('Second'), isTrue);
      days(5);
      await die(DeathCause.crisis);
      final own = await owned();
      expect((own.hasRight, own.next), (false, LungItem.second));
    });

    test('is the first bought one after a death in the free days', () async {
      await begin();
      days(6);
      await die(DeathCause.crisis);
      final own = await owned();
      expect((own.mustBuy, own.next), (true, LungItem.first));
      await buy();
      expect(await store.startNewLung('Second'), isTrue);
      expect((await owned()).trialEnd, isNull, reason: 'no second trial');
      expect((await owned()).isBought, isTrue);
    });

    test('is not lost when it was bought for one already dead', () async {
      await begin();
      days(3);
      await buy();
      // The air was missing for a while, so the death was not known yet.
      await die(DeathCause.crisis, daysAgo: 2);
      expect((await owned()).hasRight, isTrue);
    });

    test('is the first bought one after a lung from before', () async {
      store = open(db, sells: false);
      await begin();
      store = open(db);
      days(40);
      await die(DeathCause.crisis);
      final own = await owned();
      expect((own.mustBuy, own.next), (true, LungItem.first));
    });

    test('is free where nothing is sold', () async {
      store = open(db, sells: false);
      await begin();
      await die(DeathCause.crisis);
      expect((await owned()).mustBuy, isFalse);
      expect(await store.startNewLung('Second'), isTrue);
      days(100);
      expect((await owned()).paused, isNull);
    });

    test('keeps the settings', () async {
      await begin(baseline: 7);
      await store.updateHabits(purifier: true);
      await store.updatePrefs(look: CharacterLook.nova);
      await buy();
      days(40);
      await store.setTodayTotal(7);
      await die(DeathCause.crisis);
      await buy();
      await store.startNewLung('Second');
      final app = await load();
      expect((app.habits.baseline, app.habits.purifier), (7, true));
      expect(app.look, CharacterLook.nova);
    });

    test('can wait, and everything free still works', () async {
      await lost();
      await store.waitWithNewLung();
      var app = await load();
      expect(app.phase, AppPhase.noLung);
      expect(app.lung, isNull);
      expect(app.today!.pm25, 11);
      expect(app.memorials.single.name, 'Puff');
      await store.updateHabits(baseline: 5);
      await store.logCigarette();
      await store.logCigarette();
      await store.undoCigarette();
      app = await load();
      expect(app.today!.logged, 1);
      expect(app.triggers.all, hasLength(1));
      expect(app.offersCravingHelp, isTrue);

      // Later it costs the same, and the time between is no absence.
      days(60);
      app = await load();
      expect((app.phase, app.owned.next), (AppPhase.noLung, LungItem.second));
      await buy();
      expect((await load()).phase, AppPhase.noLung);
      expect(await store.startNewLung('Second'), isTrue);
      expect((await load()).phase, AppPhase.alive);
    });

    test('without one, everything can still be deleted', () async {
      await lost();
      await store.waitWithNewLung();
      await store.sync(cloud);
      expect(await store.records(), isNotEmpty);
      await store.deleteEverything(cloud);
      expect((await load()).phase, AppPhase.onboarding);
      expect(server.payments.values.single.account, isNull);
      expect(server.payments.values.single.purchase.spent, isTrue);
    });
  });

  group('while the lung stands still', () {
    test('days away are no absence', () async {
      await begin(baseline: 5);
      days(6);
      await load();
      // Two days until the pause, and many after it.
      days(20);
      expect((await load()).phase, AppPhase.alive);
    });

    test('but those before the pause are', () async {
      await begin(baseline: 5);
      days(1);
      await load();
      days(20);
      expect((await load()).phase, AppPhase.catchUp);
      await store.answerCatchUp(3);
      final app = await load();
      expect(app.phase, AppPhase.alive);
      expect(app.isPaused, isTrue);
    });

    test('nothing is told about it, and nobody is asked for it', () async {
      await begin(baseline: 5);
      days(5);
      now = DateTime(2026, 3, 6, 21);
      expect(
        [
          for (final n in (await load()).notices)
            if (n.type == NoticeType.eveningCheck) dayOf(n.at) - dayOf(now),
        ],
        [1],
        reason: 'only until the free days end',
      );
      now = DateTime(2026, 3, 9, 19);
      final app = await load();
      expect(app.askSmokeFree, isFalse);
      expect(app.notices.where((n) => n.type.isAboutLung), isEmpty);
    });
  });

  group('a gift', () {
    /// Someone else, who pays for a gift. Gives them and its code.
    Future<(AppStore, FakeCloud, StoreClaim, String)> giver() async {
      final (store2, cloud2) = anotherPhone();
      await begin(on: store2);
      final claim = server.pay(LungItem.gift, now);
      await store2.settlePurchases(cloud2, [claim]);
      final app = await store2.load();
      return (store2, cloud2, claim, app.gifts.single.code);
    }

    Future<CodeResult?> use(String code) async =>
        (await store.settlePurchases(cloud, [], code: code))?.code;

    test('is no lung for whoever pays for it', () async {
      final (giver2, _, _, _) = await giver();
      final app = await giver2.load();
      expect(app.gifts.single.state, GiftState.unused);
      expect(
        (app.owned.isBought, app.owned.hasRight, app.owned.next),
        (false, false, LungItem.first),
      );
      expect(app.owned.trialEnd, isNotNull);
    });

    test('is found when the answer about its payment was lost', () async {
      await begin();
      final claim = server.pay(LungItem.gift, now);
      server.broken.add('answer');
      await expectLater(store.settlePurchases(cloud, [claim]), throwsException);
      server.broken.clear();
      // The store has forgotten it by now, and nobody taps anything.
      await store.settlePurchases(cloud, [], anew: false);
      expect((await load()).gifts.single.state, GiftState.unused);
      // Then there is nothing more to ask.
      cloud.asked.clear();
      await store.settlePurchases(cloud, [], anew: false);
      expect(cloud.asked, isEmpty);
    });

    test('is not wasted on a lung that is free anyway', () async {
      final free = AppStore(
        db: AppDatabase(NativeDatabase.memory()),
        clock: () => now,
        air: FakeAir(),
      );
      await begin(on: free);
      expect((await free.load()).owned.isFree, isTrue);
      await begin();
      expect((await owned()).isFree, isFalse);
      expect((await owned()).canUseGift, isTrue);
    });

    test('lets a paused lung go on, as the first bought one', () async {
      final (_, _, _, code) = await giver();
      await begin();
      days(20);
      expect((await owned()).canUseGift, isTrue);
      expect(await use(code), CodeResult.done);
      final own = await owned();
      expect((own.paused, own.isBought, own.isGift), (null, true, true));
      expect((own.next, own.canUseGift), (LungItem.second, false));
      // Without a connection, too.
      days(3);
      expect((await owned()).paused, isNull);
      expect((await load()).lung!.states.last.death, isNull);
      // Thirty days from when it was used, and not from when it was paid.
      days(20);
      await die(DeathCause.crisis);
      expect((await owned()).hasRight, isTrue);
    });

    test('in the free days leaves no pause', () async {
      final (_, _, _, code) = await giver();
      await begin();
      days(2);
      await use(code);
      days(30);
      expect((await owned()).trialEnd, isNull);
      expect((await owned()).paused, isNull);
    });

    test('is not for someone who has bought a lung', () async {
      final (_, _, _, code) = await giver();
      await begin();
      await buy();
      expect((await owned()).canUseGift, isFalse);
      expect(await use(code), CodeResult.bought);
      // It can be passed on.
      final (store3, cloud3) = anotherPhone();
      await begin(on: store3);
      final answer = await store3.settlePurchases(cloud3, [], code: code);
      expect(answer!.code, CodeResult.done);
    });

    test(
      'that was given back pauses the lung, and a new one can be used',
      () async {
        final (giver2, cloud2, claim, code) = await giver();
        await begin();
        await use(code);
        server.refund(claim);
        days(9);
        await store.settlePurchases(cloud, []);
        final own = await owned();
        expect((own.paused, own.isGift), (PauseReason.refunded, true));
        expect((own.next, own.canUseGift), (LungItem.first, true));
        await giver2.settlePurchases(cloud2, []);
        expect((await giver2.load()).gifts.single.state, GiftState.refunded);
      },
    );

    test('comes back with its own code after a new install', () async {
      final (_, _, _, code) = await giver();
      await begin();
      await use(code);
      final own = (await owned()).giftCode!;
      expect(own, isNot(code));

      final (store3, cloud3) = anotherPhone();
      await begin(on: store3);
      expect(
        (await store3.settlePurchases(cloud3, [], code: code))!.code,
        CodeResult.used,
      );
      await store3.settlePurchases(cloud3, [], code: own);
      expect((await store3.load()).owned.isBought, isTrue);
      days(8);
      await store.settlePurchases(cloud, []);
      expect((await owned()).paused, PauseReason.moved);
      expect((await owned()).giftCode, isNull, reason: 'it is not theirs now');
    });

    test('still works after the giver has deleted everything', () async {
      final (giver2, cloud2, _, code) = await giver();
      await giver2.deleteEverything(cloud2);
      expect((await giver2.load()).gifts, isEmpty);
      await begin();
      expect(await use(code), CodeResult.done);
    });

    test('goes along when the giver signs in with Google', () async {
      final (_, _, _, _) = await giver();
      final claim = server.pay(LungItem.gift, now);
      await begin();
      await store.settlePurchases(cloud, [claim]);
      server.googles['ann'] = server.add();
      await store.signIn(cloud, proofOf('ann'), choose: (_, _) async => null);
      final answer = await store.settlePurchases(cloud, []);
      expect(answer!.gifts, hasLength(1));
    });
  });
}
