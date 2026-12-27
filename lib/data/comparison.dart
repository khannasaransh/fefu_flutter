import 'dart:math';

import 'package:lung_model/lung_model.dart';

import 'app_state.dart';
import 'usual_day.dart';

/// What to ask first of someone who does not smoke, for whom none a day would
/// change nothing.
const _firstForNonSmokers = 5;

/// A lung's own days lived again, without infections (ADR-0032), or the days
/// that follow them.
class Replay {
  const Replay({
    required this.smoked,
    required this.health,
    required this.yearsLost,
    required this.end,
    required this.diedDay,
  });

  /// Cigarettes a day, on average. A birth day that is only a part counts as a
  /// whole one, as it does for the years lost.
  final double smoked;

  /// At birth, and then at the end of each day it lived. Ahead, it starts with
  /// today. A lung that died before today has only its last value.
  final List<double> health;

  /// The years lost at the rate of each of those days.
  final List<double> yearsLost;

  /// How it is at the end of these days, or when it died.
  final LungState end;

  /// The calendar day it dies, or null if it lives through them all.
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
  int? startsFor(Lung lung) => _knownDays(lung)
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

  /// The first day in the other city. Before it, the air is as it was.
  final int from;

  /// Where the lung really was from then on, the most days first. Ahead, only
  /// the last week counts, here and below.
  final List<String> ownPlaces;

  /// The mean PM2.5 from then on, in µg/m³.
  final double own;
  final double other;
}

/// Something that keeps bad air out, and whether it is asked about.
class ComparedProtection {
  const ComparedProtection({
    required this.picked,
    required this.daysUsed,
    required this.always,
  });

  /// Used every day, never, or null for as it was.
  final bool? picked;

  /// Of the finished days, those on which it was really used.
  final int daysUsed;

  /// Whether the lung as it was has it all the time. Ahead, that goes by how it
  /// lives now.
  final bool always;

  /// Whether the other lung has it all the time.
  bool get on => picked ?? always;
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
    required this.n95,
    required this.purifier,
    required this.days,
    required this.ahead,
  });
  final int bornDay;
  final Replay real;
  final Replay other;

  /// The cigarettes a day asked about, or null for as many as were smoked.
  final int? perDay;

  /// Null when both lungs breathe the same air.
  final ComparedAir? air;
  final ComparedProtection n95;
  final ComparedProtection purifier;

  /// How many days are over. Ahead, that can be none.
  final int days;

  /// Whether the two show the next [planDays] days instead of those so far.
  final bool ahead;
}

/// Today is left out: part of a day cannot be compared with a daily amount.
List<ResolvedDay> _wholeDays(Lung lung) => lung.finishedDays;

/// The days that say where the lung is. On its first day that is today, the
/// only one there is.
List<ResolvedDay> _knownDays(Lung lung) =>
    lung.finishedDays.isEmpty ? lung.days : lung.finishedDays;

typedef _Dose = ({double cigarettes, double wholeDay, double air, int steps});

