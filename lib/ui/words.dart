import 'package:lung_model/lung_model.dart';

/// The name people see. The systems' own files repeat it (docs/adr/0027).
const appName = 'Breathkin';

/// "≈ 4 cigarettes", rounded to a half below 3 so small doses stay visible.
String cigarettes(double dose) {
  final n = dose < 3 ? (dose * 2).round() / 2 : dose.roundToDouble();
  final text = n == n.roundToDouble() ? '${n.round()}' : n.toStringAsFixed(1);
  return '≈ $text ${n == 1 ? 'cigarette' : 'cigarettes'}';
}

/// "0", "2.5" or "12": no decimals that say nothing.
String count(double n) =>
    n < 10 && n != n.roundToDouble() ? n.toStringAsFixed(1) : '${n.round()}';

String moodLine(String name, Mood mood) => switch (mood) {
  Mood.critical => '$name is critical and needs clean air now.',
  Mood.sick => '$name is fighting an infection.',
  Mood.happy => '$name is healing.',
  Mood.sad => '$name is getting worse.',
  Mood.content => '$name is breathing easy.',
  Mood.uneasy => '$name is holding steady, but under strain.',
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
