import 'dart:math';

import 'package:lung_model/lung_model.dart';

import 'app_state.dart';
import 'triggers.dart';
import 'usual_day.dart';

const _week = 7;

/// A step asks for most days, not all, so that one bad day does not end it.
const _mostDays = 5;

/// Below this health, what helps the lung most comes before what is easiest.
const _poorHealth = 60;

/// How long to wait before asking about a stop day again.
const _askAgainAfter = 28;

/// Cigarettes before this hour belong to the evening before.
const _morning = 4 * 60;

/// How many bad-air days the first mask step asks for.
const _firstMaskDays = 3;

/// On how many of the last 7 days a trigger has to come up for a step about it.
const _fewestDays = 3;

/// The latest hour a first cigarette is asked to wait for.
const _latestStart = 21 * 60;

enum StepKind {
  /// At most [WeekStep.target] cigarettes in a day.
  limit,

  /// No cigarette before [WeekStep.target], in minutes after midnight.
  laterStart,

  /// No cigarette at all.
  smokeFree,

  /// Once a day without one where [WeekStep.trigger] usually sets it off. Only
  /// the user can see that, so they tick it.
  without,

  /// An N95 outside, on days with bad air.
  mask,

  /// A purifier at home. Done as soon as there is one.
  purifier;

  bool get isSmoking => this != mask && this != purifier;

  /// Whether a day is kept as soon as it is done. The others can still go wrong
  /// until midnight.
  bool get countsAtOnce => !isSmoking || this == without;
}

/// Above this daily mean, in µg/m³, a mask is asked for. The same for everyone,
/// whatever index they see (ADR-0034).
const _badAir = 35.4;

bool isBadAir(double pm25) => pm25 > _badAir;

/// A day without data does not count as one.
bool hadBadAir(ResolvedDay day) => !day.airEstimated && isBadAir(day.pm25);

/// Something small to do on [days] days of one week (ADR-0034).
class WeekStep {
  const WeekStep(this.kind, {required this.days, this.target = 0, this.trigger})
    : assert((kind == StepKind.without) == (trigger != null));

  /// Null for none, and for one that only a newer version knows.
  static WeekStep? fromJson(Map<String, dynamic> j) {
    final kind = StepKind.values.asNameMap()[j['step']];
    final trigger = Trigger.values.asNameMap()[j['trigger']];
    final canBe = kind == StepKind.without
        ? trigger?.canDoWithout ?? false
        : trigger == null;
    if (kind == null || !canBe) {
      return null;
    }
    return WeekStep(
      kind,
      days: j['days'] as int,
      target: j['target'] as int,
      trigger: trigger,
    );
  }

  final StepKind kind;
  final int days;
  final int target;

  /// For [StepKind.without] only.
  final Trigger? trigger;

  Map<String, dynamic> toJson() => {
    'step': kind.name,
    'days': days,
    'target': target,
    'trigger': ?trigger?.name,
  };

  @override
  bool operator ==(Object other) =>
      other is WeekStep &&
      other.kind == kind &&
      other.days == days &&
      other.target == target &&
      other.trigger == trigger;

  @override
  int get hashCode => Object.hash(kind, days, target, trigger);

  @override
  String toString() => '${kind.name} ${trigger?.name ?? target} on $days days';
}

enum StepMark {
  kept,
  missed,

  /// Over without a log, or without the times the step needs.
  unknown,
  today,
  toCome,

  /// Over without a need for the step: the air was not bad, nobody knows, or
  /// the step had ended.
  notNeeded,
}

enum StepResult { met, missed, notNeeded }

/// A step and how its week is going, or went.
class StepRun {
  const StepRun(
    this.step, {
    required this.startDay,
    required this.marks,
    required this.isOver,
  });
  final WeekStep step;
  final int startDay;

  /// One for each day of the week.
  final List<StepMark> marks;

  /// Null for a day outside its week, as after a flight west.
  StepMark? markOn(int day) =>
      day < startDay || day >= endDay ? null : marks[day - startDay];