/// Lives the days of [lung] again with [perDay] cigarettes on each, in the air
/// of [city], with an [n95] outside or a [purifier] at home every day or never,
/// and everything else as it was. Asked about nothing, it takes none a day, or
/// a few for someone who smoked none.
///
/// With [ahead], both lungs then go on like that for [planDays] days. Until the
/// first day is over that goes by [baseline], the cigarettes a day that the user
/// says they smoke, or said at its birth. There are no days to live again yet,
/// so without [ahead] it is null.
Comparison? compare(
  Lung lung, {
  double? baseline,
  int? perDay,
  CityAir? city,
  bool? n95,
  bool? purifier,
  bool ahead = false,
}) {
  final past = _wholeDays(lung), known = _knownDays(lung);
  if (past.isEmpty && !ahead) return null;
  final days = ahead ? lung.days : past;
  final bornDay = days.first.day;

  Replay replay(List<_Dose> doses) {
    final states = simulate(
      lungId: lung.id,
      startAge: lung.startAge,
      days: [
        for (final d in doses)
          DayInput(
            dose: d.cigarettes + d.air,
            steps: d.steps,
            wholeDay: d.wholeDay + d.air,
          ),
      ],
      infections: false,
    );
    final shown = ahead
        ? states.skip(min(past.length, states.length - 1))
        : states;
    return Replay(
      smoked: mean(doses.skip(ahead ? days.length : 0).map((d) => d.wholeDay)),
      health: [if (!ahead) 100, for (final s in shown) s.health],
      yearsLost: [if (!ahead) 0, for (final s in shown) s.projectedYearsLost],
      end: states.last,
      diedDay: states.last.death == null ? null : bornDay + states.length - 1,
    );
  }

  /// [planDays] days that are all the same.
  Iterable<_Dose> goingOn({required double cigarettes, required double air}) =>
      Iterable.generate(
        planDays,
        (_) => (
          cigarettes: cigarettes,
          wholeDay: cigarettes,
          air: air,
          steps: stepsPerDay,
        ),
      );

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

  final usual = UsualDay.of(lung);
  // As on Plan.
  final usuallySmoked = usual.cigarettes ?? baseline ?? lung.usualAtBirth;
  // The days whose air is shown, and goes on ahead.
  final inCity = from == null ? 0 : from - bornDay;
  final first = ahead
      ? max(inCity, known.length - lastWeek(known).length)
      : inCity;
  final otherPm25 = from == null
      ? usual.pm25
      : mean(breathed.sublist(first, known.length));

  final picked =
      perDay ??
      (from != null || n95 != null || purifier != null
          ? null
          : past.isEmpty && usuallySmoked > 0 ||
                past.any((d) => d.cigarettes > 0)
          ? 0
          : _firstForNonSmokers);

  ComparedProtection protection(
    bool? picked,
    bool Function(ResolvedDay) used, {
    required bool now,
  }) {
    final daysUsed = past.where(used).length;
    return ComparedProtection(
      picked: picked,
      daysUsed: daysUsed,
      always: ahead ? now : daysUsed == past.length,
    );
  }

  return Comparison(
    bornDay: bornDay,
    days: past.length,
    ahead: ahead,
    real: replay([
      for (final d in days)
        (
          cigarettes: d.cigarettes,
          wholeDay: d.wholeDay,
          air: d.airDose,
          steps: d.steps,
        ),
      if (ahead)
        ...goingOn(cigarettes: usuallySmoked, air: usual.airDoseWith()),
    ]),
    other: replay([
      for (final (i, d) in days.indexed)
        (
          // Of today, only the part that is over.
          cigarettes: picked == null
              ? d.cigarettes
              : i < past.length
              ? picked.toDouble()
              : picked * d.steps / stepsPerDay,
          wholeDay: picked?.toDouble() ?? d.wholeDay,
          air: airDose(
            breathed[i],
            hoursOutside: d.hoursOutside,
            n95: n95 ?? d.n95,
            purifier: purifier ?? d.purifier,
          ),
          steps: d.steps,
        ),
      if (ahead)
        ...goingOn(
          cigarettes: picked?.toDouble() ?? usuallySmoked,
          air: usual.airDoseWith(
            pm25: otherPm25,
            masked: switch (n95) {
              null => null,
              final on => on ? 1 : 0,
            },
            purifier: purifier,
          ),
        ),
    ]),
    perDay: picked,
    n95: protection(n95, (d) => d.n95, now: usual.masked == 1),
    purifier: protection(purifier, (d) => d.purifier, now: usual.purifier),
    air: from == null
        ? null
        : ComparedAir(
            city: city!.place,
            from: from,
            ownPlaces: placesByDays(lung.places.sublist(first, known.length)),
            own: ahead
                ? usual.pm25
                : mean(known.skip(first).map((d) => d.pm25)),
            other: otherPm25,
          ),
  );
}

/// Each place once, the one with the most days first.
List<String> placesByDays(List<String> places) {
  final count = <String, int>{};
  for (final p in places) {
    count[p] = (count[p] ?? 0) + 1;
  }
  return count.keys.toList()..sort((a, b) => count[b]! - count[a]!);
}
