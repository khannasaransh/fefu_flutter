import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/data/progress.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

void main() {
  late FakeAir air;
  late AppDatabase db;
  late DateTime now;
  late AppStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1);
    air = FakeAir()..levels = {delhi.cell: 11};
    store = AppStore(db: db, clock: () => now, air: air);
  });
  tearDown(() => db.close());

  Future<void> born({double baseline = 10}) => store.completeOnboarding(
    lungName: 'Puff',
    age: 30,
    baseline: baseline,
    place: delhi,
  );

  /// Enters the totals from 1 March on, or nothing where one is null. Ends in
  /// the morning after the last one.
  Future<void> days(List<int?> totals) async {
    for (final (i, total) in totals.indexed) {
      now = DateTime(2026, 3, 1 + i, 22);
      await store.refreshAir();
      if (total != null) await store.setTodayTotal(total);
    }
    now = DateTime(2026, 3, 1 + totals.length, 8);
    await store.refreshAir();
  }

  Future<Lung> lung() async => (await store.load()).lung!;
  Future<List<int?>> spans() async => [
    for (final p in progressOf(await lung())) p.days,
  ];

  test('is what Trends shows for the first day and for now', () async {
    await born();
    await days([10, ...List.filled(19, 4)]);
    final it = await lung();
    final since = progressOf(it).first;
    expect(since.days, isNull);
    expect(since.before.yearsLost, it.states.first.projectedYearsLost);
    expect(since.now.yearsLost, it.state.projectedYearsLost);
    expect((since.before.smoked, since.now.smoked), (10, 4));
  });

  test(
    'can look back a week or a month, once there is a week before',
    () async {
      await born();
      await days([10, 9, 8, 7, 6, 5]);
      expect(await spans(), isEmpty);
      await days([10, 9, 8, 7, 6, 5, 4]);
      expect(await spans(), [null]);
      await days([10, 9, 8, 7, 6, 5, 4, 3, 2]);
      expect(await spans(), [null, 7]);
      final week = progressOf(await lung()).last;
      // Two days until then: the 1st and the 2nd. The 3rd to the 9th since.
      expect((week.before.smoked, week.now.smoked), (9.5, 5));
    },
  );

  test('is none when more years are lost than before', () async {
    await born();
    await days([5, ...List.filled(13, 12)]);
    expect(await spans(), isEmpty);
  });

  test('is none with more cigarettes, however much better the air', () async {
    air.levels = {delhi.cell: 300};
    await born();
    await days(List.filled(3, 5));
    air.levels = {delhi.cell: 5};
    await days([5, 5, 5, ...List.filled(12, 6)]);
    final it = await lung();
    expect(
      it.state.projectedYearsLost,
      lessThan(it.states.first.projectedYearsLost),
    );
    expect(await spans(), isEmpty);
  });

  test('is not only the end of a very bad first day', () async {
    await born(baseline: 5);
    await days([20, ...List.filled(9, 8)]);
    final it = await lung();
    expect(
      it.state.projectedYearsLost,
      lessThan(it.states.first.projectedYearsLost - 3),
    );
    expect(await spans(), isNot(contains(null)));
    // Nor when it is only back to the usual amount.
    await days([20, ...List.filled(9, 5)]);
    expect(await spans(), isNot(contains(null)));
    await days([20, ...List.filled(9, 3)]);
    expect(await spans(), contains(null));
  });

  test('can look back a month', () async {
    await born();
    await days([...List.filled(9, 10), ...List.filled(24, 4)]);
    expect(await spans(), [null, 30]);
    final month = progressOf(await lung()).last;
    expect((month.before.smoked, month.now.smoked), (10, 4));
  });

  test('is none while the air is a guess', () async {
    await born();
    await days(List.filled(5, 10));
    air.offline = true;
    await days([...List.filled(5, 10), ...List.filled(8, 0)]);
    expect((await lung()).finishedDays.last.airEstimated, isTrue);
    expect(await spans(), isEmpty);
  });

  test('takes a first day that was only a part for a usual one', () async {
    now = DateTime(2026, 3, 1, 20);
    await born();
    await days([2, ...List.filled(9, 1)]);
    final it = progressOf(await lung()).first;
    expect((it.before.smoked, it.before.guessed), (10, true));
  });

  test('says when a number of cigarettes is the usual one', () async {
    await born();
    await days([null, ...List.filled(9, 2)]);
    final it = progressOf(await lung()).first;
    expect((it.before.smoked, it.before.guessed), (10, true));
    expect((it.now.smoked, it.now.guessed), (2, false));
  });
}
