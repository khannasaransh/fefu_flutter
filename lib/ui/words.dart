import 'package:lung_model/lung_model.dart';

import '../data/milestones.dart';
import '../data/notices.dart';

/// The name people see. The systems' own files repeat it (docs/adr/0027).
const appName = 'FeFu';

/// "≈ 4.2 cigarettes". Rounded like [count], so that a dose reads the same
/// everywhere.
String cigarettes(double dose) {
  final n = count(dose);
  return '≈ $n ${n == '1' ? 'cigarette' : 'cigarettes'}';
}

/// "0", "2.5" or "12": no decimals that say nothing.
String count(double n) {
  final tenths = (n * 10).round();
  return tenths < 100 && tenths % 10 != 0
      ? (tenths / 10).toStringAsFixed(1)
      : '${n.round()}';
}

/// Years as [timeSpan] shows them, so that differences add up on the screen.
double roundedYears(double years) {
  final months = (years * 12).round(), tenths = (years * 10).round();
  if (months < 12) return months / 12;
  return tenths < 100 ? tenths / 10 : years.roundToDouble();
}

/// "3.7 years", or "8 months" below one year. None at all is "0 years".
String timeSpan(double years) {
  final months = (years * 12).round();
  if (months > 0 && months < 12) {
    return '$months ${months == 1 ? 'month' : 'months'}';
  }
  final n = count(months == 0 ? 0 : years);
  return '$n ${n == '1' ? 'year' : 'years'}';
}

String moodLine(String name, Mood mood) => switch (mood) {
  Mood.critical => '$name is critical and needs clean air now.',
  Mood.sick => '$name is fighting an infection.',
  Mood.happy => '$name is healing.',
  Mood.sad => '$name is getting worse.',
  Mood.content => '$name is breathing easy.',
  Mood.uneasy => '$name is holding steady, but under strain.',
};

/// "7 smoke-free days in a row". Years are always "at this rate" (ADR-0033).
String milestoneTitle(Milestone m) => switch (m.kind) {
  MilestoneKind.inARow => '${m.amount} smoke-free days in a row',
  MilestoneKind.smokeFree when m.amount == 1 => 'First smoke-free day',
  MilestoneKind.smokeFree => '${m.amount} smoke-free days in all',
  MilestoneKind.wonBack =>
    '${m.lungName} won back ${timeSpan(m.amount.toDouble())}, at this rate',
};

/// "11 smoke-free days this month, 34 in all". Only what there is: a row that
/// is broken is not mentioned, and a new month does not start at nothing.
String smokeFreeLine(SmokeFreeDays days) {
  String free(int n) => '$n smoke-free ${n == 1 ? 'day' : 'days'}';
  final SmokeFreeDays(:inAll, :thisMonth, :inARow) = days;
  return [
    if (thisMonth == 0)
      '${free(inAll)} in all'
    else ...[
      '${free(thisMonth)} this month',
      if (inAll > thisMonth) '$inAll in all',
    ],
    if (inARow > 1) '$inARow in a row now',
  ].join(', ');
}

/// The title and the text of a notification. Others can read it on a locked
/// phone, so it never speaks of a craving, a slip or a number of cigarettes.
(String, String) noticeWords(Notice notice) => switch (notice.type) {
  NoticeType.eveningCheck => (
    'Smoke-free today?',
    'Tell your lung. Without an answer, it counts a usual day.',
  ),
  NoticeType.milestone => (
    milestoneTitle(notice.milestones.first),
    notice.milestones.length > 1
        ? 'And: ${notice.milestones.skip(1).map(milestoneTitle).join('. ')}.'
        : 'See how ${notice.milestones.first.lungName} is doing.',
  ),
};

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String shortDate(int day) {
  final d = dayStart(day);
  return '${d.day} ${_months[d.month - 1]}';
}

String longDate(int day) => '${shortDate(day)} ${dayStart(day).year}';

/// Said wherever the app offers to use the device's position.
const locationUse =
    'Only your rough area is used, about 11 km across. Phones and Macs ask '
    'Google or Apple which country it is in, for the right AQI scale and '
    'quitline.';

/// Who to call for help with stopping smoking, by two-letter country code.
/// Checked against the health services' own pages on 2026-12-22.
String quitline(String? country) => switch (country) {
  'IN' => 'India’s free National Tobacco Quit Line: 1800-11-2356',
  'US' => 'Free quitline in every US state: 1-800-QUIT-NOW (1-800-784-8669)',
  'GB' =>
    'England: 0300 123 1044. Scotland: 0800 84 84 84. Wales: 0800 085 2219',
  'AU' => 'Australia’s Quitline: 13 7848',
  _ =>
    'Many countries have a free quitline. Search for “quitline” and your '
        'country’s name, or ask at a pharmacy.',
};
