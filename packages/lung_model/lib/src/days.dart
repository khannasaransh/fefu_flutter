import 'dart:math';

import 'simulation.dart';

/// Calendar days are whole numbers (days since 1970-01-01), so they never shift
/// with time zones or daylight saving.
int dayOf(DateTime local) =>
    DateTime.utc(local.year, local.month, local.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// Sim days already over at this time of day, 0 to 9.
int _stepsPassed(DateTime local) =>
    (local.hour * 60 + local.minute) * stepsPerDay ~/ (24 * 60);

/// Local midnight at the start of [day]. The reverse of [dayOf].
DateTime dayStart(int day) {
  final d = DateTime.fromMillisecondsSinceEpoch(
    day * Duration.millisecondsPerDay,
    isUtc: true,
  );
  return DateTime(d.year, d.month, d.day);
}

/// Something the user did, on a calendar day of their own time zone.
sealed class LungEvent {
  const LungEvent(this.at, this.day);
  final DateTime at;
  final int day;
}

/// One cigarette.
class Smoked extends LungEvent {
  const Smoked(super.at, super.day);
}

/// The day's total so far. Zero is the smoke-free confirmation; null means
/// nothing is logged after all. Undoing a tap is a new total, so no record is
/// ever edited.
class SmokeTotal extends LungEvent {
  const SmokeTotal(super.at, super.day, this.count);
  final int? count;
}

/// The answer to "roughly how many a day while you were away?".
class CatchUp extends LungEvent {
  const CatchUp(
    super.at,
    super.day, {
    required this.from,
    required this.to,
    required this.perDay,
  });
  final int from;
  final int to;
  final double perDay;
}

/// Whether an N95 was worn outside on this day. The latest answer counts.
class N95Worn extends LungEvent {
  const N95Worn(super.at, super.day, this.worn);
  final bool worn;
}

/// New habits, from this day onward. Null means unchanged.
class HabitsChanged extends LungEvent {
  const HabitsChanged(
    super.at,
    super.day, {
    this.baseline,
    this.hoursOutside,
    this.purifier,
  });
  final double? baseline;
  final double? hoursOutside;
  final bool? purifier;
}

/// A time in which the lung stood still. Null while it still does.
typedef Pause = ({DateTime from, DateTime? to});

class ResolvedDay {
  const ResolvedDay({
    required this.day,
    required this.logged,
    required this.answered,
    required this.smokedAt,
    required this.cigarettes,
    required this.wholeDay,
    required this.pm25,
    required this.airDose,
    required this.airEstimated,
    required this.n95,
    required this.hoursOutside,
    required this.purifier,
    required this.steps,
    this.paused = false,
  });
  final int day;

  /// What the user reported, or null when they reported nothing.
  final int? logged;

  /// Whether the user said how much they smoked, on the day itself or later,
  /// when asked about days away.
  final bool answered;

  /// When each of them was smoked, or null when nothing is logged or the time
  /// of any of them is not known.
  final List<DateTime>? smokedAt;
  final double cigarettes;

  /// The same as [cigarettes], except on a birth day that is only a part. That
  /// one counts as a usual day, or as what was smoked if that is more.
  final double wholeDay;

  /// The day's mean, in µg/m³.
  final double pm25;
  final double airDose;

  /// Nothing was measured for this day, so an earlier value stands in.
  final bool airEstimated;

  /// Nothing was ever measured, so there is no earlier value either.
  bool get hasNoAir => airEstimated && pm25 == 0;
  final bool n95;
  final double hoursOutside;
  final bool purifier;
  final int steps;

  /// Whether the lung stood still for some or all of this day. Such a day says
  /// little about it, although what the user logged is still here.
  final bool paused;

  double get dose => cigarettes + airDose;
  DayInput get input =>
      DayInput(dose: dose, steps: steps, wholeDay: wholeDay + airDose);
}

/// Cigarette-equivalents breathed in over a day with this mean PM2.5.
double airDose(
  double pm25, {
  required double hoursOutside,
  required bool n95,
  required bool purifier,
}) {
  final outside = hoursOutside / 24;
  final exposure =
      outside * (n95 ? 0.4 : 1) + (1 - outside) * 0.5 * (purifier ? 0.5 : 1);
  // 0.5625 is the exposure of someone 3 hours outside with no protection, who
  // by definition takes in exactly PM2.5 / 22.
  return pm25 / 22 * exposure / 0.5625;
}

/// Turns events and daily mean PM2.5 into one entry per day, from the lung's
/// birth to [now]. The last entry is today and is provisional.
///
/// In [pauses] no sim time passes, so nothing that was smoked or breathed then
/// reaches the lung.
List<ResolvedDay> resolveDays({
  required DateTime bornAt,
  required DateTime now,
  required Iterable<LungEvent> events,
  required Map<int, double> pm25ByDay,
  List<Pause> pauses = const [],
}) {
  final birthDay = dayOf(bornAt), today = dayOf(now);
  final byDay = <int, List<LungEvent>>{};
  final catchUps = <CatchUp>[];
  var baseline = 0.0, hoursOutside = 3.0, purifier = false;

  void adopt(HabitsChanged h) {
    baseline = h.baseline ?? baseline;
    hoursOutside = h.hoursOutside ?? hoursOutside;
    purifier = h.purifier ?? purifier;
  }

  for (final e in events.toList()..sort((a, b) => a.at.compareTo(b.at))) {
    if (e is CatchUp) {
      catchUps.add(e);
    } else if (e is HabitsChanged && e.day < birthDay) {
      adopt(e);
    } else {
      (byDay[e.day] ??= []).add(e);
    }
  }
  var pm25 = 0.0;
  for (final day in pm25ByDay.keys.toList()..sort()) {
    if (day < birthDay) pm25 = pm25ByDay[day]!;
  }

  final result = <ResolvedDay>[];
  for (var day = birthDay; day <= today; day++) {
    int? logged;
    List<DateTime>? smokedAt = [];
    var n95 = false;
    for (final e in byDay[day] ?? const <LungEvent>[]) {
      switch (e) {
        case Smoked():
          logged = (logged ?? 0) + 1;
          smokedAt?.add(e.at);
        case SmokeTotal(:final count):
          logged = count;
          final known = smokedAt?.length ?? 0;
          // A lower total takes back the last taps. A higher one adds some
          // that nobody saw the time of.
          smokedAt = (count ?? 0) <= known
              ? [...?smokedAt?.take(count ?? 0)]
              : null;
        case N95Worn():
          n95 = e.worn;
        case HabitsChanged():
          adopt(e);
        case CatchUp():
          break; // Handled below, for the days it covers.
      }
    }
    double? caughtUp;
    for (final c in catchUps) {
      if (day >= c.from && day <= c.to) caughtUp = c.perDay;
    }
    final start = day == birthDay ? _stepsPassed(bornAt) : 0;
    final end = day == today ? _stepsPassed(now) : stepsPerDay;

    /// Sim days of this [day] that are over at [at], from [start] to [end].
    int stepsAt(DateTime at) => switch (dayOf(at)) {
      final d when d < day => start,
      final d when d > day => end,
      _ => _stepsPassed(at).clamp(start, max(start, end)),
    };
    final still = pauses.fold(
      0,
      (sum, p) => sum + stepsAt(p.to ?? now) - stepsAt(p.from),
    );
    final assumed = baseline * end / stepsPerDay;
    final cigarettes = logged?.toDouble() ?? caughtUp ?? assumed;
    final isPart = day == birthDay && (start > 0 || day == today);
    final measured = pm25ByDay[day];
    pm25 = measured ?? pm25;
    result.add(
      ResolvedDay(
        day: day,
        logged: logged,
        answered: logged != null || caughtUp != null,
        smokedAt: logged == null ? null : smokedAt,
        cigarettes: cigarettes,
        wholeDay: isPart ? max(cigarettes, caughtUp ?? baseline) : cigarettes,
        pm25: pm25,
        airDose: airDose(
          pm25,
          hoursOutside: hoursOutside,
          n95: n95,
          purifier: purifier,
        ),
        airEstimated: measured == null,
        n95: n95,
        hoursOutside: hoursOutside,
        purifier: purifier,
        steps: max(0, end - start - max(0, still)),
        paused: pauses.any(
          (p) => dayOf(p.from) <= day && dayOf(p.to ?? now) >= day,
        ),
      ),
    );
  }
  return result;
}
