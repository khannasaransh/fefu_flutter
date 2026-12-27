import 'dart:math';

import 'package:lung_model/lung_model.dart';

import 'app_state.dart';
import 'steps.dart';
import 'triggers.dart';
import 'usual_day.dart';

/// Smaller changes than this many health points are not worth suggesting.
const _worthwhile = 1.0;

/// In µg/m³. What the WHO says a day should stay within. In cleaner air than
/// that, nobody is told to buy a purifier.
const _cleanAir = 15.0;

/// Weeks it takes to cut down to zero.
const cutDownWeeks = 4;

/// The most days from now that a stop day can be. Sooner goes better.
const longestWait = 14;

/// Sensible hours to be outside, and how long to look for clean air.
const _firstHour = 6, _lastHour = 22, _windowHours = 3;

enum PlanAction {
  quit,
  cutDown,
  mask,
  purifier;

  bool get isSmoking => this == quit || this == cutDown;

  /// The weekly step that asks for the same thing.
  StepKind? get step => switch (this) {
    mask => StepKind.mask,
    purifier => StepKind.purifier,
    quit || cutDown => null,
  };
}

/// Where the lung is heading. Infections are left out: they are a matter of
/// chance, so a forecast must not promise or threaten them.
class Forecast {
  const Forecast({required this.health, required this.yearsLost});

  /// From today to [planDays] later.
  final List<double> health;

  /// The years lost at the rate of each of those days.
  final List<double> yearsLost;
}

/// Something that would help, with what it does on its own.
class PlanOption {
  const PlanOption(
    this.action, {
    required this.healthGain,
    required this.yearsGain,
  });
  final PlanAction action;
  final double healthGain;
  final double yearsGain;
}

enum GoalKind {
  /// No cigarette at all.
  smokeFree,

  /// At most [FinalGoal.most] a day. Only a step on the way (ADR-0026).
  fewer,

  /// An N95 outside on every bad-air day.
  mask,

  /// A purifier at home.
  purifier,
}

/// Where the user wants to get to in the end (ADR-0036).
class FinalGoal {
  const FinalGoal(this.kind, {this.most = 0, this.from});

  /// Null for none, and for a kind that only a newer version knows.
  static FinalGoal? fromJson(Map<String, dynamic>? j) =>
      switch (GoalKind.values.asNameMap()[j?['kind']]) {
        null => null,
        final kind => FinalGoal(kind, most: j!['most'] as int),
      };

  final GoalKind kind;

  /// Cigarettes a day.
  final int most;

  /// The first day it should be so, or null when the weekly steps lead there
  /// without a day. It comes from the plan to stop, so it is not stored here.
  final int? from;

  Map<String, dynamic> toJson() => {'kind': kind.name, 'most': most};

  @override
  bool operator ==(Object other) =>
      other is FinalGoal &&
      other.kind == kind &&
      other.most == most &&
      other.from == from;

  @override
  int get hashCode => Object.hash(kind, most, from);

  @override
  String toString() => '${kind.name} $most from $from';
}

enum PlanStepState { open, done, missed }

/// What the user has committed to.
class PlanChoices {
  const PlanChoices({
    this.goal,
    this.startDay = 0,
    this.from = 0,
    this.also = const {},
    this.aim,
  });

  /// [PlanAction.quit], [PlanAction.cutDown] or null.
  final PlanAction? goal;

  /// Can be in the future, for a stop day picked ahead.
  final int startDay;

  /// Cigarettes a day before the plan.
  final int from;

  /// [PlanAction.mask] and [PlanAction.purifier], when chosen.
  final Set<PlanAction> also;

  /// A final goal without a day for it. Never together with a [goal].
  final FinalGoal? aim;

  FinalGoal? get finalGoal => switch (goal) {
    null => aim,
    PlanAction.cutDown => FinalGoal(
      GoalKind.smokeFree,
      from: startDay + 7 * cutDownWeeks,
    ),
    _ => FinalGoal(GoalKind.smokeFree, from: startDay),
  };

  bool hasBegun(int day) => goal != null && day >= startDay;

