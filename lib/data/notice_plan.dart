import 'package:lung_model/lung_model.dart';

import 'app_state.dart';
import 'milestones.dart';
import 'notices.dart';
import 'steps.dart';

/// How many days of notifications are planned at a time, with today.
const daysAhead = 7;

/// When things are told. The lung also before the evening, because a critical
/// one can die within two days.
const _morning = 9, _beforeEvening = 18, _evening = 20;

/// What the device should tell in the coming days if nobody opens the app
/// before (ADR-0039). Everything here goes by what is known [now].
class NoticePlan {
  const NoticePlan({
    required this.now,
    required this.lung,
    required this.isPausedAt,
    required this.lungAhead,
    required this.lungAt,
    required this.week,
    required this.weekOf,
    required this.milestones,
    required this.askTonight,
    required this.smokes,
    required this.switchedOff,
    required this.arrivedToday,
  });

  final DateTime now;
  final Lung lung;

  /// Whether the lung stands still then. Nothing about it is told, and nobody is
  /// asked anything for it (ADR-0052).
  final bool Function(DateTime) isPausedAt;

  /// The lung [daysAhead] from now, if nothing more is logged. Null when the
  /// user was away and has not answered for those days yet.
  final Lung? lungAhead;

  /// The same at any other time to come.
  final Lung Function(DateTime) lungAt;

  final WeekPlan week;

  /// The weekly step that such a later lung would have.
  final WeekPlan Function(Lung) weekOf;

  /// Those that are still to be reached.
  final List<Milestone> milestones;

  final bool askTonight;
  final bool smokes;
  final Set<NoticeType> switchedOff;
  final List<NoticeType> arrivedToday;

  int get _today => dayOf(now);

  DateTime _inDays(int count, int hour) =>
      DateTime(now.year, now.month, now.day + count, hour);

  /// The most important types first, because each only gets the room that those
  /// before it leave.
  List<Notice> notices() {
    final wanted = <Notice>[];
    void add(
      NoticeType type,
      DateTime? at, {
      List<Milestone> milestones = const [],
    }) {
      if (at == null || switchedOff.contains(type)) return;
      if (type.isAboutLung && isPausedAt(at)) return;
      wanted.add(_notice(type, at, milestones: milestones));
    }

    final criticalAt = switchedOff.contains(NoticeType.critical)
        ? null
        : _criticalAt();
    add(NoticeType.critical, criticalAt);
    if (smokes) {
      for (var i = askTonight ? 0 : 1; i < daysAhead; i++) {
        add(NoticeType.eveningCheck, _inDays(i, _evening));
      }
    }
    final infectedAt = _infectedAt(besides: wanted);
    // An infection can be what makes it critical. Once that is told, the lung
    // needs no second warning.
    if (criticalAt == null || (infectedAt?.isBefore(criticalAt) ?? false)) {
      add(NoticeType.infection, infectedAt);
    }
    // The morning after. Once the app is open, it has told it itself.
    for (final day in {for (final m in milestones) m.day}) {
      add(
        NoticeType.milestone,
        _inDays(day + 1 - _today, _morning),
        milestones: [
          for (final m in milestones)
            if (m.day == day) m,
        ],
      );
    }
    add(NoticeType.step, _stepOverAt());
    return _limited(wanted);
  }

  Notice _notice(
    NoticeType type,
    DateTime at, {
    List<Milestone> milestones = const [],
  }) => Notice(type, at, lungName: lung.name, milestones: milestones);

  List<Notice> _limited(List<Notice> wanted) =>
      withinDailyLimit(wanted, now: now, arrivedToday: arrivedToday);

  DateTime? _criticalAt() => lung.state.isCritical
      ? null
      : _firstTime(
          NoticeType.critical,
          (states) => states.last.isCritical,
          besides: const [],
        );

  DateTime? _infectedAt({required List<Notice> besides}) {
    int count(List<LungState> states) =>
        states.where((s) => s.infectionStarted).length;
    final before = count(lung.states);
    return _firstTime(
      NoticeType.infection,
      (states) => count(states) > before,
      besides: besides,
    );
  }

  /// The first time to tell something that the app does not show yet. It is
  /// what the app would show at that very hour. When the more important notices
  /// [besides] it leave no room, it waits for the next time, so that it is not
  /// lost.
  DateTime? _firstTime(
    NoticeType type,
    bool Function(List<LungState>) isShown, {
    required List<Notice> besides,
  }) {
    final ahead = lungAhead?.states;
    if (ahead == null) return null;
    final past = lung.states.length - 1;
    for (var i = 0; past + i < ahead.length; i++) {
      // Living through all the days again takes a while, so only do it from the
      // day on which it happens.
      if (!isShown(ahead.sublist(0, past + i + 1))) continue;
      for (final at in [
        _inDays(i, _morning),
        _inDays(i, _beforeEvening),
        _inDays(i + 1, _morning),
      ]) {
        final notice = _notice(type, at);
        if (!_limited([...besides, notice]).contains(notice)) continue;
        final then = lungAt(at).states;
        if (then.last.death != null) return null;
        if (isShown(then)) return at;
      }
    }
    return null;
  }

  /// The morning after the week of the running step, or null when there would
  /// be nothing new to take.
  DateTime? _stepOverAt() {
    final running = week.running;
    if (lungAhead == null || running == null) return null;
    final daysLeft = running.endDay - _today;
    // Without the app for that long, its week would start again.
    if (daysLeft >= absenceDays && !running.isMet) return null;
    final at = _inDays(daysLeft, _morning);
    final then = lungAt(at);
    if (then.state.death != null) return null;
    final weekThen = weekOf(then);
    return weekThen.ended != null && weekThen.next != null ? at : null;
  }
}
