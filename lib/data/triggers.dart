/// What can set off a cigarette. The same list is for the hard moments of a
/// quit plan (docs/research/quit-plan.md#the-questions).
enum Trigger {
  waking,
  teaOrCoffee,
  meal,
  stress,
  friends,
  alcohol,
  boredom,
  travel,
  other;

  /// Whether a step can ask to do without one there. Nobody should drink for a
  /// tick, waking comes only once a day and has a step of its own, and "other"
  /// is no moment to plan for.
  bool get canDoWithout => this != waking && this != alcohol && this != other;
}

/// How far back the most common ones and the times of day are taken from. Whole
/// weeks, so that every weekday counts the same.
const triggerDays = 28;

/// Answers needed before any trigger is called common.
const enoughAnswers = 10;

/// The part of the answers that makes one common.
const _commonShare = 0.25;

/// One quit plan has room for this many (ADR-0026).
const _mostCommon = 3;

/// One cigarette that was logged as it was smoked.
class Cigarette {
  const Cigarette({
    required this.id,
    required this.at,
    required this.day,
    this.trigger,
  });
  final String id;
  final DateTime at;
  final int day;

  /// Null while the user has not said what set it off.
  final Trigger? trigger;
}

/// Every cigarette that was logged one by one, and what set it off (ADR-0050).
/// They belong to the user, not to one lung.
class TriggerLog {
  const TriggerLog({this.all = const [], this.today = 0});

  /// Oldest first. Those that were undone are not here.
  final List<Cigarette> all;
  final int today;

  Cigarette? operator [](String? id) =>
      all.where((c) => c.id == id).firstOrNull;

  /// The latest one, if it was today.
  Cigarette? get lastToday => all.where((c) => c.day == today).lastOrNull;

  /// The first one from [time] on.
  Cigarette? firstSince(DateTime time) =>
      all.where((c) => !c.at.isBefore(time)).firstOrNull;

  /// Those of the last [triggerDays] days, with today.
  Iterable<Cigarette> get lately =>
      all.where((c) => c.day > today - triggerDays);

  /// How many of [lately] have an answer.
  int get answered => lately.where((c) => c.trigger != null).length;

  /// How often each came up [lately], the most common first.
  List<({Trigger trigger, int times})> get counts {
    final times = <Trigger, int>{};
    for (final c in lately) {
      if (c.trigger case final t?) times[t] = (times[t] ?? 0) + 1;
    }
    return [
      for (final t in Trigger.values)
        if (times[t] case final n?) (trigger: t, times: n),
    ]..sort(
      // The order of the list decides between equals, so that the same past
      // always gives the same answer.
      (a, b) => b.times != a.times
          ? b.times - a.times
          : a.trigger.index - b.trigger.index,
    );
  }

  /// Those that are worth a step or a plan, the most common first. None until
  /// there are [enoughAnswers], because a few cigarettes say little.
  List<Trigger> get common {
    final counts = this.counts;
    final answered = counts.fold(0, (sum, c) => sum + c.times);
    if (answered < enoughAnswers) return const [];
    return [
      for (final (:trigger, :times) in counts)
        if (trigger != Trigger.other && times >= answered * _commonShare)
          trigger,
    ].take(_mostCommon).toList();
  }

  /// On how many of the last 7 finished days it set one off.
  int daysWith(Trigger trigger) => lastDaysWith(trigger).length;

  /// Those days.
  Set<int> lastDaysWith(Trigger trigger) => {
    for (final c in all)
      if (c.trigger == trigger && c.day < today && c.day >= today - 7) c.day,
  };

  /// How many of [lately] fell into each [hoursInBlock] hours of the day, from
  /// midnight on.
  List<int> get byTime {
    final blocks = List.filled(24 ~/ hoursInBlock, 0);
    for (final c in lately) {
      blocks[c.at.hour ~/ hoursInBlock]++;
    }
    return blocks;
  }

  static const hoursInBlock = 3;
}
