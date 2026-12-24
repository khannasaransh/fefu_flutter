import 'package:lung_model/lung_model.dart';

import 'milestones.dart';

/// The types of notification, the most important first. The evening question
/// comes before good news, because the lung goes by its answer (ADR-0038).
enum NoticeType { eveningCheck, milestone }

/// A notification that the device shows later, also while the app is closed.
class Notice {
  const Notice.eveningCheck(this.at)
    : type = NoticeType.eveningCheck,
      milestones = const [];
  const Notice.milestones(this.at, this.milestones)
    : type = NoticeType.milestone;

  final NoticeType type;
  final DateTime at;

  /// All that it tells, the most important first.
  final List<Milestone> milestones;
}

/// The most notifications on one day, of all types together (ADR-0015).
const noticesPerDay = 2;

/// The ones to plan now, soonest first. The more important types win. One
/// whose time has passed today is already out, so it still counts.
List<Notice> withinDailyLimit(List<Notice> wanted, {required DateTime now}) {
  final byDay = <int, List<Notice>>{};
  for (final notice in wanted) {
    (byDay[dayOf(notice.at)] ??= []).add(notice);
  }
  return [
      for (final day in byDay.values)
        ...(day..sort((a, b) => a.type.index.compareTo(b.type.index))).take(
          noticesPerDay,
        ),
    ].where((n) => n.at.isAfter(now)).toList()
    ..sort((a, b) => a.at.compareTo(b.at));
}
