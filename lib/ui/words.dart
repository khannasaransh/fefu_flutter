import 'package:lung_model/lung_model.dart';

import '../data/app_state.dart';
import '../data/currencies.dart';
import '../data/milestones.dart';
import '../data/money.dart';
import '../data/notices.dart';

/// The name people see. The systems' own files repeat it (docs/adr/0027).
const appName = 'FeFu';

/// "≈ 4.2 cigarettes". Rounded like [count], so that a dose reads the same
/// everywhere.
String cigarettes(double dose) => '≈ ${cigaretteCount(dose)}';

/// "4.2 cigarettes", for what was counted or is called an estimate anyway.
String cigaretteCount(double n) =>
    '${count(n)} ${count(n) == '1' ? 'cigarette' : 'cigarettes'}';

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

/// "₹190", "€9.50" or "CHF 12". Decimals only where there is something to say.
String moneyText(double amount, String currency) {
  final Currency(:symbol, :decimals) = Currency.of(currency);
  final [whole, ...rest] = amount.toStringAsFixed(decimals).split('.');
  final cents = rest.join();
  // India counts in thousands first, and then in hundreds.
  final groups = currency == 'INR'
      ? RegExp(r'\B(?=(\d\d)*\d{3}$)')
      : RegExp(r'\B(?=(\d{3})+$)');
  return [
    symbol,
    // Never at the end of a line.
    if (symbol.contains(RegExp(r'[A-Za-z.]$'))) '\u00a0',
    whole.replaceAll(groups, ','),
    if (cents.contains(RegExp('[1-9]'))) '.$cents',
  ].join();
}

/// "₹2,400", or "€99.25 and ₹2,400" after a change of currency.
String savings(List<({String currency, double amount})> amounts) => wordList([
  for (final (:currency, :amount) in amounts)
    moneyText(amount < 100 ? amount : amount.roundToDouble(), currency),
]);

/// "₹190 for 20 cigarettes".
String packPriceText(PackPrice p) =>
    '${moneyText(p.price, p.currency)} for '
    '${cigaretteCount(p.cigarettes.toDouble())}';

/// "one", "one and two" or "one, two and three".
String wordList(List<String> words, {String last = 'and'}) => words.length < 2
    ? words.join()
    : '${words.sublist(0, words.length - 1).join(', ')} $last ${words.last}';

String moodLine(String name, Mood mood) => switch (mood) {
  Mood.critical => '$name is critical and needs clean air now.',
  Mood.sick => '$name is fighting an infection.',
  Mood.happy => '$name is healing.',
  Mood.sad => '$name is getting worse.',
  Mood.content => '$name is breathing easy.',
  Mood.uneasy => '$name is holding steady, but under strain.',
};

/// The lung for people who cannot see it.
String lungInWords(AppSnapshot app) {
  final Lung(:name, :state) = app.lung!;
  return '$name: ${app.isPaused ? 'paused' : app.mood.name}, '
      'health ${state.health.round()} of 100';
}

/// What the widget on the phone's home screen says. [oneRow] stands in for
/// [title] and [text] in its lowest size. [picture] describes the lung, and is
/// null when none is shown.
typedef HomeWidgetPage = ({
  String title,
  String text,
  String oneRow,
  String note,
  String? picture,
});

/// The app is seldom open when a day ends, so what the widget has to say
/// [after] it is settled at the same time (ADR-0040). Null when [now] stays
/// true on any day.
typedef HomeWidgetWords = ({
  HomeWidgetPage now,
  ({int day, HomeWidgetPage page})? after,
});

/// Null when there is nothing true to say about today: before the first lung,
/// and while the app still has to ask about days away.
HomeWidgetWords? homeWidgetWords(AppSnapshot app, {required bool clock24}) {
  switch (app.phase) {
    case AppPhase.onboarding || AppPhase.catchUp:
      return null;
    case AppPhase.dead:
      final died = '${app.memorials.first.name} has died';
      return (
        now: (
          title: appName,
          text: died,
          oneRow: died,
          note: 'Open to see its life',
          picture: null,
        ),
        after: null,
      );
    case AppPhase.alive || AppPhase.noLung:
      final lung = app.lung, today = app.today!;
      final name = lung?.name;
      String clock(DateTime at) => clockTime(at, clock24: clock24);
      final time = clock(app.at), oldAir = app.oldAirAt;
      final date = shortDate(today.day);
      final dose = cigarettes(app.breathedToday);
      // Said in words, wherever the lung is seen (ADR-0033).
      final critical = app.mood == Mood.critical;
      final question = lung == null || app.isPaused
          ? 'How is the air today?'
          : 'How is $name today?';
      return (
        now: (
          title: lung == null
              ? '$appName today'
              : app.isPaused
              ? '$name is paused'
              : critical
              ? '$name is critical'
              : '$name today',
          text: dose,
          // Without the name, which can be long and push out the dose.
          oneRow: critical ? 'Lung is critical\n$dose' : dose,
          note: [
            if (today.hasNoAir)
              'No air data yet'
            else if (today.airEstimated ||
                oldAir != null && dayOf(oldAir) != today.day)
              'Latest known air'
            else if (oldAir != null)
              'Air from ${clock(oldAir)}',
            'Updated $time',
          ].join(' · '),
          picture: lung == null ? null : lungInWords(app),
        ),
        after: (
          day: today.day,
          page: (
            title: 'A new day',
            text: question,
            oneRow: question,
            note: 'Updated $date, $time',
            picture: lung == null ? null : '$name on $date',
          ),
        ),
      );
  }
}

