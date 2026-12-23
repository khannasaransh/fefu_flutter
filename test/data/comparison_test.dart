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
    final c = compare(await liveUntil(20, perDay: 5), perDay: 5)!;
    expect(c.other.health, c.real.health);
    expect(c.other.yearsLost, c.real.yearsLost);
    expect(c.real.health.first, 100);
    expect(c.real.yearsLost.first, 0);
    expect(c.real.yearsLost, hasLength(20));
    expect(c.real.health, hasLength(20), reason: 'birth and 19 whole days');
  });

  test('only the cigarettes change, and the air stays', () async {
    air.levels = {delhi.cell: 125.4};
    await born();
    final lung = await liveUntil(31, perDay: 10);
    final c = compare(lung, perDay: 0)!;
    // The air alone is 5.7 a day. From docs/lung-model.md: about 74 left.
    expect(c.other.health.last, closeTo(74, 1));
    expect(c.real.health.last, lessThan(c.other.health.last - 10));
    expect(c.real.yearsLost.last, greaterThan(c.other.yearsLost.last + 2));
    expect((c.real.smoked, c.other.smoked), (10, 0));
  });

  test('there is nothing to compare until the first day is over', () async {
    await born();
    now = DateTime(2026, 3, 1, 23, 59);
    expect(compare((await store.load()).lung!), isNull);
    now = DateTime(2026, 3, 2);
    expect(compare((await store.load()).lung!), isNotNull);
  });

  test('what is smoked today changes nothing until the day is over', () async {
    await born();
    final before = compare(await liveUntil(5, perDay: 5))!;
    await store.setTodayTotal(40);
    final after = compare((await store.load()).lung!)!;
    expect(after.real.health, before.real.health);
    expect(after.real.smoked, before.real.smoked);
  });

  test('starts with none for a smoker, and 5 for someone else', () async {
    await born();
    expect(compare(await liveUntil(3, perDay: 5))!.other.smoked, 0);
    await store.startNewLung('Second Wind');
    now = DateTime(2026, 3, 3, 21);
    await store.setTodayTotal(0);
    now = DateTime(2026, 3, 4, 9);
    expect(compare((await store.load()).lung!)!.other.smoked, 5);
  });

  test('says on which day the other lung would have died', () async {
    await born(baseline: 0, age: 79);
    now = DateTime(2027, 1, 10, 9);
    final c = compare((await store.load()).lung!, perDay: 60)!;
    // At 79 it can reach 94 in clean air. 60 a day takes 60/72 of a day more
    // from it with every day, so it gets 15 / (1 + 60/72) = 8.2 years.
    expect(c.other.diedDay, dayOf(DateTime(2026, 12, 24)));
    expect(c.other.lifespan, closeTo(87.2, 0.05));
    expect(c.other.end.death, DeathCause.lifespan);
    expect(c.real.diedDay, isNull);
    expect(c.real.health.last, 100);
    expect(c.other.health.length, lessThan(c.real.health.length));
  });

  group('in another city', () {
    /// Asks about Goa, whose air is always [pm25].
    Future<CityAir> inGoa(double pm25) async {
      air.levels[goa.cell] = pm25;
      return CityAir(goa, await store.pm25In(goa));
    }

    test('only the air changes, and the cigarettes stay', () async {
      air.levels = {delhi.cell: 125.4};
      await born();
      final lung = await liveUntil(31, perDay: 10);
      final c = compare(lung, city: await inGoa(22))!;
      expect((c.real.smoked, c.other.smoked), (10, 10));
      expect(c.perDay, isNull);
      final between = c.air!;
      expect(between.own, closeTo(125.4, 1e-9));
      expect(between.other, 22);
      expect(between.ownPlaces, ['Delhi']);
      expect(between.city, goa);
      expect(between.from, c.bornDay);
      // 22 µg/m³ is one a day, so it is like smoking 11 in clean air.
      final clean = CityAir(goa, {for (final d in lung.days) d.day: 0});
      final eleven = compare(lung, city: clean, perDay: 11)!;
      expect(c.other.health.last, closeTo(eleven.other.health.last, 1e-9));
      expect(c.other.health.last, greaterThan(c.real.health.last + 5));
    });

    test('the city and the cigarettes can change together', () async {
      air.levels = {delhi.cell: 125.4};
      await born();
      final lung = await liveUntil(20, perDay: 10);
      final c = compare(lung, city: await inGoa(0), perDay: 0)!;
      expect(c.other.health.toSet(), {100});
      expect((c.perDay, c.other.smoked), (0, 0));
    });

    test('one’s own city gives two identical lungs', () async {
      air.levels = {delhi.cell: 60};
      await born();
      final lung = await liveUntil(20, perDay: 5);
      final own = CityAir(delhi, await store.pm25In(delhi));
      final c = compare(lung, city: own)!;
      expect(c.other.health, c.real.health);
      expect(c.other.lifespan, c.real.lifespan);
      expect(c.air!.own, c.air!.other);
    });

    test('protection keeps working there', () async {
      air.levels = {delhi.cell: 44};
      await born(baseline: 0);
      await store.updateHabits(purifier: true, hoursOutside: 8);
      await store.setN95(true);
      final lung = await liveUntil(10, perDay: 0);
      final same = compare(lung, city: await inGoa(44))!;
      expect(same.other.health, same.real.health);
    });

    test('before the air history starts, both lungs live the same', () async {
      air.levels = {delhi.cell: 88};
      await born(baseline: 0);
      now = DateTime(2026, 5, 1, 9);
      await store.refreshAir();
      now = DateTime(2026, 7, 9, 9);
      await store.refreshAir();
      final lung = (await store.load()).lung!;
      final c = compare(lung, city: await inGoa(0))!;
      final before = 130 - 90;
      expect(c.air!.from, c.bornDay + before);
      expect(c.other.health.take(before + 1), c.real.health.take(before + 1));
      expect(
        c.other.health[before + 1],
        greaterThan(c.real.health[before + 1]),
      );
      expect(c.air!.own, closeTo(88, 1e-9));
      expect(c.air!.other, 0);
    });

    test('a day the city has no data for keeps the day before’s', () async {
      await born(baseline: 0);
      final lung = await liveUntil(6, perDay: 0);
      final first = lung.days.first.day;
      final c = compare(
        lung,
        city: CityAir(goa, {first + 1: 44, first + 3: 88}),
      )!;
      expect(c.air!.from, first + 1);
      expect(c.air!.other, (44 + 44 + 88 + 88) / 4);
    });

    test('waits for one’s own air, which would pass for clean', () async {
      air.levels = {};
      await born(baseline: 0);
      final lung = await liveUntil(4, perDay: 0);
      final city = await inGoa(44);
      expect(city.startsFor(lung), isNull);
      expect(compare(lung, city: city)!.air, isNull);
    });

    test('names the places one was, the longest first', () async {
      await born(baseline: 0);
      now = DateTime(2026, 3, 3);
      await store.setPlace(goa);
      now = DateTime(2026, 3, 8, 9);
      air.levels = {delhi.cell: 10, goa.cell: 20};
      await store.refreshAir();
      final lung = (await store.load()).lung!;
      final c = compare(lung, city: await inGoa(20))!;
      expect(c.air!.ownPlaces, ['Goa', 'Delhi']);
    });
  });
}
