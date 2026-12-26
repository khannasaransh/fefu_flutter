import 'dart:math';

import 'app_state.dart';
import 'milestones.dart';
import 'usual_day.dart';

/// How the lung was doing at the end of a day.
typedef Standing = ({
  double yearsLost,

  /// Cigarettes a day, over the same days that the years lost go by.
  double smoked,

  /// Some of these days count as usual, for want of anything better.
  bool guessed,
});

/// Fewer years lost than before, to share with others (ADR-0047).
class Progress {
  const Progress({required this.days, required this.before, required this.now});

  /// How far back [before] is, or null for the lung's first day.
  final int? days;
  final Standing before;
  final Standing now;
}

/// Good news must not come from a few days: the years lost go by a week.
const _week = 7;

/// The least that is progress, in years. Less can be the weather, or a forecast
/// that was wrong.
const _leastGain = 0.25;

/// Below what the app shows of a number of cigarettes.
const _sameSmoked = 0.05;

/// The finished days that the years lost on day [i] of the [lung] go by.
List<int> _weekUntil(Lung lung, int i) {
  final last = min(i, lung.days.length - 2);
  return [for (var d = max(0, last - _week + 1); d <= last; d++) d];
}

Standing _standing(Lung lung, int i) {
  final week = [for (final d in _weekUntil(lung, i)) lung.days[d]];
  return (
    yearsLost: lung.states[i].projectedYearsLost,
    smoked: mean(week.map((d) => d.wholeDay)),
    // Also for a first day that was only a part, whatever was logged on it.
    guessed: week.any(
      (d) => d.wholeDay > (d.logged ?? 0) || !(d.answered || d.smokeFree),
    ),
  );
}

/// How the [lung] was doing at the end of [day], or null if that is not one of
/// its finished days.
Standing? standingOn(Lung lung, int day) {
  final i = day - lung.days.first.day;
  final finished = min(lung.days.length - 1, lung.states.length);
  return i < 0 || i >= finished ? null : _standing(lung, i);
}

/// Whether someone smoked more [now]. That is never something to share.
bool smokesMore({required double before, required double now}) =>
    now > before + _sameSmoked;

bool _beatsUsual(Lung lung, Standing now) =>
    !smokesMore(before: lung.usualAtBirth, now: now.smoked) &&
    yearsLostAsBefore(lung) - now.yearsLost >= _leastGain;

/// The progress of the [lung] since its first day, in a month and in a week.
/// Only what is progress: clearly fewer years lost, without more cigarettes, and
/// not because the air is a guess.
///
/// The first day can be far worse than a usual one. So since then it also has to
/// be better than if the user had gone on as before (ADR-0038).
List<Progress> progressOf(Lung lung) {
  final today = lung.days.length - 1;
  if (today < _week || lung.states.length <= today) return const [];
  bool knowsAir(int i) => _weekUntil(
    lung,
    i,
  ).every((d) => !lung.days[d].airEstimated && !lung.days[d].paused);
  final now = _standing(lung, today);
  return [
    for (final days in const [null, 30, _week])
      // The day before the first of the last [days].
      if (days == null ? 0 : today - 1 - days case final i
          when i > 0 || days == null)
        if (_standing(lung, i) case final before
            when before.yearsLost - now.yearsLost >= _leastGain &&
                !smokesMore(before: before.smoked, now: now.smoked) &&
                (days != null || _beatsUsual(lung, now)) &&
                knowsAir(i) &&
                knowsAir(today))
          Progress(days: days, before: before, now: now),
  ];
}
