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
    required this.end,
    required this.diedDay,
  });

  /// Cigarettes a day, on average.
  final double smoked;

  /// At birth, and then at the end of each day it lived.
  final List<double> health;

  /// How it is after the last whole day, or how it was when it died.
  final LungState end;

  /// The calendar day it died, or null if it is alive.
  final int? diedDay;

  double get lifespan => end.projectedLifespan;
}

/// The lung as it was, beside what it would have been. A question, not
/// something that happened, so it is never stored.
class Comparison {
  const Comparison({
    required this.bornDay,
    required this.real,
    required this.other,
  });
  final int bornDay;
  final Replay real;
  final Replay other;
}

/// Replays the days of [lung] with [perDay] cigarettes on each, and everything
/// else as it was. Without [perDay] it starts with none, or with a few for
/// someone who smoked none.
///
/// Today is left out: part of a day cannot be compared with a daily amount.
/// Null until the first day is over.
Comparison? compareSmoking(Lung lung, {int? perDay}) {
  final days = lung.days.sublist(0, lung.days.length - 1);
  if (days.isEmpty) return null;

  Replay replay(double Function(ResolvedDay) cigarettes) {
    final states = simulate(
      lungId: lung.id,
      startAge: lung.startAge,
      days: [
        for (final d in days)
          DayInput(dose: cigarettes(d) + d.airDose, steps: d.steps),
      ],
      infections: false,
    );
    return Replay(
      smoked: days.fold(0.0, (sum, d) => sum + cigarettes(d)) / days.length,
      health: [100, for (final s in states) s.health],
      end: states.last,
      diedDay: states.last.death == null ? null : days[states.length - 1].day,
    );
  }

  final real = replay((d) => d.cigarettes);
  final picked = perDay ?? (real.smoked > 0 ? 0 : _firstForNonSmokers);
  return Comparison(
    bornDay: days.first.day,
    real: real,
    other: replay((_) => picked.toDouble()),
  );
}