  int get kept => marks.where((m) => m == StepMark.kept).length;

  /// Without that many bad-air days, a mask was needed only on those there were.
  int get needed => isOver && step.kind == StepKind.mask
      ? min(step.days, marks.where((m) => m != StepMark.notNeeded).length)
      : step.days;
  bool get isMet => needed > 0 && kept >= needed;
  final bool isOver;

  /// The first day after its week.
  int get endDay => startDay + marks.length;

  /// Null while it can still go either way.
  StepResult? get result => isMet
      ? StepResult.met
      : !isOver
      ? null
      : needed == 0
      ? StepResult.notNeeded
      : StepResult.missed;
}

/// How someone has been smoking in the last finished days.
class RecentSmoking {
  const RecentSmoking({
    required this.upTo,
    required this.onSmokingDays,
    required this.freeDays,
    required this.firstAt,
    required this.days,
  });

  factory RecentSmoking.of(Lung lung, Habits habits) {
    // The rest of the day after the birth says nothing about a whole day.
    final week = lastWeek([
      for (final d in lung.finishedDays)
        if (d.steps == stepsPerDay) d,
    ]);
    if (week.isEmpty) {
      return RecentSmoking(
        upTo: habits.baseline.round(),
        onSmokingDays: habits.baseline,
        freeDays: 0,
        firstAt: null,
        days: 0,
      );
    }
    final counts = [for (final d in week) d.cigarettes]..sort();
    final smoked = counts.where((n) => n > 0);
    final timed = [
      for (final d in week)
        if (d.cigarettes > 0) d.smokedAt,
    ];
    final firsts = [for (final times in timed.nonNulls) ?_firstOf(times)]
      ..sort();
    return RecentSmoking(
      upTo: counts[(counts.length * _mostDays / _week).ceil() - 1].round(),
      onSmokingDays: smoked.isEmpty ? 0 : mean(smoked),
      // Days after a long absence, and those of someone whose usual amount is
      // none, are free ones without a log.
      freeDays: week.where((d) => d.cigarettes == 0).length,
      firstAt: timed.contains(null) || firsts.length < 3
          ? null
          : firsts[firsts.length ~/ 2],
      days: week.length,
    );
  }

  /// At most this many on 5 of 7 days.
  final int upTo;

  /// On average, leaving out the days without any.
  final double onSmokingDays;
  final int freeDays;

  /// When the first one of a day usually is, in minutes after midnight. Null
  /// for someone who does not log each one as they smoke it.
  final int? firstAt;

  /// A whole week without a cigarette. What counts now is staying there.
  bool get isSmokeFree => freeDays == _week;

  /// How many days this is taken from. None yet for a new lung, whose owner
  /// has only said how many it usually is.
  final int days;
}

int _minutes(DateTime t) => t.hour * 60 + t.minute;

/// The first cigarette of the day, in minutes after midnight.
int? _firstOf(List<DateTime> times) =>
    times.map(_minutes).where((m) => m >= _morning).fold(null, _earlier);

int _earlier(int? a, int b) => a == null ? b : min(a, b);

/// A tenth, and always at least one.
int _cut(int cigarettes) => max(1, (cigarettes / 10).round());

/// A step, and how many cigarettes or as much bad air it saves in its week.
typedef _Saving = ({WeekStep step, double saves});

WeekStep _smokeFree(int days) =>
    WeekStep(StepKind.smokeFree, days: min(_week, days));

/// A tenth below what they smoke on most days.
WeekStep _fewer(RecentSmoking recent) => WeekStep(
  StepKind.limit,
  days: _mostDays,
  target: max(1, recent.upTo - _cut(recent.upTo)),
);

/// After doing without at one moment it is about all of them.
WeekStep _beyondOneMoment(RecentSmoking recent) =>
    recent.upTo > 1 ? _fewer(recent) : _smokeFree(recent.freeDays + 1);