/// "7 smoke-free days in a row". Years are always "at this rate" (ADR-0033),
/// which is over once the lung [isGone].
String milestoneTitle(Milestone m, {bool isGone = false}) => switch (m.kind) {
  MilestoneKind.inARow => '${m.amount} smoke-free days in a row',
  MilestoneKind.smokeFree when m.amount == 1 => 'First smoke-free day',
  MilestoneKind.smokeFree => '${m.amount} smoke-free days in all',
  MilestoneKind.wonBack when isGone =>
    '${m.lungName} had won back ${timeSpan(m.amount.toDouble())}',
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

String scaleName(AqiScale s) => switch (s) {
  AqiScale.us => 'US',
  AqiScale.europe => 'Europe',
  AqiScale.india => 'India',
};

/// Also what the phone's own settings call it.
String noticeTypeName(NoticeType type) => switch (type) {
  NoticeType.critical => 'Critical lung',
  NoticeType.eveningCheck => 'Evening check-in',
  NoticeType.infection => 'Lung infections',
  NoticeType.milestone => 'Milestones',
  NoticeType.step => 'Weekly step',
  NoticeType.air => 'Bad-air alerts',
};

/// The title and the text of a notification. Others can read it on a locked
/// phone, so it never speaks of a craving, a slip or a number of cigarettes,
/// and nobody may take a warning to be about a person. It was planned before
/// the latest air and answers were known, so it says "may" (ADR-0039).
(String, String) noticeWords(Notice notice) => switch (notice.type) {
  NoticeType.critical => (
    'Your digital lung may be critical',
    'Clean air helps it now. See how ${notice.lungName} is doing.',
  ),
  NoticeType.infection => (
    'Your digital lung may have an infection',
    'See how ${notice.lungName} is doing and what helps.',
  ),
  NoticeType.step => (
    'How did your weekly step go?',
    'See the result and what comes next.',
  ),
  NoticeType.eveningCheck => (
    'Smoke-free today?',
    'Tell your lung. Without an answer, it counts a usual day.',
  ),
  NoticeType.milestone => (
    milestoneTitle(notice.milestones.first),
    notice.milestones.length > 1
        ? 'And: ${notice.milestones.skip(1).map(milestoneTitle).join('. ')}.'
        : 'See how ${notice.lungName} is doing.',
  ),
  NoticeType.air => throw StateError('The server words these'),
};

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String shortDate(int day) {
  final d = dayStart(day);
  return '${d.day} ${_months[d.month - 1]}';
}

/// "14:20", or "2:20 PM" where the device's clock is set that way, from the
/// [minutes] since midnight.
String clock(int minutes, {required bool clock24}) {
  final hour = minutes ~/ 60, rest = '${minutes % 60}'.padLeft(2, '0');
  if (clock24) return '$hour:$rest';
  return '${hour % 12 == 0 ? 12 : hour % 12}:$rest '
      '${hour % 24 < 12 ? 'AM' : 'PM'}';
}

/// The time of day of [at], as [clock] says it.
String clockTime(DateTime at, {required bool clock24}) =>
    clock(at.hour * 60 + at.minute, clock24: clock24);

/// "1 to 7 Mar 2026", or "29 Dec 2026 to 4 Jan 2027": nothing is said twice.
String dateSpan(int from, int to) {
  final a = dayStart(from), b = dayStart(to);
  final start = a.year != b.year
      ? longDate(from)
      : a.month != b.month
      ? shortDate(from)
      : '${a.day}';
  return '$start to ${longDate(to)}';
}

String longDate(int day) => '${shortDate(day)} ${dayStart(day).year}';

/// Said wherever the app offers to use the device's position.
const locationUse =
    'The app looks up only your rough area, about 11 km across, and only while '
    'it is open. Phones and Macs ask Google or Apple which country it is in, for '
    'the right AQI scale, quitline and currency.';

/// Where to turn when it is more than a craving. Quitting can bring low mood.
String someoneForLowMood(String? country) =>
    // India's health ministry gives this number (pib.gov.in, 2026-12-25).
    '${country == 'IN' ? 'If you feel very low, call Tele-MANAS for free, day '
              'or night: 14416.\n\nIf you' : 'If you feel very low or'} '
    'might hurt yourself, or have sudden chest pain or trouble breathing, call '
    'your local emergency number.';

/// Who to call for help with stopping smoking, by two-letter country code.
/// Checked against the health services' own pages on 2026-12-25.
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
