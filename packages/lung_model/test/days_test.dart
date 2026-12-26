import 'package:lung_model/lung_model.dart';
import 'package:test/test.dart';

/// All tests use a lung born at midnight on 1 March, seen at noon on 4 March,
/// so days 0 to 2 are complete and day 3 is today.
final born = DateTime(2026, 3, 1);
final now = DateTime(2026, 3, 4, 12);

DateTime at(int day, [int hour = 10]) => DateTime(2026, 3, 1 + day, hour);
int d(int day) => dayOf(at(day));

List<ResolvedDay> resolve(
  List<LungEvent> events, {
  Map<int, double> pm = const {},
  DateTime? bornAt,
  List<Pause> pauses = const [],
}) => resolveDays(
  bornAt: bornAt ?? born,
  now: now,
  events: events,
  pm25ByDay: {for (final e in pm.entries) d(e.key): e.value},
  pauses: pauses,
);

HabitsChanged smoker(double perDay) =>
    HabitsChanged(at(0, 0), d(0), baseline: perDay);

void main() {
  test('logged cigarettes count, and other days have a usual amount', () {
    final days = resolve([
      smoker(5),
      Smoked(at(1), d(1)),
      Smoked(at(1, 12), d(1)),
    ]);
    expect(days[0].cigarettes, 5);
    expect(days[1].cigarettes, 2);
    expect(days[2].cigarettes, closeTo((5 + 2 + 5 * 5) / 7, 1e-9));
    expect(days.take(3).map((x) => x.logged), [null, 2, null]);
  });

  group('a day without an answer', () {
    /// Days with these totals after the birth day, or nothing where one is
    /// null, seen at noon on the day after the last one.
    List<ResolvedDay> after(
      List<int?> totals, {
      List<LungEvent> more = const [],
      int hour = 12,
    }) => resolveDays(
      bornAt: born,
      now: at(totals.length, hour),
      events: [
        smoker(10),
        for (final (i, n) in totals.indexed)
          if (n != null) SmokeTotal(at(i, 21), d(i), n),
        ...more,
      ],
      pm25ByDay: const {},
    );

    test('counts the mean of the seven days before it', () {
      final days = after([3, 4, 5, 3, 4, 5, 4, null]);
      expect(days[7].cigarettes, closeTo(4, 1e-9));
      expect(days[7].answered, isFalse);
    });

    test('never counts more than the usual amount that the user gave', () {
      expect(after([...List.filled(7, 30), null])[7].cigarettes, 10);
      expect(after([null, null, null])[2].cigarettes, closeTo(10, 1e-9));
    });

    test('starts over with a new usual amount', () {
      final days = after(
        [...List.filled(7, 0), null, null],
        more: [HabitsChanged(at(8, 9), d(8), baseline: 6)],
      );
      expect(days[7].cigarettes, 0);
      expect(days[8].cigarettes, closeTo(6, 1e-9));
    });

    test('is not a smoke-free one, even when it counts as none', () {
      final days = after([...List.filled(7, 0), null, null]);
      expect(days[6].smokeFree, isTrue);
      expect(days[7].cigarettes, 0);
      expect(days[7].smokeFree, isFalse);
    });

    test('is a smoke-free one for someone who does not smoke', () {
      expect(resolve([]).first.smokeFree, isTrue);
    });

    test('counts nothing after a smoke-free day while it lasts', () {
      expect(after([10, 10, 0], hour: 23).last.cigarettes, 0);
      // Once it is over, it is one without an answer like any other.
      expect(
        after([10, 10, 0, null])[3].cigarettes,
        closeTo((10 + 10 + 0 + 4 * 10) / 7, 1e-9),
      );
      expect(after([10, 10, 1]).last.cigarettes, greaterThan(0));
    });
  });

  test('after smoke-free days, the lung does not get worse overnight', () {
    for (var clean = 3; clean <= 8; clean++) {
      final days = resolveDays(
        bornAt: born,
        now: at(7 + clean),
        events: [
          smoker(10),
          for (var i = 7; i < 7 + clean; i++) SmokeTotal(at(i, 21), d(i), 0),
        ],
        pm25ByDay: const {},
      );
      final states = simulate(
        lungId: 'a',
        startAge: 30,
        days: [for (final d in days) d.input],
        infections: false,
      );
      expect(
        states.last.health,
        greaterThanOrEqualTo(states[states.length - 2].health),
        reason: 'after $clean days',
      );
      expect(states.last.mood, isNot(Mood.sad));
    }
  });

  test('a daily total replaces earlier taps and later taps add to it', () {
    final days = resolve([
      smoker(5),
      Smoked(at(0, 9), d(0)),
      SmokeTotal(at(0, 12), d(0), 7),
      Smoked(at(0, 20), d(0)),
    ]);
    expect(days.first.logged, 8);
  });

  test('the time of each cigarette is kept while all of them are known', () {
    List<DateTime>? times(List<LungEvent> events) =>
        resolve(events)[1].smokedAt;
    final taps = [Smoked(at(1, 9), d(1)), Smoked(at(1, 12), d(1))];
    expect(times(taps), [at(1, 9), at(1, 12)]);
    expect(times([]), isNull, reason: 'nothing is logged');
    expect(times([SmokeTotal(at(1, 21), d(1), 0)]), isEmpty);
    expect(times([SmokeTotal(at(1, 21), d(1), 4)]), isNull);
    // Undoing a tap is a lower total.
    expect(times([...taps, SmokeTotal(at(1, 13), d(1), 1)]), [at(1, 9)]);
    expect(times([...taps, SmokeTotal(at(1, 13), d(1), 5)]), isNull);
    expect(times([...taps, SmokeTotal(at(1, 13), d(1), null)]), isNull);
  });

  test('a part birth day stands for a usual day, or for more if smoked', () {
    double first(List<LungEvent> events, {int hour = 18}) =>
        resolve([smoker(5), ...events], bornAt: at(0, hour)).first.wholeDay;
    expect(first([]), 5);
    expect(first([SmokeTotal(at(0, 20), d(0), 1)]), 5);
    expect(first([SmokeTotal(at(0, 20), d(0), 9)]), 9);
    expect(first([CatchUp(at(3), d(3), from: d(0), to: d(0), perDay: 12)]), 12);
    // Born at midnight, the day was whole.
    expect(first([SmokeTotal(at(0, 20), d(0), 1)], hour: 0), 1);
    expect(
      resolve([smoker(5), Smoked(at(1), d(1))], bornAt: at(0, 18))[1].wholeDay,
      1,
    );
  });

  test('a smoke-free confirmation counts as zero, not as the baseline', () {
    final days = resolve([smoker(5), SmokeTotal(at(1, 21), d(1), 0)]);
    expect(days[1].cigarettes, 0);
    expect(days[1].logged, 0);
  });

  test('a catch-up answer replaces the baseline but not real logs', () {
    final days = resolve([
      smoker(5),
      Smoked(at(1), d(1)),
      CatchUp(at(3), d(3), from: d(0), to: d(1), perDay: 12),
    ]);
    expect(days.take(3).map((x) => x.cigarettes), [12, 1, 5]);
    expect(days.take(3).map((x) => x.answered), [true, true, false]);
  });

  test('new habits apply from their own day onward', () {
    final days = resolve([smoker(5), HabitsChanged(at(1), d(1), baseline: 2)]);
    expect(days.take(3).map((x) => x.cigarettes), [5, 2, 2]);
  });

  test('habits set before this lung was born still apply', () {
    final days = resolve([
      HabitsChanged(at(-30), d(-30), baseline: 4),
      Smoked(at(-30), d(-30)),
    ]);
    expect(days.take(3).map((x) => x.cigarettes), [4, 4, 4]);
  });

  group('air', () {
    test('adds one cigarette-equivalent per 22 µg/m³ for a typical day', () {
      final days = resolve([smoker(5)], pm: {0: 22, 1: 125.4});
      expect(days[0].airDose, closeTo(1, 1e-9));
      expect(days[1].dose, closeTo(10.7, 0.01));
    });

    test('an N95 cuts a typical day by 13% and a purifier by 39%', () {
      final days = resolve(
        [
          N95Worn(at(0), d(0), true),
          HabitsChanged(at(1), d(1), purifier: true),
        ],
        pm: {0: 22, 1: 22},
      );
      expect(days[0].airDose, closeTo(0.87, 0.005));
      expect(days[1].airDose, closeTo(0.61, 0.005));
      expect(days[0].n95, isTrue);
      expect(days[1].n95, isFalse);
    });

    test('an N95 can be un-logged', () {
      final days = resolve(
        [N95Worn(at(0, 9), d(0), true), N95Worn(at(0, 10), d(0), false)],
        pm: {0: 22},
      );
      expect(days[0].airDose, closeTo(1, 1e-9));
    });

    test('more hours outside means a higher dose', () {
      final days = resolve(
        [HabitsChanged(at(0), d(0), hoursOutside: 24)],
        pm: {0: 22},
      );
      // Fully outdoors: 1 / 0.5625 of the typical person's dose.
      expect(days[0].airDose, closeTo(1.78, 0.005));
    });

    test('a day keeps the habits it was lived with', () {
      final days = resolve([
        HabitsChanged(at(1), d(1), hoursOutside: 8, purifier: true),
      ]);
      expect(days.map((x) => x.hoursOutside), [3, 8, 8, 8]);
      expect(days.map((x) => x.purifier), [false, true, true, true]);
    });

    test('today has only breathed what its hours so far bring', () {
      double soFar(DateTime now) => resolveDays(
        bornAt: born,
        now: now,
        events: const [],
        pm25ByDay: {d(0): 22, d(1): 44},
      ).last.airSoFar;
      expect(soFar(at(1, 0)), 0);
      expect(soFar(at(1, 6)), closeTo(0.5, 1e-9));
      expect(soFar(DateTime(2026, 3, 2, 23, 59)), closeTo(2, 0.01));
      // The lung goes by the whole day: its dose is what a day like it brings.
      final days = resolve([], pm: {0: 22, 3: 44});
      expect(days.last.airDose, closeTo(2, 1e-9));
      expect(days.first.airSoFar, days.first.airDose);
    });

    test('missing days reuse the last known value and say so', () {
      final days = resolve([], pm: {-1: 44, 1: 22});
      expect(days.map((x) => x.pm25), [44, 22, 22, 22]);
      expect(days.map((x) => x.airEstimated), [true, false, true, true]);
    });
  });

  group('a pause', () {
    List<int> steps(List<Pause> pauses) => [
      for (final x in resolve([], pauses: pauses)) x.steps,
    ];

    test('takes away the time that the lung stands still', () {
      expect(steps([(from: at(1, 12), to: null)]), [10, 5, 0, 0]);
      expect(steps([(from: at(1, 12), to: at(2, 12))]), [10, 5, 5, 5]);
      expect(steps([(from: at(1, 6), to: at(1, 12))]), [10, 7, 10, 5]);
      expect(
        steps([(from: at(0, 12), to: at(1, 12)), (from: at(3, 6), to: null)]),
        [5, 5, 10, 2],
      );
    });

    test('from the start leaves nothing', () {
      expect(steps([(from: born, to: null)]), [0, 0, 0, 0]);
    });

    test('is seen on each day that it touches', () {
      final days = resolve([], pauses: [(from: at(1, 12), to: at(2, 12))]);
      expect([for (final x in days) x.paused], [false, true, true, false]);
    });

    test('keeps what was logged, but the lung does not change', () {
      final days = resolve(
        [smoker(5), SmokeTotal(at(2), d(2), 40)],
        pauses: [(from: at(1, 0), to: null)],
      );
      expect(days[2].logged, 40);
      final states = simulate(
        lungId: 'a',
        startAge: 30,
        days: [for (final x in days) x.input],
      );
      expect(states, hasLength(4));
      for (final s in states) {
        expect(s.health, states.first.health);
        expect(s.lungAge, states.first.lungAge);
        expect(s.projectedLifespan, states.first.projectedLifespan);
      }
    });
  });

  group('part days', () {
    test('today has only the sim days that have passed by now', () {
      final days = resolve([]);
      expect(days.map((x) => x.input.steps), [10, 10, 10, 5]);
    });

    test('the birth day starts at the hour of birth', () {
      final days = resolve([], bornAt: DateTime(2026, 3, 1, 18));
      expect(days.first.input.steps, 3); // 18:00 is 7.5 steps in
    });

    test('a lung born moments ago has not aged', () {
      final days = resolve([], bornAt: now);
      expect(days.single.input.steps, 0);
    });

    test(
      'today builds up the baseline by the hour until something is logged',
      () {
        expect(resolve([smoker(6)]).last.cigarettes, 3);
        expect(resolve([smoker(6), Smoked(at(3), d(3))]).last.cigarettes, 1);
      },
    );
  });
}
