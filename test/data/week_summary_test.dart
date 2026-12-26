import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/data/week_summary.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

void main() {
  late FakeAir air;
  late AppDatabase db;
  late DateTime now;
  late AppStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1);
    air = FakeAir()..levels = {delhi.cell: 22};
    store = AppStore(db: db, clock: () => now, air: air);
  });
  tearDown(() => db.close());

  Future<void> born({double baseline = 10}) => store.completeOnboarding(
    lungName: 'Puff',
    age: 30,
    baseline: baseline,
    place: delhi,
  );

  /// Air with this mean on each day from 1 March on.
  void airs(List<double> pm25) {
    air
      ..levels = {delhi.cell: 1}
      ..shape = (hour) {
        final at = DateTime.fromMillisecondsSinceEpoch(hour * 3600000);
        final i = dayOf(at) - dayOf(DateTime(2026, 3));
        return pm25[i.clamp(0, pm25.length - 1)];
      };
  }

  /// Enters the totals from 1 March on, or nothing where one is null. Ends in
  /// the morning after the last one.
  Future<void> days(
    List<int?> totals, {
    Future<void> Function(int i)? also,
  }) async {
    for (final (i, total) in totals.indexed) {
      now = DateTime(2026, 3, 1 + i, 22);
      if (total != null) await store.setTodayTotal(total);
      await also?.call(i);
    }
    now = DateTime(2026, 3, 1 + totals.length, 8);
    await store.refreshAir();
  }

  List<int?> weeksOf(List<int?> perDay) => [
    for (final n in perDay) ...List.filled(7, n),
  ];

  Future<Lung> lung() async => (await store.load()).lung!;
  Future<List<WeekSummary>> weeks() async => weekSummaries(await lung());

  test('there is none before the first seven days are over', () async {
    await born();
    await days(List.filled(6, 5));
    expect(await weeks(), isEmpty);
    now = DateTime(2026, 3, 7, 23);
    await store.setTodayTotal(5);
    expect(await weeks(), isEmpty);
    now = DateTime(2026, 3, 8, 0, 5);
    final week = (await weeks()).single;
    expect((week.number, week.from), (1, dayOf(DateTime(2026, 3))));
    expect(week.to, dayOf(DateTime(2026, 3, 7)));
    expect(week.before, isNull);
  });

  test('a better week with fewer cigarettes is down to them', () async {
    await born();
    await days(weeksOf([10, 4]));
    final it = await lung();
    final [first, second] = weekSummaries(it);
    expect(second.before, first);
    // As in Trends, on the last day of each.
    expect(first.yearsLost, it.states[6].projectedYearsLost);
    expect(second.yearsLost, it.states[13].projectedYearsLost);
    expect(second.yearsLost, lessThan(first.yearsLost - 3));
    expect((first.smoked, second.smoked), (10, 4));
    expect(second.air, closeTo(1, 0.001));
    expect(second.causes.less, [WeekCause.smoking]);
    expect(second.causes.more, isEmpty);
    expect(second.helped!.kind, WeekHelpKind.smokingLess);
    expect(second.helped!.saved, closeTo(42, 0.001));
  });

  test('a worse week of bad air is not put down to the user', () async {
    airs([...List.filled(7, 22), ...List.filled(7, 110)]);
    await born();
    await days(weeksOf([5, 5]));
    final second = (await weeks()).last;
    expect(second.yearsLost, greaterThan(second.before!.yearsLost + 2));
    expect(second.causes.more, [WeekCause.air]);
    expect(second.causes.less, isEmpty);
  });

  test('smoking less still counts when the air was worse', () async {
    airs([...List.filled(7, 22), ...List.filled(7, 154)]);
    await born();
    await days(weeksOf([8, 6]));
    final second = (await weeks()).last;
    expect(second.yearsLost, greaterThan(second.before!.yearsLost));
    expect(second.causes.more, [WeekCause.air]);
    expect(second.causes.less, [WeekCause.smoking]);
    expect(second.helped!.kind, WeekHelpKind.smokingLess);
  });

  test('bad air does not hide one cigarette more a day', () async {
    airs([...List.filled(7, 22), ...List.filled(7, 154)]);
    await born();
    await days(weeksOf([5, 6]));
    final second = (await weeks()).last;
    expect(second.causes.more, [WeekCause.air, WeekCause.smoking]);
  });

  test(
    'someone who stopped on a part of a day did not smoke less later',
    () async {
      now = DateTime(2026, 3, 1, 20);
      await born();
      await days(weeksOf([0, 0]));
      final [first, second] = await weeks();
      expect((first.smoked, second.smoked), (0, 0));
      expect(first.helped!.kind, WeekHelpKind.notSmoking);
      expect(second.yearsLost, lessThan(first.yearsLost));
      expect(second.causes.less, [WeekCause.firstDay]);
    },
  );

  test('a first evening and then the same amount is no change', () async {
    now = DateTime(2026, 3, 1, 20);
    await born();
    await days([2, ...List.filled(13, 10)]);
    final second = (await weeks()).last;
    expect(second.causes.more, isEmpty);
    expect(second.causes.less, isEmpty);
  });

  test('a worse week with more cigarettes says so', () async {
    await born();
    await days(weeksOf([5, 9]));
    final second = (await weeks()).last;
    expect(second.causes.more, [WeekCause.smoking]);
    expect(second.helped, isNull);
  });

  test('an N95 and a purifier are told apart from cleaner air', () async {
    airs([110]);
    await born(baseline: 0);
    await days(
      List.filled(14, null),
      also: (i) async {
        if (i == 7) await store.updateHabits(purifier: true, hoursOutside: 8);
        if (i >= 9) await store.setN95(true);
      },
    );
    var second = (await weeks()).last;
    expect(second.causes.more, isEmpty);
    expect(second.causes.less, [WeekCause.shelter]);
    expect(second.helped!.kind, WeekHelpKind.purifier);
    expect(second.helped!.days, 7);

    await store.updateHabits(purifier: false);
    airs([...List.filled(14, 110), ...List.filled(7, 11)]);
    for (var day = 15; day <= 21; day++) {
      now = DateTime(2026, 3, day, 22);
      await store.setN95(true);
    }
    now = DateTime(2026, 3, 22, 8);
    await store.refreshAir();
    second = (await weeks()).last;
    expect(second.causes.less.first, WeekCause.air);
    expect(second.helped!.kind, WeekHelpKind.cleanerAir);
  });

  test('the same N95 in cleaner air is not less protection', () async {
    airs([...List.filled(7, 220), ...List.filled(7, 44)]);
    await born(baseline: 0);
    await days(List.filled(14, null), also: (_) => store.setN95(true));
    final second = (await weeks()).last;
    expect(second.causes.less, [WeekCause.air]);
    expect(second.causes.more, isEmpty);
  });

  test('the best day is the one with the smallest dose', () async {
    airs([22, 22, 22, 220, 22, 22, 22]);
    await born();
    await days([5, 4, 3, 0, 2, 6, 5]);
    // The smoke-free day had the worst air: like 10 cigarettes.
    final best = (await weeks()).single.bestDay!;
    expect(best.day, dayOf(DateTime(2026, 3, 5)));
    expect(best.logged, 2);
  });

  test('a first day that was only a part is not the best one', () async {
    now = DateTime(2026, 3, 1, 20);
    await born();
    await days([0, 5, 4, 5, 5, 5, 5]);
    final week = (await weeks()).single;
    expect(week.bestDay!.day, dayOf(DateTime(2026, 3, 3)));
    expect(week.guessed, isTrue);
  });

  test('a week with few logs says so, and is not compared with', () async {
    await born();
    await days([
      ...List.filled(7, 5),
      ...[5, 5, 5, 5, null, null, null],
      ...List.filled(7, 5),
    ]);
    final [first, second, third] = await weeks();
    expect(first.isKnown, isTrue);
    expect(
      (second.loggedDays, second.hasLogs, second.isKnown),
      (4, false, false),
    );
    expect(second.helped, isNull);
    expect(third.isKnown, isTrue);
    expect(third.before, isNull);
    expect(third.causes.more, isEmpty);
  });

  test('two days without a log count as the days before them', () async {
    await born();
    await days([5, 5, null, 5, 5, null, 5]);
    final week = (await weeks()).single;
    expect((week.isKnown, week.guessed), (true, true));
    // With the usual 10 for the days before the first one.
    const third = (2 * 5 + 5 * 10) / 7;
    const sixth = (4 * 5 + third + 2 * 10) / 7;
    expect(week.smoked, closeTo((5 * 5 + third + sixth) / 7, 0.001));
  });

  test('days without an answer are not put down as smoking more', () async {
    await born();
    await days([
      ...[0, 0, 0, 0, 0, 10, 10],
      ...[3, 3, 3, 3, 2, null, null],
    ]);
    final [_, second] = await weeks();
    expect(second.causes.more, {WeekCause.smoking});
    expect(second.onlyAssumedMore, isTrue);
  });

  test('really smoking more is said, also with days unanswered', () async {
    await born();
    await days([...List.filled(7, 5), 8, 8, null, 8, 8, null, 8]);
    final [_, second] = await weeks();
    expect(second.onlyAssumedMore, isFalse);
  });

  test('a week without measured air says so', () async {
    air.offline = true;
    await born();
    await days(List.filled(7, 5));
    final week = (await weeks()).single;
    expect((week.airDays, week.hasAir, week.isKnown), (0, false, false));
    expect(week.bestDay, isNull);
  });

  test('someone who does not smoke has nothing to log', () async {
    await born(baseline: 0);
    await days(List.filled(7, null));
    final week = (await weeks()).single;
    expect((week.isKnown, week.guessed), (true, false));
    expect(week.helped, isNull);
  });

  test('days away are a log only when the answer was none', () async {
    // Of the 4th, the day it was last open, nothing is known.
    for (final (perDay, logged) in [(3, 3), (0, 6)]) {
      await store.deleteEverything(null);
      now = DateTime(2026, 3);
      await born();
      await days([5, 5, 5]);
      await store.load();
      now = DateTime(2026, 3, 8, 9);
      await store.answerCatchUp(perDay.toDouble());
      await store.refreshAir();
      final week = (await weeks()).single;
      expect(week.loggedDays, logged, reason: '$perDay a day');
      expect(week.isKnown, perDay == 0);
    }
  });

  test('the first smoke-free week is held against the last one', () async {
    await born();
    await days(weeksOf([6, 0, 0]));
    final [_, second, third] = await weeks();
    expect((second.helped!.instead, second.helped!.saved), (6, 42));
    expect((third.helped!.instead, third.helped!.saved), (10, 70));
  });

  test('not smoking helps every week, not only the first', () async {
    await born();
    await days(weeksOf([0, 0]));
    final helped = (await weeks()).last.helped!;
    expect((helped.kind, helped.saved), (WeekHelpKind.notSmoking, 70));
  });

  test('a new week is told until it is seen, or for three days', () async {
    Future<int?> newWeek() async => (await store.load()).newWeek?.number;
    await born();
    await days(List.filled(6, 5));
    expect(await newWeek(), isNull);
    await days(List.filled(7, 5));
    expect(await newWeek(), 1);
    now = DateTime(2026, 3, 10, 22);
    expect(await newWeek(), 1);
    now = DateTime(2026, 3, 11, 1);
    expect(await newWeek(), isNull);

    await days(List.filled(14, 5));
    expect(await newWeek(), 2);
    await store.closeWeek(2);
    expect(await newWeek(), isNull);
    expect(await weeks(), hasLength(2));
    await days(List.filled(21, 5));
    expect(await newWeek(), 3);
  });

  test('a week with too little to say is not told', () async {
    await born();
    await days(List.filled(7, null));
    expect((await store.load()).newWeek, isNull);
    expect(await weeks(), hasLength(1));
  });
}
