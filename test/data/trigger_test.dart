import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late AppStore store;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1, 8);
    store = AppStore(
      db: db,
      clock: () => now,
      air: FakeAir()..levels = {delhi.cell: 0},
    );
    await store.completeOnboarding(
      lungName: 'Puff',
      age: 30,
      baseline: 10,
      place: delhi,
    );
  });
  tearDown(() => db.close());

  Future<TriggerLog> log() async => (await store.load()).triggers;
  Future<List<Trigger?>> triggers() async => [
    for (final c in (await log()).all) c.trigger,
  ];

  /// Logs one cigarette for each of these, ten minutes apart.
  Future<List<String>> smoke(List<Trigger?> triggers) async {
    final ids = <String>[];
    for (final trigger in triggers) {
      now = now.add(const Duration(minutes: 10));
      final id = await store.logCigarette();
      if (trigger != null) await store.setTrigger(id, trigger);
      ids.add(id);
    }
    return ids;
  }

  /// The same on each March day from [first] to [last]. Ends in the morning
  /// after the last one.
  Future<void> days(int first, int last, List<Trigger?> triggers) async {
    for (var day = first; day <= last; day++) {
      now = DateTime(2026, 3, day, 10);
      await smoke(triggers);
    }
    now = DateTime(2026, 3, last + 1, 9);
  }

  group('what set off a cigarette', () {
    test('is not needed to log one', () async {
      await store.logCigarette();
      expect(await triggers(), [null]);
      expect((await store.load()).lung!.today.logged, 1);
    });

    test('belongs to that one, and changes nothing about the lung', () async {
      final [first, _] = await smoke([null, null]);
      final before = (await store.load()).lung!;
      await store.setTrigger(first, Trigger.stress);
      expect(await triggers(), [Trigger.stress, null]);
      final after = (await store.load()).lung!;
      expect(after.today.logged, 2);
      expect(after.state.health, before.state.health);
    });

    test('can be changed and taken back', () async {
      final [id] = await smoke([Trigger.stress]);
      await store.setTrigger(id, Trigger.meal);
      expect(await triggers(), [Trigger.meal]);
      await store.setTrigger(id, null);
      expect(await triggers(), [null]);
    });

    test('goes when the cigarette is undone', () async {
      final [_, last] = await smoke([Trigger.stress, Trigger.meal]);
      await store.undoCigarette();
      expect(await triggers(), [Trigger.stress]);
      // The next one is another one.
      await smoke([null]);
      expect(await triggers(), [Trigger.stress, null]);
      // Too late for one that is not there.
      final records = (await store.records()).length;
      await store.setTrigger(last, Trigger.boredom);
      expect(await store.records(), hasLength(records));
    });

    test('goes when the day turns out to be smoke-free', () async {
      await smoke([Trigger.stress]);
      await store.confirmSmokeFree();
      expect((await log()).all, isEmpty);
    });

    test('stays when more are added without a time', () async {
      await smoke([Trigger.stress, Trigger.meal]);
      await store.setTodayTotal(5);
      expect(await triggers(), [Trigger.stress, Trigger.meal]);
      // Takes back one of those, and not one that has a reason.
      await store.undoCigarette();
      expect(await triggers(), [Trigger.stress, Trigger.meal]);
      await store.setTodayTotal(1);
      expect(await triggers(), [Trigger.stress]);
    });

    test('can be added after a craving, too', () async {
      final craving = await store.beginCraving();
      await store.endCraving(craving, CravingEnd.smoked);
      final last = (await log()).lastToday!;
      await store.setTrigger(last.id, Trigger.friends);
      expect(await triggers(), [Trigger.friends]);
      await store.undoCravingSmoke(craving);
      expect((await log()).all, isEmpty);
    });

    test('stays with the user after a lung has died', () async {
      await smoke([Trigger.stress]);
      await store.startNewLung('Second');
      expect(await triggers(), [Trigger.stress]);
    });
  });

  group('the most common ones', () {
    test('come first, and those of the last four weeks count', () async {
      await days(1, 1, [Trigger.travel, Trigger.travel, Trigger.travel]);
      await days(20, 21, [Trigger.meal, Trigger.stress, Trigger.meal, null]);
      expect((await log()).counts, [
        (trigger: Trigger.meal, times: 4),
        (trigger: Trigger.travel, times: 3),
        (trigger: Trigger.stress, times: 2),
      ]);
      now = DateTime(2026, 3, 29, 9);
      expect((await log()).counts, [
        (trigger: Trigger.meal, times: 4),
        (trigger: Trigger.stress, times: 2),
      ]);
      expect((await log()).answered, 6);
    });

    test('are not known from fewer than ten', () async {
      await smoke(List.filled(9, Trigger.meal));
      expect((await log()).common, isEmpty);
      await smoke([Trigger.meal]);
      expect((await log()).common, [Trigger.meal]);
    });

    test('are only those behind at least a quarter', () async {
      await smoke([
        ...List.filled(5, Trigger.stress),
        ...List.filled(4, Trigger.meal),
        ...List.filled(3, Trigger.travel),
        // Cigarettes without a reason say nothing about the others.
        ...List.filled(20, null),
        ...List.filled(4, Trigger.other),
      ]);
      expect((await log()).common, [Trigger.stress, Trigger.meal]);
    });
  });

  test('the times of day are those of cigarettes logged one by one', () async {
    for (final hour in [0, 7, 8, 8, 22]) {
      now = DateTime(2026, 3, 2, hour, 30);
      await store.logCigarette();
    }
    await store.setTodayTotal(9);
    // In blocks of three hours from midnight on.
    expect((await log()).byTime, [1, 0, 3, 0, 0, 0, 0, 1]);
  });

  group('a step that fits', () {
    Future<WeekPlan> week() async => (await store.load()).plan!.week;
    WeekStep without(Trigger trigger, [int days = 5]) =>
        WeekStep(StepKind.without, days: days, target: 1, trigger: trigger);

    test('comes from the most common one', () async {
      await days(2, 7, [Trigger.teaOrCoffee, Trigger.teaOrCoffee, null]);
      expect((await week()).next, without(Trigger.teaOrCoffee));
      expect((await week()).others.first.kind, StepKind.limit);
    });

    test('does not come from too few answers', () async {
      await days(2, 7, [Trigger.teaOrCoffee, null, null]);
      expect((await week()).next!.kind, StepKind.limit);
    });

    test('asks for no more days than it usually happens on', () async {
      await days(2, 4, List.filled(4, Trigger.stress));
      expect((await week()).next, without(Trigger.stress, 3));
    });

    test('does not come from what happens on few days', () async {
      await days(2, 3, List.filled(8, Trigger.stress));
      expect((await week()).next!.kind, StepKind.limit);
    });

    test('never sends anyone to drink alcohol', () async {
      await days(2, 7, [
        Trigger.alcohol,
        Trigger.alcohol,
        Trigger.alcohol,
        Trigger.meal,
      ]);
      expect((await week()).next, without(Trigger.meal));
    });

    test('is a later first one for someone who smokes after waking', () async {
      await days(2, 7, [Trigger.waking, Trigger.waking, null]);
      // The first one is at 10:10.
      expect(
        (await week()).next,
        const WeekStep(StepKind.laterStart, days: 5, target: 10 * 60 + 30),
      );
      expect((await week()).others.map((s) => s.kind), [
        StepKind.limit,
        StepKind.smokeFree,
      ]);
    });

    test('counts the days that were ticked, at once', () async {
      await days(2, 7, [Trigger.meal, Trigger.meal]);
      now = DateTime(2026, 3, 8, 9);
      await store.acceptStep((await week()).next!);
      expect((await week()).running!.marks.first, StepMark.today);
      await store.tickWithout(Trigger.meal, true);
      expect((await week()).running!.kept, 1);
      await store.tickWithout(Trigger.meal, false);
      expect((await week()).running!.kept, 0);
      // Another one is not what the step asks for.
      await store.tickWithout(Trigger.stress, true);
      expect((await week()).running!.kept, 0);
      now = DateTime(2026, 3, 9, 9);
      // Not ticked is not known, and no failure.
      expect((await week()).running!.marks.first, StepMark.unknown);
    });

    test('grows by a day, and then goes on to fewer a day', () async {
      await days(2, 7, [Trigger.meal, Trigger.meal]);
      Future<void> meet(WeekStep step) async {
        await store.acceptStep(step);
        for (var i = 0; i < 7; i++) {
          await store.tickWithout(Trigger.meal, true);
          await store.setTodayTotal(10);
          now = now.add(const Duration(days: 1));
        }
      }

      await meet(without(Trigger.meal));
      expect((await week()).ended!.result, StepResult.met);
      expect((await week()).next, without(Trigger.meal, 6));
      await meet(without(Trigger.meal, 7));
      expect(
        (await week()).next,
        const WeekStep(StepKind.limit, days: 5, target: 9),
      );
    });

    test('needs no tick on a day without any cigarette', () async {
      await days(2, 7, [Trigger.meal, Trigger.meal]);
      now = DateTime(2026, 3, 8, 21);
      await store.acceptStep(without(Trigger.meal));
      for (var i = 0; i < 5; i++) {
        await store.confirmSmokeFree();
        // Today can still go wrong.
        expect((await week()).running!.kept, i);
        now = now.add(const Duration(days: 1));
      }
      expect((await week()).running!.kept, 5);
      expect((await week()).running!.isMet, isTrue);
    });

    test('grows no further than there are such moments', () async {
      await days(2, 4, List.filled(4, Trigger.stress));
      now = DateTime(2026, 3, 5, 9);
      await store.acceptStep(without(Trigger.stress, 3));
      for (var i = 0; i < 7; i++) {
        if (i < 3) await store.tickWithout(Trigger.stress, true);
        await store.setTodayTotal(10);
        now = now.add(const Duration(days: 1));
      }
      final WeekPlan(:ended, :next) = await week();
      expect(ended!.result, StepResult.met);
      expect(next, const WeekStep(StepKind.limit, days: 5, target: 9));
    });

    test('makes way when others have become more common', () async {
      await days(2, 7, [Trigger.meal, Trigger.meal]);
      now = DateTime(2026, 3, 8, 9);
      await store.acceptStep(without(Trigger.meal));
      // Meal is behind 12 of 40 by then, and still one of the most common.
      await days(8, 14, List.filled(4, Trigger.stress));
      expect((await week()).next, without(Trigger.meal));
      expect((await week()).others, contains(without(Trigger.stress)));
      await days(15, 21, List.filled(4, Trigger.stress));
      expect((await week()).next, without(Trigger.stress));
    });

    test('waits behind a step that goes on', () async {
      await days(2, 7, [Trigger.meal, Trigger.meal]);
      now = DateTime(2026, 3, 8, 9);
      await store.acceptStep(
        const WeekStep(StepKind.limit, days: 5, target: 9),
      );
      await days(8, 14, [Trigger.meal]);
      expect((await week()).next!.kind, StepKind.limit);
      expect((await week()).others.first, without(Trigger.meal));
    });

    test('starts again after days away, unless one was ticked', () async {
      await days(2, 7, [Trigger.meal, Trigger.meal]);
      now = DateTime(2026, 3, 8, 9);
      await store.acceptStep(without(Trigger.meal));
      now = DateTime(2026, 3, 9, 9);
      await store.tickWithout(Trigger.meal, true);
      now = DateTime(2026, 3, 11, 9);
      Future<void> absence(int from, int to) => db
          .into(db.records)
          .insert(
            RecordsCompanion.insert(
              id: 'from $from',
              kind: 'catchUp',
              at: now.millisecondsSinceEpoch,
              day: dayOf(now),
              payload:
                  '{"from":${dayOf(DateTime(2026, 3, from))},'
                  '"to":${dayOf(DateTime(2026, 3, to))},"perDay":10}',
            ),
          );
      // Ticked on another phone on the 9th, so it was in use.
      await absence(8, 10);
      expect((await week()).running!.startDay, dayOf(DateTime(2026, 3, 8)));
      expect((await week()).running!.kept, 1);
      await absence(10, 10);
      expect((await week()).running!.startDay, dayOf(DateTime(2026, 3, 11)));
    });

    test('ends when a smoking goal begins', () async {
      await days(2, 7, [Trigger.meal, Trigger.meal]);
      now = DateTime(2026, 3, 8, 9);
      await store.acceptStep(without(Trigger.meal));
      await store.tickWithout(Trigger.meal, true);
      await store.planSmoking(PlanAction.quit);
      expect((await week()).running, isNull);
      expect((await week()).next?.kind, isNot(StepKind.without));
    });

    test('gets easier by a day after two misses', () async {
      await days(2, 7, [Trigger.meal, Trigger.meal]);
      for (var i = 0; i < 2; i++) {
        await store.acceptStep(without(Trigger.meal));
        await days(8 + 7 * i, 14 + 7 * i, [Trigger.meal]);
      }
      expect((await week()).ended!.result, StepResult.missed);
      expect((await week()).next, without(Trigger.meal, 4));
      expect((await week()).askStopDay, isTrue);
    });

    test('makes the milestone better', () async {
      await days(2, 7, [Trigger.meal, Trigger.meal]);
      final plan = (await store.load()).plan!;
      expect(
        plan.withPlan!.yearsLost.last,
        lessThan(plan.asNow.yearsLost.last),
      );
      expect(plan.mayBeTooHopeful, isTrue);
    });

    test('from a newer version of the app is no step here', () {
      // Neither is one that this version has no words for.
      for (final trigger in ['gaming', 'alcohol', 'other', 'waking', null]) {
        expect(
          WeekStep.fromJson({
            'step': 'without',
            'days': 5,
            'target': 1,
            'trigger': trigger,
          }),
          isNull,
        );
      }
      final step = without(Trigger.meal);
      expect(WeekStep.fromJson(step.toJson()), step);
    });
  });

  group('if-then plans', () {
    test('are one for each, and can be changed and removed', () async {
      await store.setIfThen(Trigger.meal, 'brush my teeth');
      await store.setIfThen(Trigger.stress, 'take the stairs');
      await store.setIfThen(Trigger.meal, 'wash up');
      expect((await store.load()).ifThens, {
        Trigger.meal: 'wash up',
        Trigger.stress: 'take the stairs',
      });
      await store.setIfThen(Trigger.stress, null);
      expect((await store.load()).ifThens, {Trigger.meal: 'wash up'});
    });

    test('are missing for the most common one without any', () async {
      Future<Trigger?> missing() async => (await store.load()).missingIfThen;
      await smoke(List.filled(6, Trigger.meal));
      expect(await missing(), isNull);
      await smoke(List.filled(4, Trigger.alcohol));
      expect(await missing(), Trigger.meal);
      await store.setIfThen(Trigger.meal, 'wash up');
      expect(await missing(), Trigger.alcohol);
      await store.setIfThen(Trigger.alcohol, 'tell a friend');
      expect(await missing(), isNull);
    });
  });

  test('all of it is deleted with everything else', () async {
    await smoke(List.filled(10, Trigger.meal));
    await store.setIfThen(Trigger.meal, 'wash up');
    await store.deleteEverything(null);
    await store.completeOnboarding(
      lungName: 'New',
      age: 30,
      baseline: 10,
      place: delhi,
    );
    final app = await store.load();
    expect(app.triggers.all, isEmpty);
    expect(app.ifThens, isEmpty);
    expect(dayOf(now), app.lung!.today.day);
  });
}
