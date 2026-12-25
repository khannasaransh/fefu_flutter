import 'dart:math';

import 'package:lung_model/lung_model.dart';

import 'app_state.dart';
import 'usual_day.dart';

/// How many of the seven days have to be known. With fewer, the summary would
/// mostly tell what the app assumed.
const _enoughDays = 5;

/// Cigarette-equivalents a day below which nothing is said about a change. It
/// is about a month of the years lost, and less than one cigarette a week.
const _noticeable = 0.1;

/// Beside a much larger cause, a small one would only confuse. Smoking is
/// always named, so that bad air cannot hide it.
const _worthNaming = 0.2;

/// What can make one week differ from the one before.
enum WeekCause {
  smoking,

  /// How dirty it was outside, which is nobody's doing.
  air,

  /// How much of that got to the lung: an N95, a purifier, hours outside.
  shelter,

  /// The lung's first day was only a part and counted as a usual one, however
  /// much was smoked on the days after it (ADR-0033).
  firstDay,
}

enum WeekHelpKind { notSmoking, smokingLess, mask, purifier, cleanerAir }

/// The one thing that spared the lung the most in a week.
class WeekHelp {
  const WeekHelp(
    this.kind, {
    required this.saved,
    required this.days,
    this.instead = 0,
  });
  final WeekHelpKind kind;

  /// Cigarette-equivalents, over the whole week.
  final double saved;

  /// On how many days it helped.
  final int days;

  /// For smoking: the cigarettes a day that it is held against.
  final double instead;
}

/// Seven finished days of a lung, counted from its first day (ADR-0048).
class WeekSummary {
  WeekSummary._(
    this._all, {
    required this.number,
    required this.end,
    required this.usualAtBirth,
    required WeekSummary? last,
  }) : before = last != null && last.isKnown ? last : null;

  /// In days.
  static const length = 7;

  final List<ResolvedDay> _all;

  /// Without those on which the lung stood still, which say nothing about it.
  late final _days = [
    for (final d in _all)
      if (!d.paused) d,
  ];

  /// On how many days the lung stood still, for some of the day or all of it.
  int get pausedDays => _all.length - _days.length;

  /// 1 for the week the lung was born in.
  final int number;

  /// How the lung was when it was over.
  final LungState end;

  /// Cigarettes a day, as the user said when the lung was born.
  final double usualAtBirth;

  /// The week before, or null when there is none that is known well enough to
  /// compare with.
  final WeekSummary? before;

  int get from => _all.first.day;
  int get to => _all.last.day;

  /// The days for which the user said how much they smoked, and those with
  /// measured air.
  late final loggedDays = _days.where(_isLogged).length;
  late final airDays = _days.where((d) => !d.airEstimated).length;
  bool get hasLogs => loggedDays >= _enoughDays;
  bool get hasAir => airDays >= _enoughDays;

  /// Whether enough is known to say how it went.
  bool get isKnown => hasLogs && hasAir;

  /// Whether the lung was born in the middle of a day of it.
  bool get startsWithPart =>
      _all.first.steps < stepsPerDay && !_all.first.paused;

  /// At the end of it. It goes by these same seven days.
  double get yearsLost => end.projectedYearsLost;

  /// Cigarettes a day, on its whole days.
  late final smoked = mean([
    for (final d in _days)
      if (d.steps == stepsPerDay) d.cigarettes,
  ]);

  /// Whether it looks as if more was smoked than in the week [before], but only
  /// because days without an answer count as usual ones.
  late final onlyAssumedMore = () {
    final before = this.before;
    if (before == null || smoked <= before.smoked) return false;
    final known = [
      for (final d in _days)
        if (d.steps == stepsPerDay && _isLogged(d)) d.cigarettes,
    ];
    return known.length < livedDays &&
        known.isNotEmpty &&
        mean(known) < before.smoked + _noticeable;
  }();

  /// Whether some of [smoked] was assumed and not logged.
  late final guessed =
      startsWithPart || _days.any((d) => d.cigarettes > (d.logged ?? 0));

  /// Cigarette-equivalents a day from the air.
  late final air = mean(_days.map((d) => d.airDose));

  /// The mean outside, in µg/m³.
  late final pm25 = mean(_days.map((d) => d.pm25));

  /// How many days there is anything to say about.
  int get livedDays => _days.length;