/// One notch more, or null when there is nothing beyond it.
WeekStep? _harder(WeekStep step, RecentSmoking recent) {
  final WeekStep(:kind, :days, :target) = step;
  WeekStep on(int days) =>
      WeekStep(kind, days: days, target: target, trigger: step.trigger);
  WeekStep? tighter(int target, {required bool possible}) => possible
      ? WeekStep(kind, days: days, target: target)
      // Beyond the last limit and the latest hour there are whole days.
      : _smokeFree(recent.freeDays + 1);
  return switch (kind) {
    StepKind.smokeFree || StepKind.mask => days < _week ? on(days + 1) : null,
    StepKind.without => days < _week ? on(days + 1) : _beyondOneMoment(recent),
    StepKind.purifier => null,
    _ when days < _mostDays => on(days + 1),
    StepKind.limit => tighter(target - _cut(target), possible: target > 1),
    StepKind.laterStart => tighter(
      target + 30,
      possible: target < _latestStart,
    ),
  };
}

/// One notch less, or null when there is nothing below it.
WeekStep? _easier(WeekStep step, RecentSmoking recent) {
  final WeekStep(:kind, :days, :target) = step;
  final fewer = days > 1
      ? WeekStep(kind, days: days - 1, target: target, trigger: step.trigger)
      : null;
  // What they do anyway asks for nothing, so then it takes fewer days.
  WeekStep? looser(int target, {required bool asksMore}) =>
      asksMore ? WeekStep(kind, days: days, target: target) : fewer;
  return switch (kind) {
    StepKind.limit => looser(
      target + _cut(target),
      asksMore: target + _cut(target) < recent.upTo,
    ),
    StepKind.laterStart => looser(
      target - 30,
      asksMore: target - 30 > (recent.firstAt ?? target),
    ),
    StepKind.smokeFree when fewer == null && recent.upTo > 0 => _fewer(recent),
    StepKind.smokeFree ||
    StepKind.without ||
    StepKind.mask ||
    StepKind.purifier => fewer,
  };
}

/// After a step that was met: a notch more, or further if the days went better
/// than that.
WeekStep _grow(WeekStep met, RecentSmoking recent, List<WeekStep> suggested) {
  final next = _harder(met, recent) ?? met;
  final fresh = suggested.where((s) => s.kind == next.kind).firstOrNull;
  // It asks for more days first, and for more on each of them later.
  if (fresh == null || next.target == met.target && next.target != 0) {
    return next;
  }
  return WeekStep(
    next.kind,
    days: max(next.days, fresh.days),
    target: next.kind == StepKind.limit
        ? min(next.target, fresh.target)
        : max(next.target, fresh.target),
  );
}

/// The steps that suit [recent], the first one first. The same days always give
/// the same steps.
List<_Saving> _smokingSteps(RecentSmoking recent, TriggerLog triggers) {
  if (recent.isSmokeFree) return [(step: _smokeFree(_week), saves: 0)];
  final most = recent.upTo - _cut(recent.upTo);
  final wait = switch (recent.firstAt) {
    null => null,
    final first => ((first + 15) / 30).ceil() * 30,
  };
  final _Saving? later = wait == null || wait > _latestStart
      ? null
      : (
          step: WeekStep(StepKind.laterStart, days: _mostDays, target: wait),
          saves: 0,
        );
  // For the most common trigger that a step can be made for.
  final fitting = [
    for (final trigger in triggers.common)
      ?switch (trigger) {
        // A later first one is just that, and needs no tick.
        Trigger.waking => later,
        _ when !trigger.canDoWithout => null,
        _ => switch (min(_mostDays, triggers.daysWith(trigger))) {
          < _fewestDays => null,
          final days => (
            step: WeekStep(
              StepKind.without,
              days: days,
              target: 1,
              trigger: trigger,
            ),
            saves: days.toDouble(),
          ),
        },
      },
  ].firstOrNull;
  // What fits comes first, and then the easiest, each with how many cigarettes
  // it saves in the week.
  return [
    ?fitting,
    if (most > 0)
      (
        step: WeekStep(StepKind.limit, days: _mostDays, target: most),
        saves: _mostDays * _cut(recent.upTo).toDouble(),
      ),
    if (later != fitting) ?later,
    (step: _smokeFree(recent.freeDays + 1), saves: recent.onSmokingDays),
  ];
}

