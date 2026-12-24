import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

const nineOrFewer = WeekStep(StepKind.limit, days: 5, target: 9);

void main() {
  late FakeAir air;
  late AppDatabase db;
  late DateTime now;
  late AppStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1);
    air = FakeAir()..levels = {delhi.cell: 0};
    store = AppStore(db: db, clock: () => now, air: air);
  });
  tearDown(() => db.close());

  Future<void> born({double baseline = 10}) => store.completeOnboarding(
    lungName: 'Puff',
    age: 30,
    baseline: baseline,
    place: delhi,
  );

  /// Enters the total of each March day from [first] on, late in the evening.
  /// Ends in the morning after the last one.
  Future<void> days(int first, List<int> totals) async {
    for (final (i, total) in totals.indexed) {
      now = DateTime(2026, 3, first + i, 22);
      await store.refreshAir();
      await store.setTodayTotal(total);
      await store.load(); // The app was open.
    }
    now = DateTime(2026, 3, first + totals.length, 9);
    await store.refreshAir();
  }

  Future<LungPlan> plan() async => (await store.load()).plan!;
  double ahead(LungPlan p) => p.withPlan!.yearsLost.last;
  double asNow(LungPlan p) => p.asNow.yearsLost.last;

  group('the 30-day milestone', () {
    test('is what a step met every week leads to', () async {
      await born();
      final p = await plan();
      expect(p.withPlan!.yearsLost, hasLength(planDays + 1));
      expect(p.mayBeTooHopeful, isTrue);
      // On 5 of 7 days it goes 9, 8, 7, 6, 5, and on the others it stays 10.
      // Of the last 7 days, 4 are in the fourth week and 3 in the fifth: 6.84
      // a day. Each takes 20 minutes off the 50 years that are left.
      expect(ahead(p), closeTo(50 - 50 / (1 + 6.84 * 20 / (24 * 60)), 0.02));
    });

    test('goes on from the step that was taken', () async {
      await born();
      await store.acceptStep(nineOrFewer);
      final suggested = ahead(await plan());
      await store.acceptStep(
        const WeekStep(StepKind.limit, days: 5, target: 5),
      );
      expect(ahead(await plan()), lessThan(suggested));
    });

    test('expects nothing from only starting later in the day', () async {
      await born();
      await store.acceptStep(
        const WeekStep(StepKind.laterStart, days: 5, target: 600),
      );
      final p = await plan();
      expect(ahead(p), closeTo(asNow(p), 1e-9));
      expect(p.mayBeTooHopeful, isFalse);
    });

    test('counts the stop day that is still to come', () async {
      await born();
      await store.acceptStep(nineOrFewer);
      final stepsOnly = ahead(await plan());
      await store.planSmoking(PlanAction.quit, on: dayOf(now) + 9);
      final p = await plan();
      expect(ahead(p), lessThan(0.1));
      expect(ahead(p), lessThan(stepsOnly));
      expect(p.mayBeTooHopeful, isTrue, reason: 'until then it is cut down');
    });

    test('may be too hopeful for cutting down, but not for stopping', () async {
      await born();
      await store.planSmoking(PlanAction.cutDown);
      expect((await plan()).mayBeTooHopeful, isTrue);
      await store.planSmoking(PlanAction.quit);
      expect((await plan()).mayBeTooHopeful, isFalse);
    });

    test('is about the air for someone who does not smoke', () async {
      air.levels = {delhi.cell: 125.4};
      await born(baseline: 0);
      await store.refreshAir();
      var p = await plan();
      expect(p.week.next!.kind, StepKind.mask);
      expect(ahead(p), lessThan(asNow(p)));
      expect(p.mayBeTooHopeful, isFalse);
      final masked = ahead(p);
      await store.acceptStep(const WeekStep(StepKind.purifier, days: 1));
      p = await plan();
      expect(ahead(p), lessThan(masked), reason: 'it helps more than an N95');
    });

    test('takes the rest of the birth day for a usual one', () async {
      now = DateTime(2026, 3, 1, 22);
      await born();
      final first = asNow(await plan());
      await store.setTodayTotal(1);
      now = DateTime(2026, 3, 2, 9);
      final p = await plan();
      expect(p.smoked, 10);
      expect(asNow(p), closeTo(first, 0.05));
    });

    test('never gets worse again on the way, for a light smoker', () async {
      for (final perDay in [2, 3, 5]) {
        await db.delete(db.records).go();
        await born(baseline: perDay.toDouble());
        final years = (await plan()).withPlan!.yearsLost;
        for (var i = 1; i < years.length; i++) {
          expect(years[i], lessThan(years[i - 1] + 0.02), reason: '$perDay $i');
        }
      }
    });

    test('is not there when nothing would help', () async {
      air.levels = {delhi.cell: 4};
      await born(baseline: 0);
      await store.refreshAir();
      final p = await plan();
      expect(p.withPlan, isNull);
      expect(p.before, isNull);
    });
  });

  group('the milestone moves', () {
    test('with the days that come in', () async {
      await born();
      final first = ahead(await plan());
      expect((await plan()).before, isNull, reason: 'it is the first day');

      await days(1, [10, 10]);
      var p = await plan();
      expect(p.before!.day, dayOf(DateTime(2026, 3)));
      expect(p.before!.yearsLost, closeTo(first, 0.01));

      await days(3, [6, 6, 6, 6, 6, 6, 6]);
      p = await plan();
      expect(p.before!.day, dayOf(DateTime(2026, 3, 3)));
      expect(ahead(p), lessThan(p.before!.yearsLost));

      await days(10, [20, 20, 20, 20, 20, 20, 20]);
      p = await plan();
      expect(ahead(p), greaterThan(p.before!.yearsLost));
    });

    test('from what the plan was at that time', () async {
      await born();
      await days(1, List.filled(8, 10));
      final a = ahead(await plan());
      await store.planSmoking(PlanAction.quit);
      final p = await plan();
      expect(p.before!.yearsLost, closeTo(a, 0.3));
      expect(ahead(p), lessThan(0.1));
    });
  });

  group('a final goal', () {
    test('is not there until it is chosen', () async {
      await born();
      expect((await plan()).finalGoal, isNull);
    });

    test('is smoke-free from the day picked, or after cutting down', () async {
      await born();
      final today = dayOf(now);
      await store.planSmoking(PlanAction.quit, on: today + 5);
      expect(
        (await plan()).finalGoal,
        FinalGoal(GoalKind.smokeFree, from: today + 5),
      );
      await store.planSmoking(PlanAction.cutDown);
      expect(
        (await plan()).finalGoal,
        FinalGoal(GoalKind.smokeFree, from: today + 28),
      );
      await store.planSmoking(null);
      expect((await plan()).finalGoal, isNull);
    });

    test('without a day leaves the weekly steps as they are', () async {
      await born();
      await store.acceptStep(nineOrFewer);
      const few = FinalGoal(GoalKind.fewer, most: 3);
      await store.aimFor(few);
      var p = await plan();
      expect(p.finalGoal, few);
      expect(p.goal, isNull);
      expect(p.limitToday, isNull);
      expect(p.week.running!.step, nineOrFewer);

      await store.aimFor(const FinalGoal(GoalKind.smokeFree));
      expect(
        (await plan()).finalGoal,
        const FinalGoal(GoalKind.smokeFree),
        reason: 'the latest one counts',
      );
      await store.planAlso(PlanAction.mask, true);
      expect((await plan()).finalGoal, isNotNull);
      await store.aimFor(null);
      p = await plan();
      expect(p.finalGoal, isNull);
      expect(p.week.running!.step, nineOrFewer);
    });

    test('is one at a time', () async {
      await born();
      await store.aimFor(const FinalGoal(GoalKind.fewer, most: 3));
      await store.planSmoking(PlanAction.quit);
      expect((await plan()).finalGoal!.kind, GoalKind.smokeFree);
      await store.aimFor(const FinalGoal(GoalKind.fewer, most: 3));
      final p = await plan();
      expect(p.goal, isNull);
      expect(p.finalGoal!.kind, GoalKind.fewer);
    });

    test('without a day does not put off the question about one', () async {
      await born();
      await store.acceptStep(nineOrFewer);
      await days(1, List.filled(20, 9));
      await store.aimFor(const FinalGoal(GoalKind.fewer, most: 3));
      await days(21, List.filled(8, 9));
      expect((await plan()).week.askStopDay, isTrue);
    });

    test('of a few a day is reached after a week of it', () async {
      await born();
      await store.aimFor(const FinalGoal(GoalKind.fewer, most: 3));
      await days(1, [3, 3, 2, 3, 3, 3]);
      expect((await plan()).goalReached, isFalse);
      await days(7, [3, 3]);
      final p = await plan();
      expect(p.goalReached, isTrue);
      // It is not the end: the steps go on towards none.
      expect(p.week.next!.target, lessThan(3));
    });

    test('of none is reached after a week without one', () async {
      await born();
      await store.aimFor(const FinalGoal(GoalKind.smokeFree));
      await days(1, List.filled(7, 0));
      expect((await plan()).goalReached, isTrue);
    });

    test('against bad air is for someone who does not smoke', () async {
      air.levels = {delhi.cell: 125.4};
      await born(baseline: 0);
      await store.refreshAir();
      const purifier = FinalGoal(GoalKind.purifier);
      await store.aimFor(purifier);
      var p = await plan();
      expect(p.finalGoal, purifier);
      expect(p.goalReached, isFalse);
      expect(p.week.next!.kind, StepKind.purifier, reason: 'it leads there');
      await store.updateHabits(purifier: true);
      expect((await plan()).goalReached, isTrue);

      await store.aimFor(const FinalGoal(GoalKind.mask));
      await store.setN95(true);
      await days(1, [0]);
      p = await plan();
      expect(p.goalReached, isFalse, reason: 'one day is not every day');
      for (var day = 2; day <= 8; day++) {
        now = DateTime(2026, 3, day, 9);
        await store.setN95(true);
        await store.refreshAir();
        await store.load();
      }
      expect((await plan()).goalReached, isTrue);
    });

    test('against bad air is not held up by days without data', () async {
      air.levels = {delhi.cell: 125.4};
      await born(baseline: 0);
      await store.aimFor(const FinalGoal(GoalKind.mask));
      for (var day = 1; day <= 8; day++) {
        now = DateTime(2026, 3, day, 9);
        await store.refreshAir();
        if (day != 4) await store.setN95(true);
        await store.load();
      }
      await db.customStatement(
        'DELETE FROM air_hours WHERE hour / 24 = ${dayOf(DateTime(2026, 3, 4))}',
      );
      final s = await store.load();
      expect(s.lung!.days[3].airEstimated, isTrue);
      expect(s.plan!.goalReached, isTrue);
    });

    test(
      'to stay smoke-free is reached without the evening question',
      () async {
        await born(baseline: 0);
        await store.aimFor(const FinalGoal(GoalKind.smokeFree));
        now = DateTime(2026, 3, 8, 9);
        expect((await plan()).goalReached, isTrue);
        await store.logCigarette();
        expect((await plan()).goalReached, isFalse);
      },
    );

    test('from a newer version is ignored', () async {
      await born();
      await store.aimFor(const FinalGoal(GoalKind.fewer, most: 3));
      await db.customStatement(
        "UPDATE records SET payload = replace(payload, 'fewer', 'marathon') "
        "WHERE kind = 'plan'",
      );
      expect((await plan()).finalGoal, isNull);
    });
  });
}