  /// The most cigarettes for a day, or null without a smoking goal by then.
  int? limitOn(int day) {
    if (!hasBegun(day)) return null;
    final week = (day - startDay) ~/ 7;
    if (goal == PlanAction.quit || week >= cutDownWeeks) return 0;
    final share = (cutDownWeeks - week) / (cutDownWeeks + 1);
    return min((from * share).round(), from - 1);
  }
}

/// A plan made for one lung, from its owner's habits and air (ADR-0026).
class LungPlan {
  const LungPlan({
    required this.smoked,
    required this.air,
    required this.asNow,
    required this.options,
    required this.choices,
    required this.today,
    required this.week,
    required this.airIsFine,
    this.goalReached = false,
    this.stopDay,
    this.withPlan,
    this.mayBeTooHopeful = false,
    this.before,
    this.limitToday,
    this.keptDays = 0,
    this.loggedDays = 0,
    this.cleanestHour,
  });

  final PlanChoices choices;
  PlanAction? get goal => choices.goal;
  FinalGoal? get finalGoal => choices.finalGoal;

  /// The last 7 finished days were all as the final goal wants them, and today
  /// is not over the limit. An N95 needs at least one bad-air day among them,
  /// and a purifier only has to be there.
  final bool goalReached;

  /// Something was agreed for every day, beside or instead of weekly steps.
  /// What it changes is then left out of [asNow].
  bool get isUnderWay => goal != null || choices.also.isNotEmpty;

  /// The day picked to stop, while it is still to come.
  final int? stopDay;

  /// The one small step of this week (ADR-0034).
  final WeekPlan week;

  /// Nothing against the air is in the plan, or would make a real difference.
  final bool airIsFine;

  /// What the user agreed to do today.
  final List<({PlanAction action, PlanStepState state})> today;

  /// The next [planDays] days if the plan is kept and every weekly step is met,
  /// from the running one or the suggested one on. Null when there is nothing
  /// to do.
  final Forecast? withPlan;

  /// [withPlan] has days with fewer cigarettes, but not none. People often
  /// smoke those harder, and the lung counts them all the same (ADR-0026).
  final bool mayBeTooHopeful;

  /// What [withPlan] led to a week ago, or on the birth day of a younger lung.
  /// Null on that day.
  final ({int day, double yearsLost})? before;

  /// The most cigarettes for today, or null without a smoking goal.
  final int? limitToday;

  /// Of the [loggedDays] that are over since the smoking goal began, those
  /// within the limit.
  final int keptDays;
  final int loggedDays;

  /// When the cleanest few daytime hours still to come begin, or null if the
  /// air stays about the same.
  final int? cleanestHour;

  /// Usual cigarettes a day before the plan, and cigarette-equivalents from
  /// the air.
  final double smoked;
  final double air;

  /// The next [planDays] days if nothing changes.
  final Forecast asNow;

  /// What would help, the most useful first.
  final List<PlanOption> options;
}