/// What happened to the steps of one lung, in the order of the records.
class StepLog {
  final _chosen = <({WeekStep? step, int day})>[];

  final _absences = <({int from, int to})>[];

  /// What was ticked for [StepKind.without], by day.
  final _ticked = <int, Set<Trigger>>{};

  /// When the user last had a say about stopping.
  int? _askedOn;

  /// When they last said "not yet".
  int? _postponedOn;

  void choose(WeekStep? step, int day) {
    _chosen.add((step: step, day: day));
    if (step?.kind.isSmoking ?? false) _askedOn ??= day;
  }

  /// "Not yet", to the question about a stop day.
  void postpone(int day) => _askedOn = _postponedOn = day;

  /// Whether they did without a cigarette once on this [day].
  void tick(Trigger trigger, int day, {required bool done}) {
    final ticked = _ticked[day] ??= {};
    done ? ticked.add(trigger) : ticked.remove(trigger);
  }

  /// On how many of the last 7 finished days there was such a moment, with a
  /// cigarette or without one.
  int _daysCameUp(Trigger trigger, TriggerLog triggers, int today) => {
    ...triggers.lastDaysWith(trigger),
    for (var day = today - _week; day < today; day++)
      if (_ticked[day]?.contains(trigger) ?? false) day,
  }.length;

  /// Days on which the app was not opened.
  void away(int from, int to) => _absences.add((from: from, to: to));

  bool get hasStep => _chosen.lastOrNull?.step != null;

  /// A smoking goal that starts or ends takes the place of a smoking step.
  void goalChanged(int day, {required bool replacesStep}) {
    _askedOn = null;
    if (replacesStep && (_chosen.lastOrNull?.step?.kind.isSmoking ?? false)) {
      _chosen.add((step: null, day: day));
    }
  }

  /// Every step that is running or has a result, oldest first. A smoking step
  /// ends on [stoppedOn], the day a smoking goal began.
  List<StepRun> _runs(Lung lung, {required int? stoppedOn}) {
    final runs = <StepRun>[];
    for (final (i, c) in _chosen.indexed) {
      final step = c.step;
      if (step == null) continue;
      var run = _follow(step, c.day, lung, _ticked);
      for (final a in _absences) {
        // Days away are not failures: the week starts again (ADR-0018). A log
        // or a tick on one of them means that another phone was in use.
        final wasUsed = lung.days.any(
          (d) =>
              d.day >= a.from &&
              d.day <= a.to &&
              (d.logged != null ||
                  d.n95 ||
                  (_ticked[d.day]?.isNotEmpty ?? false)),
        );
        if (a.from >= run.startDay &&
            a.from < run.endDay &&
            !run.isMet &&
            !wasUsed) {
          run = _follow(step, a.to + 1, lung, _ticked);
        }
      }
      final ends = i + 1 < _chosen.length
          ? _chosen[i + 1].day
          : step.kind.isSmoking
          ? stoppedOn
          : null;
      if (ends != null && ends < run.endDay) {
        // Only one that was met by then has a result.
        run = _follow(step, run.startDay, lung, _ticked, endedOn: ends);
        if (!run.isMet) continue;
      }
      runs.add(run);
    }
    return runs;
  }
}

/// The one small step of this week, or the one to start with.
class WeekPlan {
  const WeekPlan({
    this.running,
    this.ended,
    this.past = const [],
    this.next,
    this.others = const [],
    this.askStopDay = false,
    this.poorHealth = false,
    required this.recent,
    this.triggers = const TriggerLog(),
  });

  final StepRun? running;

