import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

WeekStep mask(int days) => WeekStep(StepKind.mask, days: days);
const purifier = WeekStep(StepKind.purifier, days: 1);

void main() {
  late FakeAir air;
  late AppDatabase db;
  late DateTime now;
  late AppStore store;

  /// The mean PM2.5 of each March day; 100 on the days not listed.
  late Map<int, double> pm;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1);
    pm = {};
    air = FakeAir()
      ..levels = {delhi.cell: 1}
      ..shape = (hour) {
        final at = DateTime.fromMillisecondsSinceEpoch(
          hour * Duration.millisecondsPerHour,
        );
        return at.month == 3 ? pm[at.day] ?? 100 : 100;
      };
    store = AppStore(db: db, clock: () => now, air: air);
  });
  tearDown(() => db.close());

  Future<void> born({double baseline = 0}) async {
    await store.completeOnboarding(
      lungName: 'Puff',
      age: 30,
      baseline: baseline,
      place: delhi,
    );
    await store.refreshAir();
  }

  /// Opens the app on each March day from [first] on, with or without an N95.
  /// Ends in the morning after the last one.
  Future<void> days(int first, List<bool> worn) async {
    for (final (i, on) in worn.indexed) {
      now = DateTime(2026, 3, first + i, 12);
      await store.refreshAir();
      if (on) await store.setN95(true);
      await store.load();
    }
    now = DateTime(2026, 3, first + worn.length, 9);
    await store.refreshAir();
  }

  Future<LungPlan> plan() async => (await store.load()).plan!;
  Future<WeekPlan> week() async => (await plan()).week;

  test('someone who does not smoke gets an air step in dirty air', () async {
    await born();
    final w = await week();
    expect(w.next, mask(3));
    expect(w.others, [purifier], reason: 'it has to be bought');
    expect(w.askStopDay, isFalse);
  });

  test('a smoker can choose one, after the smoking steps', () async {
    pm = {1: 200};
    await born(baseline: 10);
    final w = await week();
    expect(w.next!.kind, StepKind.limit);
    expect(
      [for (final s in w.others) s.kind],
      [StepKind.smokeFree, StepKind.mask, StepKind.purifier],
    );
  });

  test('in poor health what helps most comes first, air or not', () async {
    pm = {for (var d = 1; d <= 31; d++) d: 320};
    await born(baseline: 2);
    for (var d = 1; d <= 20; d++) {
      now = DateTime(2026, 3, d, 21);
      await store.refreshAir();
      await store.setTodayTotal(2);
    }
    final s = await store.load();
    expect(s.lung!.state.health, lessThan(60));
    expect(s.plan!.week.next, purifier);
  });

  test('clean air needs no step', () async {
    pm = {for (var d = 1; d <= 31; d++) d: 4};
    for (final baseline in [0.0, 10.0]) {
      await db.delete(db.records).go();
      await born(baseline: baseline);
      final p = await plan();
      expect(p.airIsFine, isTrue);
      expect([?p.week.next, ...p.week.others].where((s) => !s.kind.isSmoking), [
        // Nothing.
      ]);
    }
  });

  test('in air within the WHO’s limit nobody is sent for a purifier', () async {
    for (final (level, isFine) in [(15.0, true), (16.0, false)]) {
      await db.delete(db.records).go();
      await db.delete(db.airHours).go();
      await db.delete(db.meta).go();
      pm = {for (var d = 1; d <= 31; d++) d: level};
      await born();
      final p = await plan();
      expect(p.airIsFine, isFine, reason: '$level');
      expect([?p.week.next, ...p.week.others], isFine ? isEmpty : [purifier]);
    }
  });

  test('without bad days there is nothing to wear a mask for', () async {
    // 35.4 is the last value that is not bad.
    pm = {for (var d = 1; d <= 31; d++) d: 35.4};
    await born();
    final w = await week();
    expect([?w.next, ...w.others], isNot(contains(mask(3))));
  });

  test('a smoker is not sent for a mask that would hardly help', () async {
    await born(baseline: 10);
    final kinds = [for (final s in (await week()).others) s.kind];
    expect(kinds, isNot(contains(StepKind.mask)));
    expect(kinds, contains(StepKind.purifier));
  });

  test('someone with a purifier is not told to get one', () async {
    await born();
    await store.updateHabits(purifier: true);
    final w = await week();
    expect(w.next, mask(3));
    expect(w.others, isEmpty);
  });

  test('what is in the plan already is not a step too', () async {
    await born();
    await store.planAlso(PlanAction.mask, true);
    expect((await week()).next, purifier);
    await store.planAlso(PlanAction.purifier, true);
    expect((await week()).next, isNull);
    expect((await plan()).airIsFine, isFalse);
  });

  group('the mask step', () {
    test('counts the N95 log on bad days only', () async {
      pm = {2: 20, 3: 20};
      await born();
      await store.acceptStep(mask(3));
      await days(1, [true, true, false, false]);
      await store.setN95(true);
      final run = (await week()).running!;
      expect(run.marks, [
        StepMark.kept,
        StepMark.notNeeded, // Worn, but the air was fine.
        StepMark.notNeeded,
        StepMark.missed,
        StepMark.kept, // Today, as soon as it is on.
        StepMark.toCome,
        StepMark.toCome,
      ]);
      expect((run.kept, run.needed), (2, 3));
    });

    test('is met by wearing it on every bad day, if there are few', () async {
      pm = {for (var d = 1; d <= 6; d++) d: 20};
      await born();
      await store.acceptStep(mask(3));
      await days(1, [false, false, false, false, false, false, true]);
      final w = await week();
      expect(w.ended!.result, StepResult.met);
      expect((w.ended!.kept, w.ended!.needed), (1, 1));
      expect(w.next, mask(4));
    });

    test('is neither met nor missed in a week of good air', () async {
      pm = {for (var d = 1; d <= 7; d++) d: 35};
      await born();
      await store.acceptStep(mask(3));
      await days(1, List.filled(7, false));
      final w = await week();
      expect(w.ended!.result, StepResult.notNeeded);
      expect(w.next, mask(3));
    });

    test('ends without a next step when the air has got better', () async {
      pm = {for (var d = 4; d <= 31; d++) d: 4};
      await born();
      await store.acceptStep(mask(3));
      await days(1, [true, true, true, ...List.filled(4, false)]);
      await days(8, List.filled(4, false));
      final w = await week();
      expect(w.next, isNull);
      expect(w.past.single.result, StepResult.met);
    });

    test('goes on to every day, and then stays there', () async {
      await born();
      await store.acceptStep(mask(7));
      await days(1, List.filled(7, true));
      expect((await week()).next, mask(7));
    });

    test('is the same again after a miss, then a day less', () async {
      await born();
      await store.acceptStep(mask(3));
      await days(1, List.filled(7, false));
      expect((await week()).next, mask(3));
      await store.acceptStep(mask(3));
      await days(8, List.filled(7, false));
      final w = await week();
      expect(w.next, mask(2));
      expect(w.askStopDay, isFalse);
    });

    test('does not count days away as misses', () async {
      await born();
      await store.acceptStep(mask(3));
      await days(1, [true]);
      await store.load(); // Seen on the 2nd, then not until the 9th.
      now = DateTime(2026, 3, 9, 9);
      await store.refreshAir();
      final w = await week();
      expect(w.past, isEmpty);
      expect(w.running!.startDay, dayOf(now));
      // It is noted once.
      expect((await week()).running!.startDay, dayOf(now));
      final away = [
        for (final r in await db.select(db.records).get())
          if (r.kind == 'away') r,
      ];
      expect(away, hasLength(1));
    });

    test('goes on when another phone was in use meanwhile', () async {
      await born();
      await store.acceptStep(mask(3));
      await store.load();
      // Logged on the other phone, and fetched from the backup.
      now = DateTime(2026, 3, 3, 20);
      await store.setN95(true);
      now = DateTime(2026, 3, 6, 9);
      await store.refreshAir();
      final run = (await week()).running!;
      expect(run.startDay, dayOf(DateTime(2026, 3)));
      expect(run.kept, 1);
    });

    test('goes on when a smoking goal begins', () async {
      await born(baseline: 10);
      await store.acceptStep(mask(3));
      await store.planSmoking(PlanAction.quit);
      expect((await week()).running!.step, mask(3));
    });
  });

  group('the purifier step', () {
    test('is met as soon as there is one', () async {
      await born();
      await store.acceptStep(purifier);
      expect((await week()).running!.isMet, isFalse);
      await store.updateHabits(purifier: true);
      final w = await week();
      expect(w.ended!.result, StepResult.met);
      expect(w.next, mask(3));
    });

    test('keeps its result when the next step starts the same day', () async {
      await born();
      await store.acceptStep(purifier);
      await store.updateHabits(purifier: true);
      await store.acceptStep(mask(3));
      final w = await week();
      expect(w.running!.step, mask(3));
      expect(w.past.single.result, StepResult.met);
    });

    test('gives way to a mask after two weeks', () async {
      await born();
      await store.acceptStep(purifier);
      await days(1, List.filled(7, false));
      expect((await week()).next, purifier);
      await store.acceptStep(purifier);
      await days(8, List.filled(7, false));
      expect((await week()).next, mask(3));
    });
  });

  group('the breathing exercise', () {
    Future<BreathingWeek?> breathing() async => (await store.load()).breathing;

    test('can be added and removed by anyone', () async {
      await born();
      expect(await breathing(), isNull);
      await store.practiseBreathing(true);
      final b = (await breathing())!;
      expect(b.startDay, dayOf(now));
      expect(b.kept, 0);
      expect(b.marks.first, StepMark.today);
      await store.practiseBreathing(false);
      expect(await breathing(), isNull);
    });

    test('a session ticks off its day, and two are still one day', () async {
      await born();
      await store.practiseBreathing(true);
      await store.finishBreathing(BreathingExercise.pursedLips);
      expect((await breathing())!.kept, 1);
      await store.finishBreathing(BreathingExercise.belly);
      expect((await breathing())!.kept, 1);
      now = DateTime(2026, 3, 3, 8);
      await store.finishBreathing(BreathingExercise.belly);
      final b = (await breathing())!;
      expect(b.marks.take(4), [
        StepMark.kept,
        StepMark.missed,
        StepMark.kept,
        StepMark.toCome,
      ]);
    });

    test('starts a new week by itself', () async {
      await born();
      await store.practiseBreathing(true);
      await store.finishBreathing(BreathingExercise.belly);
      now = DateTime(2026, 3, 8, 8);
      final b = (await breathing())!;
      expect(b.startDay, dayOf(now));
      expect(b.kept, 0);
    });

    test('does not change the lung or the forecast', () async {
      await born(baseline: 10);
      await store.practiseBreathing(true);
      final before = await store.load();
      await store.finishBreathing(BreathingExercise.pursedLips);
      final after = await store.load();
      expect(after.lung!.state.health, before.lung!.state.health);
      expect(after.plan!.asNow.health, before.plan!.asNow.health);
      expect(after.plan!.week.next, before.plan!.week.next);
    });

    test('goes on beside a weekly step', () async {
      await born();
      await store.practiseBreathing(true);
      await store.acceptStep(mask(3));
      expect((await week()).running!.step, mask(3));
      expect(await breathing(), isNotNull);
    });
  });
}
