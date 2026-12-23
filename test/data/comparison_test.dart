import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/comparison.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late FakeAir air;
  late AppStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1, 9);
    air = FakeAir()..levels = {delhi.cell: 0};
    store = AppStore(db: db, clock: () => now, air: air);
  });
  tearDown(() => db.close());

  Future<void> born({double baseline = 5, int age = 30}) =>
      store.completeOnboarding(
        lungName: 'Puff',
        age: age,
        baseline: baseline,
        place: delhi,
      );

  /// Logs [perDay] each evening until the morning of the given March day.
  Future<Lung> liveUntil(int day, {required int perDay}) async {
    for (var d = 1; d < day; d++) {
      now = DateTime(2026, 3, d, 21);
      await store.setTodayTotal(perDay);
      await store.refreshAir();
    }
    now = DateTime(2026, 3, day, 9);
    await store.refreshAir();
    return (await store.load()).lung!;
  }

  test('the amount really smoked gives two identical lungs', () async {
    air.levels = {delhi.cell: 60};
    await born();
    final c = compareSmoking(await liveUntil(20, perDay: 5), perDay: 5)!;
    expect(c.other.health, c.real.health);
    expect(c.other.lifespan, c.real.lifespan);
    expect(c.real.health.first, 100);
    expect(c.real.health, hasLength(20), reason: 'birth and 19 whole days');
  });

  test('only the cigarettes change, and the air stays', () async {
    air.levels = {delhi.cell: 125.4};
    await born();
    final lung = await liveUntil(31, perDay: 10);
    final c = compareSmoking(lung, perDay: 0)!;
    // The air alone is 5.7 a day. From docs/lung-model.md: about 74 left.
    expect(c.other.health.last, closeTo(74, 1));
    expect(c.real.health.last, lessThan(c.other.health.last - 10));
    expect(c.real.lifespan, lessThan(c.other.lifespan));
    expect((c.real.smoked, c.other.smoked), (10, 0));
  });

  test('there is nothing to compare until the first day is over', () async {
    await born();
    now = DateTime(2026, 3, 1, 23, 59);
    expect(compareSmoking((await store.load()).lung!), isNull);
    now = DateTime(2026, 3, 2);
    expect(compareSmoking((await store.load()).lung!), isNotNull);
  });

  test('what is smoked today changes nothing until the day is over', () async {
    await born();
    final before = compareSmoking(await liveUntil(5, perDay: 5))!;
    await store.setTodayTotal(40);
    final after = compareSmoking((await store.load()).lung!)!;
    expect(after.real.health, before.real.health);
    expect(after.real.smoked, before.real.smoked);
  });

  test('starts with none for a smoker, and 5 for someone else', () async {
    await born();
    expect(compareSmoking(await liveUntil(3, perDay: 5))!.other.smoked, 0);
    await store.startNewLung('Second Wind');
    now = DateTime(2026, 3, 3, 21);
    await store.setTodayTotal(0);
    now = DateTime(2026, 3, 4, 9);
    expect(compareSmoking((await store.load()).lung!)!.other.smoked, 5);
  });

  test('says on which day the other lung would have died', () async {
    await born(baseline: 0, age: 79);
    now = DateTime(2027, 1, 10, 9);
    final c = compareSmoking((await store.load()).lung!, perDay: 60)!;
    // At 79 it can reach 94 in clean air. 60 a day takes 60/72 of a day more
    // from it with every day, so it gets 15 / (1 + 60/72) = 8.2 years.
    expect(c.other.diedDay, dayOf(DateTime(2026, 12, 24)));
    expect(c.other.lifespan, closeTo(87.2, 0.05));
    expect(c.other.end.death, DeathCause.lifespan);
    expect(c.real.diedDay, isNull);
    expect(c.real.health.last, 100);
    expect(c.other.health.length, lessThan(c.real.health.length));
  });
}