  /// The step whose week is over, until the next one is taken.
  final StepRun? ended;

  /// The steps of this lung that are over, the latest first.
  final List<StepRun> past;

  /// The step to suggest, or null when nothing would help.
  final WeekStep? next;

  /// Other kinds of step to take instead.
  final List<WeekStep> others;

  /// Whether it is time to ask about a day to stop.
  final bool askStopDay;
  final bool poorHealth;
  final RecentSmoking recent;
  final TriggerLog triggers;

  WeekStep? harder(WeekStep step) => _harder(step, recent);
  WeekStep? easier(WeekStep step) => _easier(step, recent);

  /// The step [weeks] after [first], when every one is met and the next asks
  /// for a notch more.
  WeekStep stepAfter(WeekStep first, int weeks) {
    var step = first;
    for (var i = 0; i < weeks; i++) {
      step = harder(step) ?? step;
    }
    return step;
  }
}

/// [stoppedOn] is the day a smoking goal began, which needs no smoking step.
/// [hasGoal] is with one that may still be to come. [air] is what would protect
/// the lung from its air, the easiest first, with the cigarette-equivalents it
/// saves in a day.
WeekPlan planWeek({
  required Lung lung,
  required Habits habits,
  required StepLog log,
  required int? stoppedOn,
  required bool hasGoal,
  TriggerLog triggers = const TriggerLog(),
  List<({StepKind kind, double saves})> air = const [],
}) {
  final today = lung.today.day;
  final recent = RecentSmoking.of(lung, habits);
  final stopping = stoppedOn != null;
  final smokes = !stopping && (habits.smokes || recent.onSmokingDays > 0);
  final poorHealth = lung.state.health < _poorHealth;
  final before = lastWeek(lung.finishedDays);
  final needsMask = [...before, lung.today].any(hadBadAir);
  final worn = before.where((d) => d.n95).length;
  final firstMask = min(_week, max(_firstMaskDays, worn + 1));
  final candidates = <_Saving>[
    if (smokes) ..._smokingSteps(recent, triggers),
    for (final (:kind, :saves) in air)
      if (kind == StepKind.purifier)
        (step: WeekStep(kind, days: 1), saves: _week * saves)
      else if (needsMask)
        (step: WeekStep(kind, days: firstMask), saves: firstMask * saves),
  ];
  // The easiest first, until there is no time to lose.
  if (poorHealth) candidates.sort((a, b) => b.saves.compareTo(a.saves));
  final suggested = [for (final c in candidates) c.step];

  final runs = log._runs(lung, stoppedOn: stoppedOn);
  final chosen = log._chosen.lastOrNull?.step;
  final last = chosen == null || stopping && chosen.kind.isSmoking
      ? null
      : runs.lastOrNull;
  final past = [
    for (final run in runs.reversed)
      if (run != last || run.isOver) run,
  ];
  final lately = past.firstOrNull;
  final missed = past
      .where((r) => r.result != StepResult.notNeeded)
      .where((r) => r.step.kind.isSmoking == lately?.step.kind.isSmoking)
      .takeWhile((r) => r.result == StepResult.missed)
      .length;

  /// What goes on from the last step, if it still makes sense.
  WeekStep? followUp() {
    if (lately == null) return null;
    final StepRun(:step, :result) = lately;
    final trigger = step.trigger;
    final fits = step.kind.isSmoking
        ? smokes &&
              !recent.isSmokeFree &&
              // It needs the times, and some people stop logging them.
              (step.kind != StepKind.laterStart || recent.firstAt != null) &&
              // Another one may set most of them off by now.
              (trigger == null || triggers.common.contains(trigger))
        : suggested.any((s) => s.kind == step.kind);
    if (!fits) return null;
    if (result == StepResult.met) {
      // It can't ask for more days than there are such moments.
      if (trigger != null &&
          step.days >= log._daysCameUp(trigger, triggers, today)) {
        return _beyondOneMoment(recent);
      }
      return _grow(step, recent, suggested);
    }
    if (result == StepResult.notNeeded || missed < 2) return step;
    if (step.kind == StepKind.purifier) {
      return suggested.where((s) => s.kind == StepKind.mask).firstOrNull ??
          step;
    }
    return _easier(step, recent) ?? step;
  }

  final next = followUp() ?? suggested.firstOrNull;
  final isEnded = last != null && last.isOver;
  final askedLongAgo = switch (log._askedOn) {
    null => false,
    final day => today - day >= _askAgainAfter,
  };
  // After every second miss in a row, until there is an answer. Taking the
  // next step is one too.
  final missedAgain =
      isEnded &&
      last.step.kind.isSmoking &&
      missed > 0 &&
      missed.isEven &&
      (log._postponedOn ?? 0) < last.endDay;
  return WeekPlan(
    running: isEnded ? null : last,
    // Without a next step to take, it goes away by itself.
    ended: isEnded && (next != null || today < last.endDay + _week)
        ? last
        : null,
    past: past,
    next: next,
    others: [
      for (final s in suggested)
        if (s.kind != next?.kind || s.trigger != next?.trigger) s,
    ],
    askStopDay:
        smokes &&
        !hasGoal &&
        !recent.isSmokeFree &&
        (askedLongAgo || missedAgain),
    poorHealth: poorHealth,
    recent: recent,
    triggers: triggers,
  );
}

