import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

WeekStep limit(int most, [int days = 5]) =>
    WeekStep(StepKind.limit, days: days, target: most);
WeekStep free(int days) => WeekStep(StepKind.smokeFree, days: days);
WeekStep later(int hour, [int minute = 0, int days = 5]) =>
    WeekStep(StepKind.laterStart, days: days, target: hour * 60 + minute);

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

  Future<void> born({double baseline = 10, int age = 30}) =>
      store.completeOnboarding(
        lungName: 'Puff',
        age: age,
        baseline: baseline,
        place: delhi,
      );

  /// Enters the total of each March day from [first] on, late in the evening.
  /// Null leaves a day without a log. Ends in the morning after the last one.
  Future<void> days(int first, List<int?> totals) async {
    for (final (i, total) in totals.indexed) {
      now = DateTime(2026, 3, first + i, 22);
      if (total != null) await store.setTodayTotal(total);
      await store.load(); // The app was open.
    }
    now = DateTime(2026, 3, first + totals.length, 9);
  }

  /// Taps one cigarette at each of these times of a March day.
  Future<void> tapped(int day, List<(int, int)> times) async {
    for (final (hour, minute) in times) {
      now = DateTime(2026, 3, day, hour, minute);
      await store.logCigarette();
    }
  }

  Future<LungPlan> plan() async => (await store.load()).plan!;
  Future<WeekPlan> week() async => (await plan()).week;

  group('the first step', () {
    test('of a new smoker is one fewer than they said', () async {
      await born();
      final w = await week();
      expect(w.next, limit(9));
      expect(w.others, [free(1)]);
      expect(w.running, isNull);
    });

    test('follows what was really smoked on most days', () async {
      await born();
      await days(1, [6, 7, 6, 5, 7, 20, 6]);
      expect(
        (await week()).next,
        limit(6),
        reason: '5 of 7 days had 7 or less',
      );
    });

    test('is a tenth less for a heavy smoker', () async {
      await born(baseline: 30);
      expect((await week()).next, limit(27));
    });

    test('is another smoke-free day for a light smoker', () async {
      await born(baseline: 1);
      expect((await week()).next, free(1));
      await days(1, [1, 0, 1, 0, 0, 1, 1]);
      final w = await week();
      expect(w.next, free(4));
      expect(w.others, isEmpty);
    });

    test('is what helps most when the lung is in poor health', () async {
      await born(baseline: 30);
      await days(1, List.filled(8, 30));
      final s = await store.load();
      expect(s.lung!.state.health, lessThan(60));
      // 30 fewer in the week, against 5 times 3.
      expect(s.plan!.week.next, free(1));
      expect(s.plan!.week.others, [limit(27)]);
      expect(s.plan!.week.poorHealth, isTrue);
    });

    test('is the same for the same history', () async {
      await born();
      await days(1, [8, 9, 7]);
      expect((await week()).next, (await week()).next);
    });

    test('is not for someone who does not smoke', () async {
      await born(baseline: 0);
      expect((await week()).next, isNull);
    });
  });

  test('the part of a day after the birth says nothing yet', () async {
    now = DateTime(2026, 3, 1, 20);
    await born(baseline: 20);
    await store.setTodayTotal(3);
    now = DateTime(2026, 3, 2, 9);
    expect((await week()).next, limit(18));
  });

  test('a step from before the birth day does not break anything', () async {
    // Someone who flies east can be born a day later than their step.
    await born();
    await store.acceptStep(limit(9));
    await db.customStatement(
      "UPDATE records SET day = day - 1 WHERE kind = 'step'",
    );
    await days(1, [9]);
    final run = (await week()).running!;
    expect(run.marks.take(3), [
      StepMark.unknown,
      StepMark.kept,
      StepMark.today,
    ]);
  });

  group('a later first cigarette', () {
    test('is offered to people who log each one', () async {
      await born();
      for (var d = 1; d <= 3; d++) {
        // The one after midnight belongs to the evening before.
        await tapped(d, [(0, 20), (8, 40 + d), (13, 0), (19, 0)]);
      }
      now = DateTime(2026, 3, 4, 9);
      expect((await week()).others, contains(later(9)));
    });

    test('is not offered to people who enter daily totals', () async {
      await born();
      for (var d = 1; d <= 3; d++) {
        await tapped(d, [(8, 40), (13, 0), (19, 0)]);
      }
      await days(4, [6]);
      final kinds = [for (final s in (await week()).others) s.kind];
      expect(kinds, isNot(contains(StepKind.laterStart)));
    });

    test('is not suggested again once the times are gone', () async {
      await born();
      await store.acceptStep(later(9));
      await days(1, List.filled(7, 8));
      expect((await week()).next!.kind, StepKind.limit);
    });

    test('counts only cigarettes with a time', () async {
      await born();
      await store.acceptStep(later(10));
      await tapped(1, [(10, 0), (14, 0)]);
      await tapped(2, [(9, 59), (14, 0)]);
      await tapped(3, [(0, 30), (11, 0)]);
      await days(4, [2, 0, null]);
      expect((await week()).running!.marks, [
        StepMark.kept,
        StepMark.missed,
        StepMark.kept,
        StepMark.unknown,
        StepMark.kept,
        StepMark.unknown,
        StepMark.today,
      ]);
    });
  });

  group('the week', () {
    test('starts when the step is accepted, and is kept', () async {
      await born();
      await days(1, [10, 10]);
      await store.acceptStep(limit(9));
      await days(3, [9, 10, null, 0]);
      final again = AppStore(db: db, clock: () => now, air: air);
      final run = (await again.load()).plan!.week.running!;
      expect(run.step, limit(9));
      expect(run.startDay, dayOf(DateTime(2026, 3, 3)));
      expect(run.marks, [
        StepMark.kept,
        StepMark.missed,
        StepMark.unknown, // No log is no success.
        StepMark.kept,
        StepMark.today,
        StepMark.toCome,
        StepMark.toCome,
      ]);
      expect((run.kept, run.needed), (2, 5));
      expect(run.isMet, isFalse);
    });

    test('of someone who smokes none needs no logs', () async {
      await born(baseline: 0);
      await store.acceptStep(free(5));
      await days(1, [null, null, 1, null]);
      final run = (await week()).running!;
      expect(run.marks.take(4), [
        StepMark.kept,
        StepMark.kept,
        StepMark.missed,
        StepMark.kept,
      ]);
    });

    test('counts today only once it is over', () async {
      await born();
      await store.acceptStep(limit(9));
      now = DateTime(2026, 3, 1, 21);
      await store.setTodayTotal(3);
      expect((await week()).running!.kept, 0);
      now = DateTime(2026, 3, 2);
      expect((await week()).running!.kept, 1);
    });

    test('shows a day over the limit at once', () async {
      await born();
      await store.acceptStep(limit(9));
      now = DateTime(2026, 3, 1, 21);
      await store.setTodayTotal(10);
      expect((await week()).running!.marks.first, StepMark.missed);
    });

    test('is met as soon as there are enough days', () async {
      await born();
      await store.acceptStep(limit(9));
      await days(1, [9, 8, 9, 9, 9]);
      final run = (await week()).running!;
      expect((run.isMet, run.isOver), (true, false));
    });

    test('starts again with another step, or ends without one', () async {
      await born();
      await store.acceptStep(limit(9));
      await days(1, [9]);
      await store.acceptStep(free(1));
      expect((await week()).running!.step, free(1));
      expect((await week()).running!.startDay, dayOf(now));
      await store.dropStep();
      expect((await week()).running, isNull);
      expect((await week()).next, isNotNull);
    });
  });

  group('beside a plan to stop', () {
    test('a stop day in the future leaves room for the step', () async {
      await born();
      await store.acceptStep(limit(9));
      final stop = dayOf(DateTime(2026, 3, 4));
      await store.planSmoking(PlanAction.quit, on: stop);
      var p = await plan();
      expect(p.goal, PlanAction.quit);
      expect(p.stopDay, stop);
      expect(p.limitToday, isNull);
      expect(p.today, isEmpty);
      expect(p.week.running, isNotNull);
      expect(p.withPlan!.yearsLost.last, lessThan(p.asNow.yearsLost.last));

      await days(1, [9, 9, 9]);
      p = await plan();
      expect(p.stopDay, isNull, reason: 'it is here');
      expect(p.limitToday, 0);
      expect(p.today.single.action, PlanAction.quit);
      expect((p.week.running, p.week.next), (null, null));
      expect((p.keptDays, p.loggedDays), (0, 0));
    });

    test('stopping at once or cutting down takes over', () async {
      await born();
      await store.acceptStep(limit(9));
      await store.planSmoking(PlanAction.cutDown);
      expect((await week()).running, isNull);
      expect((await week()).next, isNull);
      expect((await plan()).limitToday, 8);
      await store.planSmoking(null);
      expect((await week()).next, limit(9));
    });
  });

  group('asking about a stop day', () {
    test('comes four weeks after the first step, and again', () async {
      await born();
      expect((await week()).askStopDay, isFalse);
      await store.acceptStep(limit(9));
      await days(1, List.filled(27, 9));
      expect((await week()).askStopDay, isFalse);
      await days(28, [9]);
      expect((await week()).askStopDay, isTrue);
      await store.postponeStopDay();
      expect((await week()).askStopDay, isFalse);
      await days(29, List.filled(28, 9));
      expect((await week()).askStopDay, isTrue);
      await store.planSmoking(PlanAction.quit, on: dayOf(now) + 7);
      expect((await week()).askStopDay, isFalse);
    });
  });

  group('after the week', () {
    /// Starts [step] on March [day] and lives its week.
    Future<void> lived(WeekStep step, int day, List<int?> totals) async {
      now = DateTime(2026, 3, day, 8);
      await store.acceptStep(step);
      await days(day, totals);
    }

    test('that was met comes a slightly bigger step', () async {
      await born();
      await lived(limit(9), 1, [9, 9, 9, 12, 9, 9, 12]);
      final w = await week();
      expect(w.running, isNull);
      expect(w.ended!.result, StepResult.met);
      expect((w.ended!.kept, w.ended!.needed), (5, 5));
      expect(w.next, limit(8));
      expect(w.others, contains(free(1)));
    });

    test('that went far better, the step catches up', () async {
      await born();
      await lived(limit(9), 1, [5, 5, 5, 4, 5, 5, 5]);
      expect((await week()).next, limit(4));
    });

    test('that was missed comes the same step again', () async {
      await born();
      await lived(limit(9), 1, [9, 9, 9, 12, 9, 12, null]);
      final w = await week();
      expect(w.ended!.result, StepResult.missed);
      expect(w.next, limit(9));
      expect(w.askStopDay, isFalse);
    });

    test('missed twice comes an easier one, and a stop day', () async {
      await born();
      await lived(limit(9), 1, List.filled(7, 12));
      await lived(limit(9), 8, List.filled(7, 12));
      var w = await week();
      expect(w.next, limit(10));
      expect(w.askStopDay, isTrue);

      // Saying no is fine: the easier step stays.
      await store.postponeStopDay();
      w = await week();
      expect(w.askStopDay, isFalse);
      expect(w.next, limit(10));
      await lived(limit(10), 15, List.filled(7, 12));
      w = await week();
      expect(w.next, limit(11), reason: 'easier again');
      expect(w.askStopDay, isFalse, reason: 'not every week');

      // Taking it ends the steps when the day comes.
      await store.planSmoking(PlanAction.quit, on: dayOf(now));
      w = await week();
      expect((w.next, w.running), (null, null));
      expect(w.past, hasLength(3));
    });

    test('taking the easier step is an answer about the stop day', () async {
      await born();
      await lived(limit(9), 1, List.filled(7, 12));
      await lived(limit(9), 8, List.filled(7, 12));
      await store.acceptStep((await week()).next!);
      expect((await week()).askStopDay, isFalse);
    });

    test('a miss, a success and a miss are not two in a row', () async {
      await born();
      await lived(limit(9), 1, List.filled(7, 12));
      await lived(limit(9), 8, List.filled(7, 9));
      await lived(limit(8), 15, List.filled(7, 9));
      final w = await week();
      expect(w.next, limit(8));
      expect(w.askStopDay, isFalse);
      expect(
        [for (final run in w.past) (run.step, run.result)],
        [
          (limit(8), StepResult.missed),
          (limit(9), StepResult.met),
          (limit(9), StepResult.missed),
        ],
      );
    });

    test('without a cigarette, the steps are about staying there', () async {
      await born();
      await lived(limit(1), 1, List.filled(7, 0));
      var w = await week();
      expect(w.next, free(7));
      expect(w.others, isEmpty);
      await lived(free(7), 8, List.filled(7, 0));
      w = await week();
      expect(w.next, free(7));
      // One slip: the same again.
      await lived(free(7), 15, [0, 0, 1, 0, 0, 0, 0]);
      expect((await week()).ended!.result, StepResult.missed);
      expect((await week()).next, free(7));
    });

    test('a step that was swapped or stopped has no result', () async {
      await born();
      await store.acceptStep(limit(9));
      await days(1, [12, 12]);
      await store.acceptStep(free(1));
      await days(3, [12, 12]);
      await store.dropStep();
      await days(5, List.filled(8, 12));
      final w = await week();
      expect(w.past, isEmpty);
      expect(w.ended, isNull);
    });

    test('days after a step was stopped do not make it met', () async {
      await born();
      await store.acceptStep(limit(9));
      await days(1, [9]);
      await store.dropStep();
      await days(2, [9, 9, 9, 9, 9]);
      expect((await week()).past, isEmpty);
    });

    test('a step that was met keeps its result when it is swapped', () async {
      await born();
      await store.acceptStep(limit(9));
      await days(1, [9, 9, 9, 9, 9]);
      await store.acceptStep(limit(8));
      final w = await week();
      expect(w.past.single.step, limit(9));
      expect(w.past.single.result, StepResult.met);
    });

    test('a stop day ends the step without a result', () async {
      await born();
      await store.acceptStep(limit(9));
      await store.planSmoking(PlanAction.quit, on: dayOf(DateTime(2026, 3, 4)));
      await days(1, [9, 9, 9, 0, 0, 0]);
      final w = await week();
      expect(w.running, isNull);
      expect(w.past, isEmpty);
    });

    test('a new lung starts without the old one’s steps', () async {
      await born(baseline: 60, age: 79);
      await store.acceptStep(limit(54));
      now = DateTime(2027, 6, 1, 9);
      await store.load();
      await store.answerCatchUp(60);
      expect((await store.load()).phase, AppPhase.dead);
      await store.startNewLung('Second Wind');
      final w = await week();
      expect(w.past, isEmpty);
      expect((w.running, w.ended), (null, null));
      expect(w.next, isNotNull);
      expect(w.askStopDay, isFalse);
    });
  });

  group('after days away', () {
    test('the week starts afresh', () async {
      await born();
      await store.acceptStep(limit(9));
      await days(1, [9, 9]);
      await store.load(); // Seen on the 3rd, then not until the 9th.
      now = DateTime(2026, 3, 9, 9);
      expect((await store.load()).phase, AppPhase.catchUp);
      await store.answerCatchUp(12);
      final w = await week();
      expect(w.past, isEmpty);
      expect(w.running!.startDay, dayOf(now));
      expect(w.running!.kept, 0);
    });

    test('another phone was in use, so the week goes on', () async {
      await born();
      await store.acceptStep(limit(9));
      await days(1, [9, 9, 9, 9]);
      // The other phone, last open on the 1st, asked about these days.
      await db
          .into(db.records)
          .insert(
            RecordsCompanion.insert(
              id: 'other',
              kind: 'catchUp',
              at: now.millisecondsSinceEpoch,
              day: dayOf(now),
              payload:
                  '{"from":${dayOf(now) - 3},"to":${dayOf(now) - 1},'
                  '"perDay":12}',
            ),
          );
      final run = (await week()).running!;
      expect(run.startDay, dayOf(DateTime(2026, 3)));
      expect(run.kept, 4);
    });

    test('a step that was already met stays met', () async {
      await born();
      await store.acceptStep(limit(9));
      await days(1, [9, 9, 9, 9, 9]);
      now = DateTime(2026, 3, 12, 9);
      await store.load();
      await store.answerCatchUp(12);
      expect((await week()).ended!.result, StepResult.met);
    });

    test('a week that was over before does not change', () async {
      await born();
      await store.acceptStep(limit(9));
      await days(1, List.filled(7, 12));
      await store.load();
      now = DateTime(2026, 3, 20, 9);
      await store.load();
      await store.answerCatchUp(12);
      expect((await week()).ended!.result, StepResult.missed);
    });
  });

  group('easier and harder', () {
    test('move one notch at a time', () async {
      await born();
      final w = await week();
      expect(w.harder(limit(9)), limit(8));
      expect(w.harder(limit(27)), limit(24));
      expect(w.harder(limit(9, 4)), limit(9));
      expect(w.easier(limit(8)), limit(9));
      // Ten is what they smoke anyway, so it asks for fewer days.
      expect(w.easier(limit(9)), limit(9, 4));
      expect(w.easier(limit(9, 1)), isNull);
      expect(w.harder(limit(1)), free(1));
      expect(w.harder(free(6)), free(7));
      expect(w.harder(free(7)), isNull);
      expect(w.easier(free(3)), free(2));
      expect(w.easier(free(1)), limit(9));
      expect(w.harder(later(9)), later(9, 30));
      expect(w.harder(later(21)), free(1));
      expect(w.easier(later(9)), later(9, 0, 4));
    });

    test('there is something easier for one a day too', () async {
      await born(baseline: 1);
      expect((await week()).easier(free(1)), limit(1));
    });
  });
}
