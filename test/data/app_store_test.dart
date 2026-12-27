import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

void main() {
  late FakeAir air;
  late AppDatabase db;
  late DateTime now;

  AppStore open() => AppStore(db: db, clock: () => now, air: air);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1);
    air = FakeAir();
  });
  tearDown(() => db.close());

  Future<AppStore> onboarded({double baseline = 5}) async {
    final store = open();
    await store.completeOnboarding(
      lungName: 'Puff',
      age: 30,
      baseline: baseline,
      place: delhi,
    );
    return store;
  }

  test('a new install starts at onboarding', () async {
    expect((await open().load()).phase, AppPhase.onboarding);
  });

  test('onboarding brings a healthy, named lung to life', () async {
    final s = await (await onboarded()).load();
    expect(s.phase, AppPhase.alive);
    expect(s.lung!.name, 'Puff');
    expect(s.lung!.state.health, 100);
    expect(s.lung!.state.lungAge, 30);
    expect(s.place, delhi);
    expect(s.habits.baseline, 5);
  });

  test('a clock that was ahead at the birth does not stop the app', () async {
    now = DateTime(2026, 3, 9);
    final store = await onboarded();
    now = DateTime(2026, 3, 2);
    final s = await store.load();
    expect(s.phase, AppPhase.alive);
    expect(s.lung!.state.health, 100);
    // And what is logged meanwhile counts.
    await store.logCigarette();
    expect((await store.load()).today!.logged, 1);
    expect(await store.refreshAir(), isTrue);
    expect((await store.load()).today!.airEstimated, isFalse);
  });

  group('logging', () {
    test('taps are counted, and undo takes one back', () async {
      final store = await onboarded();
      now = DateTime(2026, 3, 1, 12);
      await store.logCigarette();
      await store.logCigarette();
      expect((await store.load()).lung!.today.logged, 2);
      await store.undoCigarette();
      expect((await store.load()).lung!.today.logged, 1);
    });

    test('undoing the only tap is not a smoke-free day', () async {
      final store = await onboarded();
      await store.logCigarette();
      await store.undoCigarette();
      expect((await store.load()).lung!.today.logged, isNull);
    });

    test('undoing the only tap brings a smoke-free answer back', () async {
      final store = await onboarded();
      await store.confirmSmokeFree();
      await store.logCigarette();
      await store.undoCigarette();
      expect((await store.load()).lung!.today.logged, 0);
      await store.logCigarette();
      await store.logCigarette();
      await store.undoCigarette();
      await store.undoCigarette();
      expect((await store.load()).lung!.today.logged, 0, reason: 'two taps');
    });

    test('undo with nothing logged does nothing', () async {
      final store = await onboarded();
      await store.undoCigarette();
      expect((await store.load()).lung!.today.logged, isNull);
    });

    test('undo keeps every earlier record', () async {
      final store = await onboarded();
      await store.logCigarette();
      final before = await db.select(db.records).get();
      await store.undoCigarette();
      final after = await db.select(db.records).get();
      expect(after, containsAll(before));
      expect(after.length, before.length + 1);
    });

    test('a daily total can be set directly', () async {
      final store = await onboarded();
      await store.setTodayTotal(9);
      expect((await store.load()).lung!.today.logged, 9);
    });

    test('everything survives a restart', () async {
      final store = await onboarded();
      await store.logCigarette();
      await store.setN95(true);
      await store.updateHabits(baseline: 3, hoursOutside: 6, purifier: true);
      final s = await open().load();
      expect(s.lung!.today.logged, 1);
      expect(s.lung!.today.n95, isTrue);
      expect(s.habits.baseline, 3);
      expect(s.habits.hoursOutside, 6);
      expect(s.habits.purifier, isTrue);
    });
  });

  group('evening smoke-free check', () {
    test('is asked from 18:00 when a smoker has logged nothing', () async {
      final store = await onboarded();
      now = DateTime(2026, 3, 1, 17, 59);
      expect((await store.load()).askSmokeFree, isFalse);
      now = DateTime(2026, 3, 1, 18);
      expect((await store.load()).askSmokeFree, isTrue);
      await store.confirmSmokeFree();
      final s = await store.load();
      expect(s.askSmokeFree, isFalse);
      expect(s.lung!.today.cigarettes, 0);
    });

    test('is never asked of non-smokers', () async {
      final store = await onboarded(baseline: 0);
      now = DateTime(2026, 3, 1, 20);
      expect((await store.load()).askSmokeFree, isFalse);
    });
  });

  group('air quality', () {
    test('is fetched for where the user is and feeds the lung', () async {
      final store = await onboarded(baseline: 0);
      expect((await store.load()).lung!.today.airEstimated, isTrue);
      await store.refreshAir();
      final today = (await store.load()).lung!.today;
      expect(today.airEstimated, isFalse);
      expect(today.airDose, closeTo(1, 1e-9));
    });

    test('is backfilled for days the app was closed', () async {
      final store = await onboarded(baseline: 0);
      await store.refreshAir();
      now = DateTime(2026, 3, 11);
      air.levels = {delhi.cell: 44};
      await store.refreshAir();
      final days = (await store.load()).lung!.days;
      expect(days.any((d) => d.airEstimated), isFalse);
      expect(days[5].airDose, closeTo(2, 1e-9));
    });

    test('follows the user from one city to the next', () async {
      air.levels[goa.cell] = 220;
      final store = await onboarded(baseline: 0);
      now = DateTime(2026, 3, 3);
      await store.setPlace(goa);
      now = DateTime(2026, 3, 4, 12);
      await store.refreshAir();
      final s = await store.load();
      expect(s.place, goa);
      expect(s.lung!.days.map((d) => d.pm25.round()), [22, 22, 220, 220]);
    });

    test('is not fetched again within three hours', () async {
      final store = await onboarded();
      await store.refreshAir();
      now = now.add(const Duration(hours: 2));
      await store.refreshAir();
      expect(air.calls, hasLength(1));
      now = now.add(const Duration(hours: 2));
      await store.refreshAir();
      expect(air.calls, hasLength(2));
    });

    test('that was only a forecast is fetched again days later', () async {
      final store = await onboarded(baseline: 0);
      now = DateTime(2026, 3, 1, 12);
      await store.refreshAir();
      // The app stays closed, and the rest of the 1st turns out worse.
      now = DateTime(2026, 3, 9, 12);
      air.levels = {delhi.cell: 44};
      await store.refreshAir();
      expect(
        (await store.load()).lung!.days.first.pm25,
        greaterThan(22),
        reason: 'not what was forecast',
      );
    });

    test('that was a forecast is fetched where the user has left', () async {
      air.levels[goa.cell] = 220;
      final store = await onboarded(baseline: 0);
      now = DateTime(2026, 3, 1, 12);
      await store.refreshAir();
      air.levels[delhi.cell] = 44;
      now = DateTime(2026, 3, 1, 23);
      await store.setPlace(goa);
      air.calls.clear();
      now = DateTime(2026, 3, 5, 12);
      await store.refreshAir();
      expect(air.calls.map((c) => c.cell).toSet(), {delhi.cell, goa.cell});
    });

    test('being offline keeps the app working and is retried', () async {
      air.offline = true;
      final store = await onboarded();
      expect(await store.refreshAir(), isFalse);
      expect((await store.load()).phase, AppPhase.alive);
      air.offline = false;
      expect(await store.refreshAir(), isTrue);
      expect((await store.load()).lung!.today.airEstimated, isFalse);
    });
  });

  group('the air of a city one only asks about', () {
    test('covers the days that are over, and changes nothing else', () async {
      air.levels[goa.cell] = 44;
      final store = await onboarded();
      now = DateTime(2026, 3, 4, 12);
      await store.refreshAir();
      final records = await db.select(db.records).get();
      final pm25 = await store.pm25In(goa);
      expect(
        pm25.keys,
        [for (var d = 1; d <= 3; d++) DateTime(2026, 3, d)].map(dayOf),
      );
      expect(pm25.values.toSet(), {44});
      expect(await db.select(db.records).get(), records);
      final s = await store.load();
      expect(s.place, delhi);
      expect(s.lung!.days.map((d) => d.pm25.round()).toSet(), {22});
    });

    test('goes back 90 days for an older lung', () async {
      air.levels[goa.cell] = 44;
      final store = await onboarded(baseline: 0);
      now = DateTime(2026, 8, 1, 12);
      final pm25 = await store.pm25In(goa);
      expect(pm25, hasLength(90));
      expect(pm25.keys.first, dayOf(now) - 90);
    });

    test('is downloaded once, also for later without a connection', () async {
      air.levels[goa.cell] = 44;
      final store = await onboarded();
      now = DateTime(2026, 3, 4, 12);
      final first = await store.pm25In(goa);
      final calls = air.calls.length;
      air.offline = true;
      expect(await store.pm25In(goa), first);
      expect(air.calls, hasLength(calls));
    });

    test(
      'throws when it cannot be reached, and is empty when there is none',
      () async {
        final store = await onboarded();
        now = DateTime(2026, 3, 4, 12);
        expect(await store.pm25In(goa), isEmpty);
        air.offline = true;
        await expectLater(store.pm25In(goa), throwsException);
      },
    );

    test('does not get in the way of moving there', () async {
      air.levels[goa.cell] = 44;
      final store = await onboarded();
      now = DateTime(2026, 3, 4, 12);
      await store.pm25In(goa);
      await store.setPlace(goa);
      now = DateTime(2026, 3, 4, 13);
      await store.refreshAir();
      expect((await store.load()).lung!.today.airEstimated, isFalse);
    });
  });

  test('a lung knows where it mostly was on each day', () async {
    final store = await onboarded();
    now = DateTime(2026, 3, 2, 20);
    await store.setPlace(goa);
    now = DateTime(2026, 3, 3, 12);
    expect((await store.load()).lung!.places, ['Delhi', 'Delhi', 'Goa']);
  });

  group('coming back after an absence', () {
    test('of 3 days asks one question, whose answer fills the gap', () async {
      final store = await onboarded();
      await store.load();
      now = DateTime(2026, 3, 6, 9);
      expect((await store.load()).phase, AppPhase.catchUp);
      expect((await open().load()).phase, AppPhase.catchUp);
      await store.answerCatchUp(12);
      final s = await store.load();
      expect(s.phase, AppPhase.alive);
      expect(s.lung!.days.take(5).map((d) => d.cigarettes), [
        5,
        12,
        12,
        12,
        12,
      ]);
    });

    test('of 2 days asks nothing', () async {
      final store = await onboarded();
      await store.load();
      now = DateTime(2026, 3, 3, 9);
      expect((await store.load()).phase, AppPhase.alive);
    });

    test('asks non-smokers nothing', () async {
      final store = await onboarded(baseline: 0);
      await store.load();
      now = DateTime(2026, 3, 20);
      expect((await store.load()).phase, AppPhase.alive);
    });
  });

  group('death', () {
    /// 60 a day in clean air kills every lung within 90 days (model spec).
    Future<AppStore> neglected() async {
      air.levels = {delhi.cell: 0};
      final store = await onboarded(baseline: 60);
      await store.load();
      now = DateTime(2026, 5, 29, 9);
      return store;
    }

    test('waits for the catch-up answer', () async {
      final store = await neglected();
      await store.refreshAir();
      expect((await store.load()).phase, AppPhase.catchUp);
      await store.answerCatchUp(0);
      expect((await store.load()).phase, AppPhase.alive);
    });

    test('leaves only the air to tell about, without a new lung', () async {
      final store = await neglected();
      await store.refreshAir();
      await store.answerCatchUp(60);
      await store.refreshAir();
      expect((await store.load()).phase, AppPhase.dead);
      await store.waitWithNewLung();
      expect((await store.load()).noticeTypes, [NoticeType.air]);
    });

    test('is not final while air data is missing', () async {
      final store = await neglected();
      await store.answerCatchUp(60);
      final waiting = await store.load();
      expect(waiting.phase, AppPhase.alive);
      expect(waiting.lung!.state.isCritical, isTrue);
      await store.refreshAir();
      expect((await store.load()).phase, AppPhase.dead);
    });

    test('puts the lung on the memorial wall for good', () async {
      final store = await neglected();
      await store.refreshAir();
      await store.answerCatchUp(60);
      final s = await store.load();
      expect(s.phase, AppPhase.dead);
      final m = s.memorials.single;
      expect(m.name, 'Puff');
      expect(m.cause, DeathCause.crisis);
      expect(m.bornDay, dayOf(DateTime(2026, 3, 1)));
      expect(m.diedDay, inExclusiveRange(m.bornDay, dayOf(now)));
      expect(m.age, inExclusiveRange(30, 33));
      expect(m.averageDose, closeTo(60, 1));
      // Loading again, or on another day, must not add a second death.
      now = DateTime(2026, 5, 30);
      final again = await open().load();
      expect(again.memorials, hasLength(1));
      expect(again.memorials.single.diedDay, m.diedDay);
    });

    test('is followed by a healthy new lung at the current real age', () async {
      final store = await neglected();
      await store.refreshAir();
      await store.answerCatchUp(60);
      await store.load();
      now = DateTime(2027, 3, 1);
      await store.startNewLung('Second Wind');
      final s = await store.load();
      expect(s.phase, AppPhase.alive);
      expect(s.lung!.name, 'Second Wind');
      expect(s.lung!.state.health, 100);
      expect(s.lung!.state.lungAge, closeTo(31, 0.01));
      expect(s.habits.baseline, 60);
      expect(s.place, delhi);
      expect(s.memorials, hasLength(1));
    });
  });

  group('cloud backup', () {
    test('restores the same lung on an empty device', () async {
      final cloud = FakeCloud();
      final store = await onboarded();
      await store.logCigarette();
      expect(await store.sync(cloud), isTrue);

      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      final restored = AppStore(db: other, clock: () => now, air: air);
      await restored.sync(cloud);
      final s = await restored.load();
      expect(s.lung!.id, (await store.load()).lung!.id);
      expect(s.lung!.today.logged, 1);
    });

    test('syncing twice changes nothing', () async {
      final cloud = FakeCloud();
      final store = await onboarded();
      await store.logCigarette();
      await store.sync(cloud);
      final count = cloud.rows.length;
      await store.sync(cloud);
      expect(cloud.rows, hasLength(count));
      expect((await store.load()).lung!.today.logged, 1);
    });

    test('offline changes are sent on the next sync', () async {
      final cloud = FakeCloud()..offline = true;
      final store = await onboarded();
      expect(await store.sync(cloud), isFalse);
      cloud.offline = false;
      expect(await store.sync(cloud), isTrue);
      expect(cloud.rows, isNotEmpty);
    });
  });

  group('preferences', () {
    test('the AQI scale follows the place until the user picks one', () async {
      final store = await onboarded();
      expect((await store.load()).aqiScale, AqiScale.india);
      await store.updatePrefs(aqiScale: AqiScale.us);
      expect((await store.load()).aqiScale, AqiScale.us);
      await store.updatePrefs(notices: {NoticeType.eveningCheck: false});
      expect((await store.load()).aqiScale, AqiScale.us);
      await store.updatePrefs(autoAqiScale: true);
      expect((await store.load()).aqiScale, AqiScale.india);
    });
  });

  group('evening reminders', () {
    List<DateTime> evenings(int from, int count) => [
      for (var i = 0; i < count; i++) DateTime(2026, 3, from + i, 20),
    ];

    Future<List<DateTime>> planned(AppStore store) async => [
      for (final n in (await store.load()).notices)
        if (n.type == NoticeType.eveningCheck) n.at,
    ];

    test('cover the next week and skip a day already answered', () async {
      final store = await onboarded();
      now = DateTime(2026, 3, 1, 9);
      expect(await planned(store), evenings(1, 7));
      await store.logCigarette();
      expect(await planned(store), evenings(2, 6));
    });

    test('stop when switched off, and never go to non-smokers', () async {
      final store = await onboarded();
      await store.updatePrefs(notices: {NoticeType.eveningCheck: false});
      expect(await planned(store), isEmpty);
      await store.updatePrefs(notices: {NoticeType.eveningCheck: true});
      await store.updateHabits(baseline: 0);
      expect(await planned(store), isEmpty);
    });
  });

  group('the look', () {
    test('is FeFu in the open sky, until something else is picked', () async {
      final store = await onboarded();
      var s = await store.load();
      expect((s.look, s.backdrop), (CharacterLook.fefu, Backdrop.sky));
      final before = s.lung!.state.health;
      await store.updatePrefs(look: CharacterLook.nova);
      await store.updatePrefs(backdrop: Backdrop.aurora);
      s = await open().load();
      expect((s.look, s.backdrop), (CharacterLook.nova, Backdrop.aurora));
      expect(s.lung!.state.health, before);
    });

    test('saved as Mochi, its first name, is FeFu', () async {
      final store = await onboarded();
      await store.updatePrefs(look: CharacterLook.nova);
      await db
          .into(db.records)
          .insert(
            RecordsCompanion.insert(
              id: 'older',
              kind: 'prefs',
              at: now.millisecondsSinceEpoch + 1,
              day: dayOf(now),
              payload: '{"look": "mochi"}',
            ),
          );
      expect((await store.load()).look, CharacterLook.fefu);
    });

    test('from a newer version is ignored', () async {
      final store = await onboarded();
      await store.updatePrefs(look: CharacterLook.duo);
      await db
          .into(db.records)
          .insert(
            RecordsCompanion.insert(
              id: 'newer',
              kind: 'prefs',
              at: now.millisecondsSinceEpoch + 1,
              day: dayOf(now),
              payload: '{"look": "dragon", "backdrop": "moon"}',
            ),
          );
      final s = await store.load();
      expect((s.look, s.backdrop), (CharacterLook.duo, Backdrop.sky));
    });
  });

  group('the plan', () {
    Future<LungPlan> plan(AppStore store) async => (await store.load()).plan!;

    test('shows a smoker what quitting would do', () async {
      air.levels = {delhi.cell: 0};
      final store = await onboarded();
      await store.refreshAir();
      final p = await plan(store);
      expect(p.smoked, 5);
      expect(p.asNow.health.last, closeTo(77, 1)); // From docs/lung-model.md.
      final quit = p.options.first;
      expect(quit.action, PlanAction.quit);
      expect(quit.healthGain, closeTo(23, 1));
      expect(quit.yearsGain, closeTo(80 - 76.8, 0.2));
      expect(p.asNow.yearsLost, hasLength(planDays + 1));
      expect(p.asNow.yearsLost.last, closeTo(80 - 76.8, 0.2));
    });

    test('never forecasts a death by infection, which is chance', () async {
      air.levels = {delhi.cell: 0};
      final store = await onboarded(baseline: 40);
      await store.refreshAir();
      final lung = (await store.load()).lung!;
      // The id seeds the infections. Half of these would die within 30 days.
      for (var i = 0; i < 20; i++) {
        final p = makePlan(
          lung: Lung(
            id: 'lung $i',
            name: lung.name,
            startAge: lung.startAge,
            usualAtBirth: lung.usualAtBirth,
            bornAt: lung.bornAt,
            days: lung.days,
            places: lung.places,
            states: lung.states,
          ),
          habits: const Habits(baseline: 40),
        );
        expect(p.asNow.health.last, greaterThan(40));
        // From docs/lung-model.md.
        expect(p.asNow.yearsLost.last, closeTo(80 - 62.1, 0.6));
      }
    });

    test('ranks what helps a non-smoker in dirty air', () async {
      air.levels = {delhi.cell: 125.4};
      final store = await onboarded(baseline: 0);
      await store.refreshAir();
      final p = await plan(store);
      expect(p.air, closeTo(5.7, 0.05));
      expect(p.asNow.health.last, closeTo(74, 1));
      expect(
        [for (final o in p.options) o.action],
        [PlanAction.purifier, PlanAction.mask],
      );
    });

    test('counts an N95 that is already worn', () async {
      air.levels = {delhi.cell: 330}; // 15 a day, or 13 with an N95.
      final store = await onboarded(baseline: 0);
      for (var day = 1; day <= 8; day++) {
        now = DateTime(2026, 3, day, 20);
        await store.setN95(true);
        await store.setTodayTotal(0);
        await store.refreshAir();
      }
      now = DateTime(2026, 3, 9, 9);
      await store.refreshAir();
      var p = await plan(store);
      expect(p.air, closeTo(13, 1e-9));
      final actions = [for (final o in p.options) o.action];
      expect(actions, [PlanAction.purifier], reason: 'an N95 adds nothing');

      // Once it is part of the plan, “if nothing changes” is without it.
      await store.planAlso(PlanAction.mask, true);
      p = await plan(store);
      expect(p.air, closeTo(15, 1e-9));
      expect(p.withPlan!.yearsLost.last, lessThan(p.asNow.yearsLost.last));
    });

    test('has nothing to suggest when all is well', () async {
      air.levels = {delhi.cell: 5};
      final store = await onboarded(baseline: 0);
      await store.refreshAir();
      expect((await plan(store)).options, isEmpty);
    });

    test('cutting down lowers the daily limit week by week to zero', () async {
      final store = await onboarded(baseline: 10);
      await store.planSmoking(PlanAction.cutDown);
      final limits = <int?>[];
      for (final day in [1, 7, 8, 15, 22, 29, 40]) {
        now = DateTime(2026, 3, day, 9);
        await store.setTodayTotal(0); // Being here keeps it from being away.
        limits.add((await plan(store)).limitToday);
      }
      expect(limits, [8, 8, 6, 4, 2, 0, 0]);
    });

    test('quitting sets the limit to zero, and can be called off', () async {
      final store = await onboarded(baseline: 10);
      expect((await plan(store)).limitToday, isNull);
      await store.planSmoking(PlanAction.quit);
      expect((await plan(store)).goal, PlanAction.quit);
      expect((await plan(store)).limitToday, 0);
      await store.planSmoking(null);
      expect((await plan(store)).goal, isNull);
      expect((await plan(store)).limitToday, isNull);
    });

    test('compares with the old habit, even after it is gone', () async {
      air.levels = {delhi.cell: 0};
      final store = await onboarded();
      await store.planSmoking(PlanAction.quit);
      for (var day = 1; day <= 10; day++) {
        now = DateTime(2026, 3, day, 22);
        await store.setTodayTotal(0);
        await store.load();
      }
      final p = await plan(store);
      expect(p.asNow.health.last, closeTo(77, 1));
      expect(p.withPlan!.health.last, closeTo(100, 0.5));
      expect(
        (await store.load()).smokeFreeDays!.inARow,
        9,
      ); // Today is not over.
    });

    test('counts the days that kept to the limit', () async {
      final store = await onboarded(baseline: 10);
      await store.planSmoking(PlanAction.cutDown);
      for (final (i, count) in [8, 9, 3].indexed) {
        now = DateTime(2026, 3, 1 + i, 22);
        await store.setTodayTotal(count);
        await store.load();
      }
      now = DateTime(2026, 3, 5, 9); // Nothing logged on the 4th.
      final p = await plan(store);
      expect(p.keptDays, 2);
      expect(p.loggedDays, 3);
      // The day is not over.
      await store.setTodayTotal(1);
      expect((await plan(store)).loggedDays, 3);
    });

    test('lists what is left to do today', () async {
      air.levels = {delhi.cell: 125.4};
      final store = await onboarded(baseline: 10);
      await store.planSmoking(PlanAction.cutDown);
      await store.planAlso(PlanAction.mask, true);
      await store.planAlso(PlanAction.purifier, true);
      Future<Map<PlanAction, PlanStepState>> today() async => {
        for (final s in (await plan(store)).today) s.action: s.state,
      };
      expect(await today(), {
        PlanAction.cutDown: PlanStepState.open,
        PlanAction.mask: PlanStepState.open,
        PlanAction.purifier: PlanStepState.open,
      });
      await store.setN95(true);
      await store.updateHabits(purifier: true);
      await store.setTodayTotal(9);
      expect(await today(), {
        PlanAction.cutDown: PlanStepState.missed,
        PlanAction.mask: PlanStepState.done,
        PlanAction.purifier: PlanStepState.done,
      });
      await store.planAlso(PlanAction.mask, false);
      expect((await today()).keys, isNot(contains(PlanAction.mask)));
    });

    test('finds the cleanest hours left today', () async {
      final store = await onboarded();
      now = DateTime(2026, 3, 1, 9);
      // Clean from 14:00 to 17:00, and even cleaner at night.
      air.shape = (h) {
        final local = DateTime.fromMillisecondsSinceEpoch(h * 3600000).hour;
        return switch (local) {
          14 || 15 || 16 => 0.4,
          < 6 || > 21 => 0.1,
          _ => 1.5,
        };
      };
      await store.refreshAir();
      expect((await plan(store)).cleanestHour, 14);
      now = DateTime(2026, 3, 1, 18);
      expect((await plan(store)).cleanestHour, isNull); // All the same by now.
    });
  });
}