LungPlan makePlan({
  required Lung lung,
  required Habits habits,
  PlanChoices choices = const PlanChoices(),
  StepLog? steps,
  TriggerLog triggers = const TriggerLog(),
  Map<int, double> airToCome = const {},
  ({int day, double yearsLost})? before,
}) {
  final usual = UsualDay.of(lung);
  final smoked = choices.goal != null
      ? choices.from.toDouble()
      : usual.cigarettes ?? habits.baseline;

  // What came with the plan does not count as "nothing changes".
  final hadPurifier =
      usual.purifier && !choices.also.contains(PlanAction.purifier);
  final masked = choices.also.contains(PlanAction.mask) ? 0.0 : usual.masked;
  double airWith({bool mask = false, bool purifier = false}) =>
      usual.airDoseWith(
        masked: mask ? 1 : masked,
        purifier: purifier || hadPurifier,
      );

  Forecast forecast(double Function(int daysAhead) dose) {
    final states = simulate(
      lungId: lung.id,
      startAge: lung.startAge,
      days: [
        for (final d in lung.days) d.input,
        for (var i = 1; i <= planDays; i++) DayInput(dose: dose(i)),
      ],
      infections: false,
    );
    final ahead = states.skip(lung.days.length - 1);
    return Forecast(
      health: [
        for (final s in ahead) max(0, 100 - s.scarring - s.reversible),
        // The lung would not live to see the rest.
        for (var i = ahead.length; i <= planDays; i++) 0,
      ],
      yearsLost: [
        for (final s in ahead) s.projectedYearsLost,
        for (var i = ahead.length; i <= planDays; i++)
          states.last.projectedYearsLost,
      ],
    );
  }

  final air = airWith();
  final asNow = forecast((_) => smoked + air);

  PlanOption option(PlanAction action, double Function(int) dose) {
    final f = forecast(dose);
    return PlanOption(
      action,
      healthGain: f.health.last - asNow.health.last,
      yearsGain: asNow.yearsLost.last - f.yearsLost.last,
    );
  }

  final options = [
    if (smoked > 0) ...[
      option(PlanAction.quit, (_) => air),
      option(PlanAction.cutDown, (i) {
        final schedule = PlanChoices(
          goal: PlanAction.cutDown,
          from: max(1, smoked.round()),
        );
        return schedule.limitOn(i)! + air;
      }),
    ],
    option(PlanAction.mask, (_) => smoked + airWith(mask: true)),
    if (!hadPurifier &&
        (usual.pm25 > _cleanAir ||
            choices.also.contains(PlanAction.purifier) ||
            choices.aim?.kind == GoalKind.purifier))
      option(PlanAction.purifier, (_) => smoked + airWith(purifier: true)),
  ]..sort((a, b) => b.yearsGain.compareTo(a.yearsGain));

  // Against no mask at all, or wearing one would end the reason for it.
  final bare = usual.airDoseWith(masked: 0, purifier: hadPurifier);
  final maskGain =
      options.firstWhere((o) => o.action == PlanAction.mask).healthGain +
      (masked == 0 || choices.also.contains(PlanAction.mask)
          ? 0
          : asNow.health.last - forecast((_) => smoked + bare).health.last);
  final purifierGain =
      options
          .where((o) => o.action == PlanAction.purifier)
          .firstOrNull
          ?.healthGain ??
      0;
  final helpful = [
    if (maskGain >= _worthwhile && !choices.also.contains(PlanAction.mask))
      (kind: StepKind.mask, saves: bare - airWith(mask: true)),
    if (purifierGain >= _worthwhile &&
        !habits.purifier &&
        !choices.also.contains(PlanAction.purifier))
      (kind: StepKind.purifier, saves: air - airWith(purifier: true)),
  ];
  // The easiest first, unless the final goal is the other one.
  final protection = choices.aim?.kind == GoalKind.purifier
      ? helpful.reversed.toList()
      : helpful;

  final today = lung.today;
  final mask = choices.also.contains(PlanAction.mask);
  final purifier = choices.also.contains(PlanAction.purifier);
  final limit = choices.limitOn(today.day);
  final logged = today.logged;
  final kept = [
    // Today can still go over it.
    for (final d in lung.finishedDays)
      if (choices.hasBegun(d.day))
        if (d.logged case final n?) n <= choices.limitOn(d.day)!,
  ];

  final worthwhile = [
    for (final o in options)
      if (o.healthGain >= _worthwhile ||
          smoked > 0 && o.action.isSmoking ||
          choices.also.contains(o.action))
        o,
  ];

  final week = planWeek(
    lung: lung,
    habits: habits,
    log: steps ?? StepLog(),
    triggers: triggers,
    stoppedOn: limit != null ? choices.startDay : null,
    hasGoal: choices.goal != null,
    air: protection,
  );
  final recent = week.recent;

  // One beside a goal that has begun is an extra, until it is taken.
  final step = week.running?.step ?? (limit == null ? week.next : null);
  final since = week.running?.startDay ?? today.day;
  WeekStep stepOn(int day) => week.stepAfter(step!, (day - since) ~/ 7);

  /// On average, with the other days of the week as they are now.
  double smokedWith(WeekStep step) => switch (step.kind) {
    StepKind.limit => smoked - step.days / 7 * max(0, smoked - step.target),
    StepKind.smokeFree => (1 - step.days / 7) * recent.onSmokingDays,
    StepKind.without => max(0, smoked - step.days / 7),
    // Later is not fewer, as far as anyone knows.
    StepKind.laterStart || StepKind.mask || StepKind.purifier => smoked,
  };

  /// What one step has brought stays, also when the next is of another kind.
  double smokedOn(int day) {
    if (choices.limitOn(day) case final limit?) return limit.toDouble();
    if (step == null) return smoked;
    return [
      smoked,
      for (var d = day; d >= since; d -= 7) smokedWith(stepOn(d)),
    ].reduce(min);
  }

  final lately = lastWeek(lung.finishedDays);
  final measured = [
    for (final d in lately.isEmpty ? [today] : lately)
      if (!d.airEstimated) d,
  ];
  final bad = measured.isEmpty
      ? 0.0
      : measured.where(hadBadAir).length / measured.length;
  double airOn(int day) {
    final now = step == null ? null : stepOn(day);
    return usual.airDoseWith(
      masked: mask
          ? 1
          : now?.kind == StepKind.mask
          ? max(masked, min(bad, now!.days / 7))
          : masked,
      purifier: purifier || hadPurifier || now?.kind == StepKind.purifier,
    );
  }

  /// Null when the day does not tell. Nobody asks someone who does not smoke.
  int? smokedIn(ResolvedDay d) => d.logged ?? (habits.smokes ? null : 0);
  final goalReached = switch (choices.finalGoal) {
    null => false,
    FinalGoal(kind: GoalKind.smokeFree || GoalKind.fewer, :final most) =>
      lately.length == 7 &&
          lately.every((d) => (smokedIn(d) ?? most + 1) <= most) &&
          // One too many today counts at once.
          (logged ?? 0) <= most,
    FinalGoal(kind: GoalKind.mask) =>
      lately.length == 7 &&
          lately.any(hadBadAir) &&
          lately.every((d) => d.n95 || !hadBadAir(d)),
    FinalGoal(kind: GoalKind.purifier) => habits.purifier,
  };

  final daysAhead = [for (var i = 1; i <= planDays; i++) today.day + i];

  return LungPlan(
    choices: choices,
    airIsFine:
        usual.pm25 > 0 &&
        choices.also.isEmpty &&
        protection.isEmpty &&
        worthwhile.every((o) => o.action.isSmoking),
    stopDay: choices.goal != null && limit == null ? choices.startDay : null,
    week: week,
    goalReached: goalReached,
    today: [
      if (limit != null)
        (
          action: choices.goal!,
          state: logged == null
              ? PlanStepState.open
              : logged > limit
              ? PlanStepState.missed
              : logged == 0
              ? PlanStepState.done
              : PlanStepState.open,
        ),
      if (mask)
        (
          action: PlanAction.mask,
          state: today.n95 ? PlanStepState.done : PlanStepState.open,
        ),
      if (purifier)
        (
          action: PlanAction.purifier,
          state: habits.purifier ? PlanStepState.done : PlanStepState.open,
        ),
    ],
    withPlan: step == null && choices.goal == null && choices.also.isEmpty
        ? null
        : forecast((i) => smokedOn(today.day + i) + airOn(today.day + i)),
    mayBeTooHopeful: daysAhead
        .map(smokedOn)
        .any((n) => n > 0 && smoked - n > 1e-6),
    before: before,
    limitToday: limit,
    keptDays: kept.where((k) => k).length,
    loggedDays: kept.length,
    cleanestHour: _cleanestHour(airToCome),
    smoked: smoked,
    air: air,
    asNow: asNow,
    options: worthwhile,
  );
}

/// [air] holds PM2.5 by hour of the day, for the hours still to come.
int? _cleanestHour(Map<int, double> air) {
  final day = [
    for (var h = _firstHour; h < _lastHour; h++)
      if (air[h] case final pm?) (hour: h, pm: pm),
  ];
  if (day.length <= _windowHours) return null;
  final usual = day.fold(0.0, (sum, h) => sum + h.pm) / day.length;
  int? best;
  // Only worth moving a walk for if it is a good deal cleaner.
  var least = usual * 0.8;
  for (var i = 0; i + _windowHours <= day.length; i++) {
    final window = day.sublist(i, i + _windowHours);
    final pm = window.fold(0.0, (sum, h) => sum + h.pm) / _windowHours;
    if (pm < least) (best, least) = (window.first.hour, pm);
  }
  return best;
}
