import 'package:lung_model/lung_model.dart';

import 'app_state.dart';

/// What to ask first of someone who does not smoke, for whom none a day would
/// change nothing.
const _firstForNonSmokers = 5;

/// A lung's own days lived again, without infections (ADR-0032).
class Replay {
  const Replay({
    required this.smoked,
    required this.health,
    required this.yearsLost,
    required this.end,
    required this.diedDay,
  });

  /// Cigarettes a day, on average.
  final double smoked;

  /// At birth, and then at the end of each day it lived.
  final List<double> health;

  /// The years lost at the rate of each of those days.
  final List<double> yearsLost;

  /// How it is after the last whole day, or how it was when it died.
  final LungState end;

  /// The calendar day it died, or null if it is alive.
  final int? diedDay;

  double get lifespan => end.projectedLifespan;
}

/// The daily mean PM2.5 of a city that is only asked about.
class CityAir {
  const CityAir(this.place, this.pm25ByDay);
  final Place place;
  final Map<int, double> pm25ByDay;

  /// The first day of [lung] with air data on both sides. Without its own, the
  /// lung’s air would pass for clean. Null when there is no such day.
  int? startsFor(Lung lung) => _wholeDays(lung)
      .where((d) => !d.airEstimated && pm25ByDay.containsKey(d.day))
      .firstOrNull
      ?.day;
}

/// How the air of the two lungs differs.
class ComparedAir {
  const ComparedAir({
    required this.city,
    required this.from,
    required this.ownPlaces,
    required this.own,
    required this.other,
  });
  final Place city;

  /// The first day in the other city. Before it, both breathe the same air.
  final int from;

  /// Where the lung really was from then on, the most days first.
  final List<String> ownPlaces;

  /// The mean PM2.5 from then on, in µg/m³.
  final double own;
  final double other;
}

/// The lung as it was, beside what it would have been. A question, not
/// something that happened, so it is never stored.
class Comparison {
  const Comparison({
    required this.bornDay,
    required this.real,
    required this.other,
    required this.perDay,
    required this.air,
  });
  final int bornDay;
  final Replay real;
  final Replay other;

  /// The cigarettes a day asked about, or null for as many as were smoked.
  final int? perDay;

  /// Null when both lungs breathe the same air.
  final ComparedAir? air;
}

/// Today is left out: part of a day cannot be compared with a daily amount.
List<ResolvedDay> _wholeDays(Lung lung) =>
    lung.days.sublist(0, lung.days.length - 1);

double _mean(Iterable<double> values) =>
    values.reduce((a, b) => a + b) / values.length;

/// Replays the days of [lung] with [perDay] cigarettes on each, in the air of
/// [city], and everything else as it was. Without either, it asks about none
/// a day, or about a few for someone who smoked none.
///
/// Null until the first day is over.
Comparison? compare(Lung lung, {int? perDay, CityAir? city}) {
  final days = _wholeDays(lung);
  if (days.isEmpty) return null;

  Replay replay(
    List<({double cigarettes, double wholeDay, double air})> doses,
  ) {
    final states = simulate(
      lungId: lung.id,
      startAge: lung.startAge,
      days: [
        for (final (i, d) in doses.indexed)
          DayInput(
            dose: d.cigarettes + d.air,
            steps: days[i].steps,
            wholeDay: d.wholeDay + d.air,
          ),
      ],
      infections: false,
    );
    return Replay(
      smoked: _mean(doses.map((d) => d.cigarettes)),
      health: [100, for (final s in states) s.health],
      yearsLost: [0, for (final s in states) s.projectedYearsLost],
      end: states.last,
      diedDay: states.last.death == null ? null : days[states.length - 1].day,
    );
  }

  final from = city?.startsFor(lung);
  final breathed = [for (final d in days) d.pm25];
  if (from != null) {
    var pm25 = 0.0;
    for (final (i, d) in days.indexed) {
      if (d.day < from) continue;
      // As in the living lung, a day without data is like the one before it.
      breathed[i] = pm25 = city!.pm25ByDay[d.day] ?? pm25;
    }
  }

  final real = replay([
    for (final d in days)
      (cigarettes: d.cigarettes, wholeDay: d.wholeDay, air: d.airDose),
  ]);
  final picked =
      perDay ??
      (from != null
          ? null
          : real.smoked > 0
          ? 0
          : _firstForNonSmokers);
  final start = from == null ? 0 : from - days.first.day;
  return Comparison(
    bornDay: days.first.day,
    real: real,
    other: replay([
      for (final (i, d) in days.indexed)
        (
          cigarettes: picked?.toDouble() ?? d.cigarettes,
          wholeDay: picked?.toDouble() ?? d.wholeDay,
          air: airDose(
            breathed[i],
            hoursOutside: d.hoursOutside,
            n95: d.n95,
            purifier: d.purifier,
          ),
        ),
    ]),
    perDay: picked,
    air: from == null
        ? null
        : ComparedAir(
            city: city!.place,
            from: from,
            ownPlaces: _byDays(lung.places.sublist(start, days.length)),
            own: _mean(days.skip(start).map((d) => d.pm25)),
            other: _mean(breathed.skip(start)),
          ),
  );
}

/// Each place once, the one with the most days first.
List<String> _byDays(List<String> places) {
  final count = <String, int>{};
  for (final p in places) {
    count[p] = (count[p] ?? 0) + 1;
  }
  return count.keys.toList()..sort((a, b) => count[b]! - count[a]!);
}