  /// The one with the smallest dose, among those that are fully known.
  late final ResolvedDay? bestDay = () {
    final known = [
      for (final d in _days)
        if (d.steps == stepsPerDay && _isLogged(d) && !d.airEstimated) d,
    ];
    return known.isEmpty
        ? null
        : known.reduce((best, d) => d.dose < best.dose ? d : best);
  }();

  /// By how much the first day raised what the years lost go by.
  double get _firstDay => mean(_days.map((d) => d.wholeDay)) - smoked;

  /// How much of the outside air got to the lung.
  double get _let => pm25 == 0 ? 0 : air / pm25;

  /// By how many cigarette-equivalents a day each cause moved the dose since
  /// [before]. Together they are the whole difference, which is what moves the
  /// years lost.
  late final Map<WeekCause, double> _changes = () {
    final before = this.before!;
    final knowsBoth = pm25 > 0 && before.pm25 > 0;
    return {
      WeekCause.smoking: smoked - before.smoked,
      // Both of these can change at once, so each counts with the mean of the
      // other.
      WeekCause.air: knowsBoth
          ? (pm25 - before.pm25) * (_let + before._let) / 2
          : air - before.air,
      WeekCause.shelter: knowsBoth
          ? (_let - before._let) * (pm25 + before.pm25) / 2
          : 0.0,
      WeekCause.firstDay: _firstDay - before._firstDay,
    };
  }();

  /// What made the dose larger and what made it smaller since [before], the
  /// most important first.
  ({List<WeekCause> more, List<WeekCause> less}) get causes {
    if (before == null) return (more: const [], less: const []);
    final changes = _changes.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    final most = changes.first.value.abs();
    final named = [
      for (final e in changes)
        if (e.value.abs() >= _noticeable &&
            (e.key == WeekCause.smoking ||
                e.value.abs() >= most * _worthNaming))
          e,
    ];
    return (
      more: [
        for (final e in named)
          if (e.value > 0) e.key,
      ],
      less: [
        for (final e in named)
          if (e.value < 0) e.key,
      ],
    );
  }

  /// Null when nothing helped, or too little is known.
  late final WeekHelp? helped = () {
    if (!isKnown) return null;
    // The first week has only what the user said about before. So has someone
    // who did not smoke in the week before either.
    final instead = switch (before?.smoked) {
      final last? when last > 0 || smoked > 0 => last,
      null when number > 1 && smoked > 0 => 0.0,
      _ => usualAtBirth,
    };
    final helps = [
      WeekHelp(
        smoked == 0 ? WeekHelpKind.notSmoking : WeekHelpKind.smokingLess,
        days: _days.length,
        saved: _days.length * (instead - smoked),
        instead: instead,
      ),
      _keptOut(WeekHelpKind.mask, (d) => d.n95),
      _keptOut(WeekHelpKind.purifier, (d) => d.purifier),
      if (before != null)
        WeekHelp(
          WeekHelpKind.cleanerAir,
          days: _days.length,
          saved: _days.length * -_changes[WeekCause.air]!,
        ),
    ]..sort((a, b) => b.saved.compareTo(a.saved));
    return helps.first.saved >= _days.length * _noticeable ? helps.first : null;
  }();

  /// What the lung was spared on the days with an N95 or a purifier.
  WeekHelp _keptOut(WeekHelpKind kind, bool Function(ResolvedDay) used) {
    final covered = _days.where(used);
    double without(ResolvedDay d) => airDose(
      d.pm25,
      hoursOutside: d.hoursOutside,
      n95: d.n95 && kind != WeekHelpKind.mask,
      purifier: d.purifier && kind != WeekHelpKind.purifier,
    );
    return WeekHelp(
      kind,
      days: covered.length,
      saved: covered.fold(0, (sum, d) => sum + without(d) - d.airDose),
    );
  }
}

/// "Roughly 5 a day" about days away is no log. "None" is one, and someone who
/// does not smoke has nothing to log.
bool _isLogged(ResolvedDay d) => d.logged != null || d.cigarettes == 0;

/// Every week of the [lung] that is over, oldest first.
List<WeekSummary> weekSummaries(Lung lung) {
  final days = lung.finishedDays;
  final lived = min(days.length, lung.states.length);
  final weeks = <WeekSummary>[];
  for (var end = WeekSummary.length; end <= lived; end += WeekSummary.length) {
    weeks.add(
      WeekSummary._(
        days.sublist(end - WeekSummary.length, end),
        number: weeks.length + 1,
        end: lung.states[end - 1],
        usualAtBirth: lung.usualAtBirth,
        last: weeks.lastOrNull,
      ),
    );
  }
  return weeks;
}
