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

  test('a birth day that is only a part counts as a whole one', () async {
    now = DateTime(2026, 3, 1, 18);
    await born();
    await store.logCigarette();
    now = DateTime(2026, 3, 2, 9);
    // One in those six hours does not make it a day of one.
    final c = compare((await store.load()).lung!, perDay: 2)!;
    expect(c.real.smoked, closeTo(5, 1e-9));
    expect(c.other.smoked, closeTo(2, 1e-9));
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

  group('with protection', () {
    /// The same lung without protection, where the air is like [dose]
    /// cigarettes a day.
    Replay inAirLike(Lung lung, double dose) => compare(
      lung,
      city: CityAir(goa, {for (final d in lung.days) d.day: dose * 22}),
      perDay: 0,
    )!.other;

    // Three hours outside. From docs/lung-model.md: an N95 leaves 13/15 of the
    // air, a purifier 11/18, and both together 43/90.
    for (final (name, n95, purifier, dose, left) in [
      ('an N95', true, null, 15.0, 13.0),
      ('a purifier', null, true, 18.0, 11.0),
      ('both', true, true, 18.0, 8.6),
    ]) {
      test('$name takes the edge off the air, and nothing else', () async {
        air.levels = {delhi.cell: dose * 22};
        await born(baseline: 0);
        final lung = await liveUntil(12, perDay: 0);
        final c = compare(lung, n95: n95, purifier: purifier)!;
        final like = inAirLike(lung, left);
        expect(c.other.health.last, closeTo(like.health.last, 1e-9));
        expect(c.other.yearsLost.last, closeTo(like.yearsLost.last, 1e-9));
        expect(c.other.yearsLost.last, lessThan(c.real.yearsLost.last));
        expect(c.perDay, isNull, reason: 'the cigarettes stay as smoked');
      });
    }

    test('can go together with a different amount', () async {
      air.levels = {delhi.cell: 15 * 22};
      await born();
      final lung = await liveUntil(12, perDay: 10);
      final c = compare(lung, n95: true, perDay: 2)!;
      expect(
        c.other.health.last,
        closeTo(inAirLike(lung, 13 + 2).health.last, 1e-9),
      );
    });

    test('that was used all along makes no difference', () async {
      air.levels = {delhi.cell: 125.4};
      await born();
      await store.updateHabits(purifier: true);
      for (var d = 1; d <= 9; d++) {
        now = DateTime(2026, 3, d, 20);
        await store.setN95(true);
        await store.setTodayTotal(5);
        await store.refreshAir();
      }
      now = DateTime(2026, 3, 10, 9);
      final lung = (await store.load()).lung!;
      final same = compare(lung, n95: true, purifier: true)!;
      expect(same.other.health, same.real.health);
      expect(same.other.yearsLost, same.real.yearsLost);
      expect((same.n95.always, same.purifier.always), (true, true));

      final without = compare(lung, n95: false)!;
      expect(
        without.other.yearsLost.last,
        greaterThan(without.real.yearsLost.last),
      );

      final ahead = compare(lung, n95: true, purifier: true, ahead: true)!;
      expect(ahead.other.health.last, closeTo(ahead.real.health.last, 0.05));
      // No N95 is logged yet today, so a trace of today stays.
      expect(
        ahead.other.yearsLost.last,
        closeTo(ahead.real.yearsLost.last, 0.001),
      );
    });

    test('ahead goes by what is used now, not by the days before', () async {
      air.levels = {delhi.cell: 125.4};
      await born();
      final past = await liveUntil(10, perDay: 5);
      expect(compare(past, ahead: true)!.purifier.always, isFalse);
      await store.updateHabits(purifier: true);
      final lung = (await store.load()).lung!;
      expect(compare(lung)!.purifier.always, isFalse);
      expect(compare(lung, ahead: true)!.purifier.always, isTrue);
    });

    test('knows on how many days it was used', () async {
      await born();
      now = DateTime(2026, 3, 1, 20);
      await store.setN95(true);
      final c = compare(await liveUntil(5, perDay: 5))!;
      expect((c.n95.daysUsed, c.purifier.daysUsed, c.days), (1, 0, 4));
      expect(c.n95.always, isFalse);
    });
  });

  group('the next 30 days', () {
    test('go on as the lung lives now, exactly as on Plan', () async {
      air
        ..levels = {delhi.cell: 90}
        ..shape = (hour) => 1 + (hour ~/ 24 % 5) / 5;
      await born();
      await store.updateHabits(hoursOutside: 6, purifier: true);
      for (var d = 1; d <= 12; d++) {
        now = DateTime(2026, 3, d, 20);
        if (d.isEven) await store.setN95(true);
        await store.setTodayTotal(d);
        await store.refreshAir();
      }
      now = DateTime(2026, 3, 13, 15);
      await store.setTodayTotal(3);
      await store.refreshAir();
      final s = await store.load();
      final c = compare(s.lung!, ahead: true)!;
      expect(c.real.health, s.plan!.asNow.health);
      expect(c.real.yearsLost, s.plan!.asNow.yearsLost);
      expect(c.real.health, hasLength(31));
      expect(c.real.smoked, 9, reason: 'the mean of 6 to 12');
    });

    test('on the first day go by the usual amount, as on Plan', () async {
      air.levels = {delhi.cell: 60, goa.cell: 10};
      now = DateTime(2026, 3, 1, 15);
      await born(baseline: 7);
      await store.refreshAir();
      await store.logCigarette();
      await store.updateHabits(baseline: 10);
      final s = await store.load();
      final baseline = s.habits.baseline;
      final c = compare(s.lung!, baseline: baseline, ahead: true)!;
      expect(c.real.health, s.plan!.asNow.health);
      expect(c.real.yearsLost, s.plan!.asNow.yearsLost);
      expect(c.real.health, hasLength(31));
      expect((c.real.smoked, c.other.smoked, c.days), (10, 0, 0));
      expect(c.other.yearsLost.last, lessThan(c.real.yearsLost.last - 1));

      final inGoa = compare(
        s.lung!,
        baseline: baseline,
        city: CityAir(goa, await store.pm25In(goa)),
        ahead: true,
      )!;
      expect(inGoa.perDay, isNull);
      expect((inGoa.air!.own, inGoa.air!.other), (60, 10));
      expect(inGoa.air!.ownPlaces, ['Delhi']);
      expect(inGoa.other.health.last, greaterThan(inGoa.real.health.last));
      final home = compare(
        s.lung!,
        baseline: baseline,
        city: CityAir(delhi, await store.pm25In(delhi)),
        ahead: true,
      )!;
      expect(home.other.health, home.real.health);
    });

    test('start where each lung has come to', () async {
      air.levels = {delhi.cell: 0};
      await born();
      final lung = await liveUntil(21, perDay: 10);
      final c = compare(lung, perDay: 0, ahead: true)!;
      final sofar = compare(lung, perDay: 0)!;
      expect(c.other.health.toSet(), {100});
      expect(c.real.health.first, closeTo(sofar.real.health.last, 1));
      expect(c.real.health.last, lessThan(c.real.health.first));
      expect((c.real.smoked, c.other.smoked), (10, 0));
    });

    test('keep asking the same after someone has stopped', () async {
      air.levels = {delhi.cell: 0};
      await born();
      for (var d = 1; d <= 20; d++) {
        now = DateTime(2026, 3, d, 21);
        await store.setTodayTotal(d <= 3 ? 10 : 0);
      }
      final lung = (await store.load()).lung!;
      final c = compare(lung, ahead: true)!;
      expect((c.perDay, c.real.smoked), (0, 0));
      expect(compare(lung)!.perDay, 0);
    });

    test('carry on in the other city’s air', () async {
      air.levels = {delhi.cell: 125.4, goa.cell: 22};
      await born();
      final lung = await liveUntil(20, perDay: 0);
      final city = CityAir(goa, await store.pm25In(goa));
      final c = compare(lung, city: city, ahead: true)!;
      expect(c.air!.own, closeTo(125.4, 1e-9));
      expect(c.air!.other, 22);
      expect(c.air!.ownPlaces, ['Delhi']);
      // One a day in clean air. From docs/lung-model.md: 50 / 73 years.
      expect(c.other.yearsLost.last, closeTo(50 / 73, 0.02));
    });

    test('one’s own city changes nothing there either', () async {
      air
        ..levels = {delhi.cell: 90}
        ..shape = (hour) => 1 + (hour ~/ 24 % 5) / 5;
      await born();
      final lung = await liveUntil(20, perDay: 5);
      final own = CityAir(delhi, await store.pm25In(delhi));
      final c = compare(lung, city: own, ahead: true)!;
      expect(c.other.yearsLost.last, closeTo(c.real.yearsLost.last, 0.001));
      expect(c.other.health.last, closeTo(c.real.health.last, 0.05));
    });

    test('can end the other lung, or find it already gone', () async {
      await born(baseline: 0, age: 79);
      now = DateTime(2026, 12, 10, 9);
      var c = compare((await store.load()).lung!, perDay: 60, ahead: true)!;
      // A day later than above, because only a part of today is over.
      expect(c.other.diedDay, dayOf(DateTime(2026, 12, 25)));
      expect(c.other.health, hasLength(16), reason: 'today and 15 more');
      now = DateTime(2027, 1, 10, 9);
      c = compare((await store.load()).lung!, perDay: 60, ahead: true)!;
      expect(c.other.diedDay, dayOf(DateTime(2026, 12, 24)));
      expect(c.other.health, hasLength(1));
    });
  });
}
