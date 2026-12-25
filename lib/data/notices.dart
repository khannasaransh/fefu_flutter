import 'dart:math';

import 'package:lung_model/lung_model.dart';

import 'milestones.dart';

/// The types of notification, the most important first. A critical lung can die
/// within two days. The evening question comes next, because the lung goes by
/// its answer (ADR-0039).
enum NoticeType {
  critical('criticalNotices'),
  eveningCheck('eveningCheck'),
  infection('infectionNotices'),
  milestone('milestoneNotices'),
  step('stepNotices'),

  /// Comes from the server and not from the phone, which only counts it. Last,
  /// because the server leaves alone the days that are full (ADR-0045).
  air('airNotices');

  const NoticeType(this.prefKey);

  /// What its switch is called in the records. Never change one.
  final String prefKey;

  /// Whether there is nothing to say while the lung stands still.
  bool get isAboutLung => switch (this) {
    critical || eveningCheck || infection => true,
    milestone || step || air => false,
  };
}

/// A notification that the device shows later, also while the app is closed.
class Notice {
  const Notice(
    this.type,
    this.at, {
    required this.lungName,
    this.milestones = const [],
  });

  final NoticeType type;
  final DateTime at;
  final String lungName;

  /// All that a [NoticeType.milestone] tells, the most important first.
  final List<Milestone> milestones;
}

/// The most notifications on one day, of all types together (ADR-0015).
const noticesPerDay = 2;

/// The ones to plan now, soonest first. The more important types win. Those that
/// [arrivedToday] count too, and none of them comes a second time.
List<Notice> withinDailyLimit(
  List<Notice> wanted, {
  required DateTime now,
  List<NoticeType> arrivedToday = const [],
}) {
  final today = dayOf(now);
  final byDay = <int, List<Notice>>{};
  for (final notice in wanted) {
    final day = dayOf(notice.at);
    if (!notice.at.isAfter(now)) continue;
    if (day == today && arrivedToday.contains(notice.type)) continue;
    (byDay[day] ??= []).add(notice);
  }
  return [
    for (final MapEntry(key: day, value: notices) in byDay.entries)
      ...(notices..sort((a, b) => a.type.index.compareTo(b.type.index))).take(
        day == today
            ? max(0, noticesPerDay - arrivedToday.length)
            : noticesPerDay,
      ),
  ]..sort((a, b) => a.at.compareTo(b.at));
}
