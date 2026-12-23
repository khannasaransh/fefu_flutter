import 'package:lung_model/lung_model.dart';
import 'package:test/test.dart';

/// Runs a lung on the same dose every day. Expected values throughout come from
/// the tables in docs/lung-model.md, section 5.
List<LungState> steady(
  double dose,
  int days, {
  double age = 30,
  String id = 'lung',
}) => simulate(
  lungId: id,
  startAge: age,
  days: List.filled(days, DayInput(dose: dose)),
);

void main() {
  test('a lung in clean air stays fully healthy', () {
    final end = steady(0, 365).last;
    expect(end.health, 100);
  });

  test('5 a day in US AQI 200 air damages the lung as the spec table says', () {
    final s = steady(10.7, 365);
    final health = [
      for (final d in [7, 30, 90, 365]) s[d - 1].health.round(),
    ];
    expect(health, [67, 64, 63, 61]);
  });

  test('quitting after 30 days heals the lung over about two weeks', () {
    final s = simulate(
      lungId: 'lung',
      startAge: 30,
      days: [
        ...List.filled(30, const DayInput(dose: 10.7)),
        ...List.filled(30, const DayInput(dose: 0)),
      ],
    );
    final health = [
      for (final d in [30, 33, 37, 44]) s[d - 1].health.round(),
    ];
    expect(health, [64, 74, 83, 92]);
    expect(s.last.health, lessThan(100), reason: 'scarring never heals');
  });

  test('immunity settles at the level the spec table gives for each dose', () {
    final settled = {
      for (final d in [0.0, 1.0, 5.0, 10.7, 25.7, 40.0])
        d: steady(d, 20).last.immunity.round(),
    };
    expect(settled, {0: 100, 1: 93, 5: 74, 10.7: 58, 25.7: 39, 40: 31});
  });

  test('immunity recovers within days of quitting', () {
    final s = simulate(
      lungId: 'lung',
      startAge: 30,
      days: [
        ...List.filled(30, const DayInput(dose: 10.7)),
        ...List.filled(3, const DayInput(dose: 0)),
      ],
    );
    expect(s.last.immunity.round(), 95);
  });

  test('a lung ages ten days for every real day', () {
    expect(steady(0, 73).last.lungAge, closeTo(32, 0.0001));
  });

  test('projected lifespan for a 30-year-old matches the spec table', () {
    final projected = {
      for (final d in [0.0, 5.0, 5.7, 10.7, 20.0, 25.7])
        d: steady(d, 1).last.projectedLifespan,
    };
    final table = <double, double>{
      0: 80.0,
      5: 76.8,
      5.7: 76.3,
      10.7: 73.5,
      20: 69.1,
      25.7: 66.8,
    };
    for (final e in table.entries) {
      expect(projected[e.key], closeTo(e.value, 0.1), reason: 'dose ${e.key}');
    }
  });

  test('projected lifespan follows the last 7 days, not older habits', () {
    final s = simulate(
      lungId: 'lung',
      startAge: 30,
      days: [
        ...List.filled(30, const DayInput(dose: 20)),
        ...List.filled(7, const DayInput(dose: 0)),
      ],
    );
    expect(s[29].projectedLifespan, lessThan(70));
    expect(s[33].projectedLifespan, inExclusiveRange(70, 79));
    // 300 sim days at 20 a day cost 300 * 20 * 20 minutes = 0.23 years.
    expect(s.last.projectedLifespan, closeTo(79.77, 0.01));
  });

  test('today counts towards the projection only once it is over', () {
    LungState after(double dose, int steps) => simulate(
      lungId: 'lung',
      startAge: 30,
      days: [
        ...List.filled(9, const DayInput(dose: 10)),
        DayInput(dose: dose, steps: steps),
      ],
    ).last;
    final yesterday = steady(10, 9).last.projectedYearsLost;
    expect(after(0, 0).projectedYearsLost, yesterday);
    for (final dose in [0.0, 10.0, 40.0]) {
      expect(after(dose, 9).projectedYearsLost, closeTo(yesterday, 0.02));
    }
    expect(after(0, 10).projectedYearsLost, lessThan(yesterday - 0.5));
    expect(after(40, 10).projectedYearsLost, greaterThan(yesterday + 0.5));
  });

  test('a new lung goes by its birth day, though that is a part day', () {
    final s = simulate(
      lungId: 'lung',
      startAge: 30,
      days: const [DayInput(dose: 10, steps: 4), DayInput(dose: 0, steps: 5)],
    );
    final expected = steady(10, 1).last.projectedYearsLost;
    expect(s.first.projectedYearsLost, closeTo(expected, 0.02));
    expect(s.last.projectedYearsLost, closeTo(expected, 0.02));
  });

  test('the whole day given for a birth day moves only the projection', () {
    LungState born({double? wholeDay}) => simulate(
      lungId: 'lung',
      startAge: 30,
      days: [DayInput(dose: 2, steps: 3, wholeDay: wholeDay)],
    ).last;
    final usual = born(wholeDay: 10);
    expect(
      usual.projectedYearsLost,
      closeTo(steady(10, 1).last.projectedYearsLost, 0.02),
    );
    expect(born().projectedYearsLost, lessThan(2));
    expect(usual.health, born().health);
    expect(usual.immunity, born().immunity);
  });

  test('the years lost are what is missing from a full life', () {
    expect(steady(0, 1).last.projectedYearsLost, closeTo(0, 0.01));
    expect(steady(5.7, 1).last.projectedYearsLost, closeTo(80 - 76.3, 0.1));
    // At 78 a full life is 93, not 80.
    expect(steady(0, 1, age: 78).last.projectedYearsLost, closeTo(0, 0.01));
    final died = steady(10.7, 3000).last;
    expect(died.death, isNotNull);
    expect(died.projectedYearsLost, closeTo(80 - died.lungAge, 1e-9));
  });

  test('a lung in clean air dies of old age at 80 and the run stops there', () {
    final s = steady(0, 3000);
    expect(s.last.death, DeathCause.lifespan);
    expect(s.last.lungAge, closeTo(80, 0.05));
    expect(s.length, 1825); // 50 years at 10x is 5 real years
    expect(s[s.length - 2].death, isNull);
  });

  test('a steady dose brings death at the projected age', () {
    final s = steady(10.7, 3000);
    expect(s.last.death, DeathCause.lifespan);
    expect(s.last.lungAge, closeTo(73.5, 0.1));
  });

  test('users over 65 still get 15 years', () {
    expect(steady(0, 1, age: 78).last.projectedLifespan, closeTo(93, 0.01));
    expect(steady(0, 1, age: 60).last.projectedLifespan, closeTo(80, 0.01));
  });

  group('infections', () {
    bool everInfected(double dose, String id) =>
        steady(dose, 60, id: id).any((s) => s.infection > 0);

    test('hit weak lungs and never strong ones', () {
      final ids = [for (var n = 0; n < 40; n++) 'lung-$n'];
      expect(ids.where((id) => everInfected(10.7, id)), isEmpty);
      expect(ids.where((id) => everInfected(25.7, id)), hasLength(40));
    });

    test('are the same on every run but differ between lungs', () {
      List<double> infection(String id) => [
        for (final s in steady(25.7, 60, id: id)) s.infection,
      ];
      expect(infection('a'), infection('a'));
      expect(infection('a'), isNot(infection('b')));
    });

    test('lower health by their own strength', () {
      final s = steady(25.7, 60).firstWhere((s) => s.infectionStarted);
      expect(s.infection, greaterThan(0));
      expect(
        s.health,
        closeTo(100 - s.scarring - s.reversible - s.infection, 1e-9),
      );
    });

    test('bring median health to the spec table at a pack a day', () {
      final runs = [
        for (var n = 0; n < 200; n++) steady(25.7, 365, id: 'lung-$n'),
      ];
      double median(int day) =>
          (runs.map((s) => s[day - 1].health).toList()..sort())[100];
      expect(median(7), closeTo(54, 2));
      expect(median(90), closeTo(44, 2));
      expect(median(365), closeTo(38, 2));
    });
  });

  group('crisis', () {
    double deathsWithin(int days, double dose) {
      var dead = 0;
      for (var n = 0; n < 200; n++) {
        if (steady(dose, days, id: 'c-$n').last.death == DeathCause.crisis) {
          dead++;
        }
      }
      return dead / 200;
    }

    test('kills most lungs within 90 days at an extreme dose', () {
      expect(deathsWithin(30, 40), closeTo(0.40, 0.1));
      expect(deathsWithin(90, 40), closeTo(0.91, 0.06));
    });

    test('almost never kills within a year at a pack a day in AQI 200', () {
      expect(deathsWithin(365, 25.7), lessThan(0.01));
    });

    test('gives at least two critical days of warning', () {
      for (var n = 0; n < 50; n++) {
        final s = steady(50, 200, id: 'w-$n');
        expect(s.last.death, DeathCause.crisis);
        expect(s[s.length - 2].isCritical, isTrue);
      }
    });
  });

  group('mood', () {
    List<Mood> moods(List<(double, int)> stretches, {String id = 'lung'}) => [
      for (final s in simulate(
        lungId: id,
        startAge: 30,
        days: [
          for (final (dose, days) in stretches)
            ...List.filled(days, DayInput(dose: dose)),
        ],
      ))
        s.mood,
    ];

    test('is sad while habits are making the lung worse', () {
      expect(moods([(10.7, 3)]).last, Mood.sad);
    });

    test('is happy after quitting even though the lung is still damaged', () {
      expect(moods([(10.7, 30), (0, 3)]).last, Mood.happy);
    });

    test('when steady depends on the dose', () {
      expect(moods([(1, 60)]).last, Mood.content);
      expect(moods([(5, 60)]).last, Mood.uneasy);
    });

    test('is sick during an infection and critical near death', () {
      expect(moods([(25.7, 60)]), contains(Mood.sick));
      final dying = moods([(50, 200)]);
      expect(dying.last, Mood.critical);
    });
  });

  test('a part day only moves the lung by the steps that have passed', () {
    LungState after(int steps) => simulate(
      lungId: 'lung',
      startAge: 30,
      days: [DayInput(dose: 10, steps: steps)],
    ).last;
    expect(after(0).health, 100);
    expect(after(0).lungAge, 30);
    expect(after(5).lungAge, closeTo(30 + 5 / 365, 1e-9));
    expect(after(5).health, inExclusiveRange(after(10).health, 100));
  });

  test('without infections, only the dose decides', () {
    List<LungState> run(String id) => simulate(
      lungId: id,
      startAge: 30,
      days: List.filled(90, const DayInput(dose: 60)),
      infections: false,
    );
    final s = run('one');
    // 100, less 60 that settles at this dose and 4.2 of scarring. With
    // infections, no lung lives through this.
    expect(s, hasLength(90));
    expect(s.last.death, isNull);
    expect(s.last.health, closeTo(35.8, 0.1));
    expect(s.any((d) => d.infectionStarted), isFalse);
    expect(run('two').last.health, s.last.health);
  });

  test('refuses a model version it does not know', () {
    expect(
      () => simulate(
        lungId: 'lung',
        startAge: 30,
        days: const [],
        modelVersion: currentModelVersion + 1,
      ),
      throwsArgumentError,
    );
  });
}
