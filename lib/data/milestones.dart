import 'dart:math';

import 'package:lung_model/lung_model.dart';

import 'app_state.dart';
import 'usual_day.dart';

/// What a milestone is about, the most important first (ADR-0038).
enum MilestoneKind { inARow, smokeFree, wonBack }

/// Good news that was reached once and is never taken away. Not the 30-day
/// milestone on the Plan, which looks ahead (ADR-0036).
class Milestone {
  const Milestone({
    required this.kind,
    required this.amount,
    required this.day,
    required this.lungId,
    required this.lungName,
  });

  /// Null for a kind that only a newer version knows.
  static Milestone? fromJson(Map<String, dynamic> j, {required String name}) {
    final kind = MilestoneKind.values.asNameMap()[j['kind']];
    return kind == null
        ? null
        : Milestone(
            kind: kind,
            amount: j['amount'] as int,
            day: j['day'] as int,
            lungId: j['lungId'] as String,
            lungName: name,
          );
  }

  final MilestoneKind kind;

  /// Days, or years for [MilestoneKind.wonBack].
  final int amount;

  /// The day that completed it.
  final int day;

  /// The lung of that time.
  final String lungId;
  final String lungName;

  /// The same for the same milestone, so that it can only be stored once.
  /// Smoke-free days belong to the user, and years to one lung.
  String get id => [
    'milestone',
    kind.name,
    '$amount',
    if (kind == MilestoneKind.wonBack) lungId,
  ].join('-');

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'amount': amount,
    'day': day,
    'lungId': lungId,
  };
}

/// How many days went by without a cigarette. Only finished days count.
class SmokeFreeDays {
  const SmokeFreeDays({
    required this.inAll,
    required this.thisMonth,
    required this.inARow,
  });

  /// [days] are the numbers of the smoke-free days, oldest first.
  factory SmokeFreeDays.of(
    List<int> days, {
    required int today,
    required bool smokedToday,
  }) {
    final date = dayStart(today);
    final monthStart = dayOf(DateTime(date.year, date.month));
    var inARow = 0;
    if (!smokedToday) {
      final known = days.toSet();
      while (known.contains(today - 1 - inARow)) {
        inARow++;
      }
    }
    return SmokeFreeDays(
      inAll: days.length,
      thisMonth: days.where((d) => d >= monthStart).length,
      inARow: inARow,
    );
  }

  final int inAll;
  final int thisMonth;

  /// Up to yesterday, or 0 once a cigarette is logged today.
  final int inARow;
}

/// Close together at first, when it is hardest, and then further apart.
bool _worthTelling(int days) =>
    const {1, 3, 7, 14, 30, 60, 90, 180}.contains(days) || days % 365 == 0;

/// The largest milestone in [years], or 0.
int _wholeStep(double years) => switch (years) {
  >= 5 => years ~/ 5 * 5,
  >= 2 => 2,
  >= 1 => 1,
  _ => 0,
};

/// The years lost go by this many days. With fewer, one good day would look
/// like years.
const _week = 7;

/// How many years have to be won back beyond a milestone while the day's air is
/// partly a forecast. One day that is wrong by 50 µg/m³ moves them by less.
const _forecastMargin = 0.25;

/// The years this [lung] would have lost had its user gone on as before: with
/// the usual number of cigarettes, and protected as on the first day. The air
/// is that of a week, because one day can be far from it.
double yearsLostAsBefore(Lung lung) {
  final first = lung.days.first;
  final pm25 = mean(lung.finishedDays.take(_week).map((d) => d.pm25));
  final air = airDose(
    pm25,
    hoursOutside: first.hoursOutside,
    n95: first.n95,
    purifier: first.purifier,
  );
  return simulate(
    lungId: lung.id,
    startAge: lung.startAge,
    days: [DayInput(dose: lung.usualAtBirth + air)],
    infections: false,
  ).single.projectedYearsLost;
}

/// The milestones that are not among the [known] ones yet, oldest first, and
/// the most important first within a day.
///
/// [smokeFree] are the user's smoke-free days, also from before this [lung].
/// The air of the days before [airKnownBefore] is measured, and later it is
/// partly a forecast.
List<Milestone> newMilestones({
  required List<int> smokeFree,
  required Lung lung,
  required int airKnownBefore,
  required List<Milestone> known,
}) {
  final found = <Milestone>[];
  void add(MilestoneKind kind, int amount, int day) => found.add(
    Milestone(
      kind: kind,
      amount: amount,
      day: day,
      lungId: lung.id,
      lungName: lung.name,
    ),
  );
  int most(bool Function(Milestone) counts) =>
      known.where(counts).fold(0, (most, m) => max(most, m.amount));

  var bestRow = most((m) => m.kind == MilestoneKind.inARow);
  // So many in a row are at least as many in all, and need no second message.
  var bestInAll = most((m) => m.kind != MilestoneKind.wonBack);
  var inARow = 0;
  for (final (i, day) in smokeFree.indexed) {
    inARow = i > 0 && smokeFree[i - 1] == day - 1 ? inARow + 1 : 1;
    final inAll = i + 1;
    if (inARow > max(1, bestRow) && _worthTelling(inARow)) {
      add(MilestoneKind.inARow, inARow, day);
      bestRow = inARow;
      bestInAll = max(bestInAll, inARow);
    }
    if (inAll > bestInAll && _worthTelling(inAll)) {
      add(MilestoneKind.smokeFree, inAll, day);
      bestInAll = inAll;
    }
  }

  var wonBack = most(
    (m) => m.kind == MilestoneKind.wonBack && m.lungId == lung.id,
  );
  final Lung(:finishedDays, :states) = lung;
  late final before = yearsLostAsBefore(lung);
  for (var i = _week - 1; i < min(finishedDays.length, states.length); i++) {
    if (states[i].death != null) break;
    // A guess about the air must not become good news.
    final week = finishedDays.sublist(i + 1 - _week, i + 1);
    if (week.any((d) => d.airEstimated || d.paused)) continue;
    final day = finishedDays[i].day;
    final years = _wholeStep(
      before -
          states[i].projectedYearsLost -
          (day < airKnownBefore ? 0 : _forecastMargin),
    );
    if (years > wonBack) {
      add(MilestoneKind.wonBack, years, day);
      wonBack = years;
    }
  }
  return found..sort(_byDay);
}

int _byDay(Milestone a, Milestone b) => a.day != b.day
    ? a.day.compareTo(b.day)
    : a.kind != b.kind
    ? a.kind.index.compareTo(b.kind.index)
    // Air that arrives late can add a larger one to the same day.
    : b.amount.compareTo(a.amount);

/// Latest first, and the most important first within a day.
List<Milestone> latestFirst(List<Milestone> milestones) =>
    [...milestones]
      ..sort((a, b) => a.day == b.day ? _byDay(a, b) : _byDay(b, a));