/// [endedOn] is the day it was swapped or stopped in the middle of its week.
StepRun _follow(
  WeekStep step,
  int startDay,
  Lung lung,
  Map<int, Set<Trigger>> ticked, {
  int? endedOn,
}) {
  final today = lung.today.day, birth = lung.days.first.day;
  StepMark mark(int day) {
    if (day > today) return StepMark.toCome;
    // What counts at once still counts on the day it ended.
    if (endedOn != null &&
        (step.kind.countsAtOnce ? day > endedOn : day >= endedOn)) {
      return StepMark.notNeeded;
    }
    // Someone who flies east can be born a day later than their step.
    if (day < birth) return StepMark.unknown;
    final d = lung.days[day - birth];
    if (step.kind == StepKind.mask && !hadBadAir(d)) {
      return day < today ? StepMark.notNeeded : StepMark.today;
    }
    final kept = _keeps(step, d, ticked[day] ?? const {}, isOver: day < today);
    if (step.kind.countsAtOnce && day == today) {
      return kept ?? false ? StepMark.kept : StepMark.today;
    }
    if (day < today) {
      return switch (kept) {
        null => StepMark.unknown,
        true => StepMark.kept,
        false => StepMark.missed,
      };
    }
    // Today can still go wrong, but not right again.
    return kept ?? true ? StepMark.today : StepMark.missed;
  }

  final marks = [for (var i = 0; i < _week; i++) mark(startDay + i)];
  return StepRun(
    step,
    startDay: startDay,
    marks: marks,
    isOver:
        endedOn == null && today >= startDay + _week ||
        step.kind == StepKind.purifier && marks.contains(StepMark.kept),
  );
}

/// Null when the day does not tell.
bool? _keeps(
  WeekStep step,
  ResolvedDay day,
  Set<Trigger> ticked, {
  required bool isOver,
}) => switch (step.kind) {
  StepKind.mask => day.n95,
  StepKind.purifier => day.purifier,
  // A whole day without any is one without this one, too. Otherwise a day
  // without a tick is not known, and no failure.
  StepKind.without =>
    ticked.contains(step.trigger) || isOver && day.cigarettes == 0
        ? true
        : null,
  // Nobody asks someone whose usual amount is none.
  _ when isOver && day.cigarettes == 0 => true,
  _ when day.logged == null => null,
  StepKind.limit => day.logged! <= step.target,
  StepKind.smokeFree => day.logged == 0,
  StepKind.laterStart => switch (day.smokedAt) {
    null => null,
    final times => (_firstOf(times) ?? step.target) >= step.target,
  },
};
