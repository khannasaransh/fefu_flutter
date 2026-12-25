import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app_controller.dart';
import '../data/app_state.dart';
import '../data/week_summary.dart';
import 'lung_character.dart';
import 'share_card.dart';
import 'share_screen.dart';
import 'theme.dart';
import 'words.dart';

/// "5 months more lost than before", or null with nothing to compare with. Counts from the figures as shown, so that they add up.
String? _change(WeekSummary week, {String than = 'before'}) {
  final before = week.before;
  if (before == null) return null;
  final more = roundedYears(week.yearsLost) - roundedYears(before.yearsLost);
  return (more * 12).round() == 0
      ? 'As many years lost as $than'
      : '${timeSpan(more.abs())} ${more > 0 ? 'more' : 'less'} lost than '
            '$than';
}

/// The week in short, with the reason: without it, a week of bad air would
/// look like the user's own.
String weekLine(WeekSummary week) => !week.isKnown
    ? 'Too little is known about it'
    : [
        '${_change(week) ?? '${timeSpan(week.yearsLost)} lost'}, at this rate.',
        ?_reason(week),
      ].join(' ');

/// Said before the first week is over.
String firstWeekLine(Lung lung) =>
    'The first summary comes on '
    '${shortDate(lung.days.first.day + WeekSummary.length)}';

String _clause(WeekCause cause, WeekSummary week, {required bool more}) =>
    switch (cause) {
      // Forgetting to answer is not smoking more.
      WeekCause.smoking when week.onlyAssumedMore =>
        'days without an answer count as usual ones',
      WeekCause.smoking => 'you smoked ${more ? 'more' : 'less'}',
      WeekCause.air => 'the air was ${more ? 'worse' : 'better'}',
      WeekCause.shelter =>
        '${more ? 'more' : 'less'} of the outside air reached you',
      WeekCause.firstDay => 'your first day no longer counts as a usual one',
    };

/// Why the week differs from the one before, or null when nothing stands out.
/// It names what helped and what did harm, whichever was stronger.
String? _reason(WeekSummary week) {
  final before = week.before;
  if (before == null) return null;
  final (:more, :less) = week.causes;
  final harm = [for (final c in more) _clause(c, week, more: true)];
  final help = [for (final c in less) _clause(c, week, more: false)];
  // What decided it comes last.
  final worse = week.yearsLost >= before.yearsLost;
  final sides = [
    for (final side in worse ? [help, harm] : [harm, help])
      if (side.isNotEmpty) wordList(side),
  ];
  if (sides.isEmpty) return null;
  final text = sides.join(', but ');
  return '${text[0].toUpperCase()}${text.substring(1)}.';
}

/// "42 cigarettes" in the whole [week], or "None".
String _inAll(WeekSummary week, double perDay, {String prefix = ''}) {
  final n = perDay * week.livedDays;
  return count(n) == '0' ? 'None' : '$prefix${cigaretteCount(n)}';
}

/// "6 a day, 8 the week before".
String _aDay(WeekSummary week, String Function(WeekSummary) number) => [
  '${number(week)} a day',
  if (week.before case final before?) '${number(before)} the week before',
].join(', ');

/// Nothing at all needs no "about".
String _smoked(WeekSummary week) => count(week.smoked) == '0'
    ? '0'
    : '${week.guessed ? 'about ' : ''}${count(week.smoked)}';

(String, String) _helpWords(WeekHelp help, WeekSummary week) {
  final saved = cigaretteCount(help.saved);
  final days = help.days == WeekSummary.length
      ? 'every day'
      : 'on ${_days(help.days)}';
  final instead = count(help.instead), last = week.before;
  // What it is held against: the week before, or what the user started with.
  final isLast = last != null && last.smoked == help.instead;
  return switch (help.kind) {
    WeekHelpKind.notSmoking => (
      'Not smoking',
      isLast
          ? 'You smoked ${_smoked(last)} a day the week before'
          : 'At the $instead a day you started with, it would have been $saved',
    ),
    WeekHelpKind.smokingLess => (
      'Smoking less',
      '${_smoked(week)} a day instead of '
          '${isLast ? _smoked(last) : 'your usual $instead'}',
    ),
    WeekHelpKind.mask => (
      'Your N95',
      'Worn $days. It kept out air like $saved',
    ),
    WeekHelpKind.purifier => (
      'Your air purifier',
      'There $days. It kept out air like $saved',
    ),
    WeekHelpKind.cleanerAir => (
      'Better air',
      'Like $saved less than the week before',
    ),
  };
}

String _days(int n) => '$n ${n == 1 ? 'day' : 'days'}';

/// What the summary goes by where something is missing.
List<String> _remarks(WeekSummary week) => [
  if (week.startsWithPart)
    'Your first day was only a part of one, so the years lost count it as a '
        'usual day.',
  if (week.pausedDays > 0)
    'Your lung was paused on ${_days(week.pausedDays)}, which '
        '${week.pausedDays == 1 ? 'does' : 'do'} not count.',
  if (week.livedDays - week.loggedDays case final n when n > 0)
    'Nothing was logged on $n ${n == 1 ? 'day. It counts as a usual one' : 'days. They count as usual ones'}, '
        'or as you answered after days away.',
  if (week.livedDays - week.airDays case final n when n > 0)
    'The air was not measured on ${_days(n)}, so the day '
        'before stands in.',
];

/// Why there is no summary: "Cigarettes were logged on 2 of these 7 days."
String _tooLittle(WeekSummary week) => [
  if (week.pausedDays > 0) 'Your lung was paused on ${_days(week.pausedDays)}.',
  // A pause can be the only reason.
  if (!week.hasLogs && week.loggedDays < week.livedDays)
    'Cigarettes were logged on ${week.loggedDays} of these 7 days.',
  if (!week.hasAir && week.airDays < week.livedDays)
    'There is air data for ${week.airDays} of these 7 days.',
  'That is too little to say how the week went.',
].join(' ');

/// A short look back at each week of the lung that is over (ADR-0048).
class WeekSummaryScreen extends ConsumerStatefulWidget {
  const WeekSummaryScreen({super.key});
  @override
  ConsumerState<WeekSummaryScreen> createState() => _WeekSummaryScreenState();
}

class _WeekSummaryScreenState extends ConsumerState<WeekSummaryScreen> {
  /// The number of the week that is shown, or null for the last one.
  int? _number;

  @override
  void initState() {
    super.initState();
    // Seen now, so Home need not tell of it any more.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.read(appProvider).value?.newWeek case final week?) {
        ref.read(appProvider.notifier).run((s) => s.closeWeek(week.number));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    final lung = app?.lung;
    if (app == null || lung == null) return const Scaffold();
    final weeks = weekSummaries(lung);
    final week =
        weeks.where((w) => w.number == _number).firstOrNull ?? weeks.lastOrNull;
    return Scaffold(
      body: PageBody(
        maxWidth: 560,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: 'Back',
              // A web page can be opened here directly.
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/trends'),
              icon: const Icon(Icons.arrow_back),
            ),
          ),
          const PageTitle('Your week'),
          const SizedBox(height: 8),
          if (week == null)
            Text(
              '${firstWeekLine(lung)}. It says how ${lung.name} changed, how '
              'much came from smoking and from the air, and what helped.',
            )
          else ...[
            _WhichWeek(
              week: week,
              onEarlier: week.number > 1
                  ? () => setState(() => _number = week.number - 1)
                  : null,
              onLater: week.number < weeks.length
                  ? () => setState(() => _number = week.number + 1)
                  : null,
            ),
            const SizedBox(height: 12),
            if (week.isKnown)
              ..._summary(context, app, lung, week)
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(_tooLittle(week)),
                ),
              ),
            if (week.number == weeks.length)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  'The next one comes on ${shortDate(week.to + 1 + WeekSummary.length)}.',
                  textAlign: TextAlign.center,
                ),
              ),
            const SizedBox(height: 16),
            Text(
              'Estimate, not medical advice',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _summary(
    BuildContext context,
    AppSnapshot app,
    Lung lung,
    WeekSummary week,
  ) {
    final theme = Theme.of(context), text = theme.textTheme;
    final before = week.before;
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: DefaultTextStyle.merge(
            textAlign: TextAlign.center,
            child: Column(
              children: [
                SizedBox(
                  height: 150,
                  child: AspectRatio(
                    aspectRatio: lungShape,
                    child: LungCharacter(
                      look: app.look,
                      health: week.end.health,
                      mood: week.end.mood,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${timeSpan(week.yearsLost)} lost',
                  style: text.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Text('at this rate'),
                const SizedBox(height: 12),
                Text(
                  before != null
                      ? '${_change(week, than: 'the week before')}.'
                      : week.number == 1
                      ? 'This was the first week. The next one shows what '
                            'changed.'
                      : 'Too little is known about the week before to compare '
                            'with it.',
                  style: text.titleMedium,
                ),
                if (_reason(week) case final reason?) ...[
                  const SizedBox(height: 4),
                  Text(
                    week.yearsLost > before!.yearsLost &&
                            listEquals(week.causes.more, [WeekCause.air])
                        ? '$reason Bad air is not your doing.'
                        : reason,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Column(
          children: [
            _Fact(
              icon: Icons.smoking_rooms,
              name: 'Smoked',
              value: _inAll(
                week,
                week.smoked,
                prefix: week.guessed ? 'About ' : '',
              ),
              note: _aDay(week, _smoked),
            ),
            _Fact(
              icon: Icons.air,
              name: 'From the air',
              value: _inAll(week, week.air, prefix: 'Like '),
              note: _aDay(week, (w) => count(w.air)),
            ),
            if (week.helped case final help?)
              if (_helpWords(help, week) case (final value, final note))
                _Fact(
                  icon: Icons.favorite_border,
                  name: 'Helped most',
                  value: value,
                  note: note,
                ),
            if (week.bestDay case final day?)
              _Fact(
                icon: Icons.star_border,
                name: 'Best day',
                value: shortDate(day.day),
                note:
                    '${count(day.cigarettes)} smoked and '
                    '${count(day.airDose)} from the air',
              ),
          ],
        ),
      ),
      for (final remark in _remarks(week))
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(remark, style: text.bodySmall),
        ),
      if (weekSummaryCard(app, week) != null)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Builder(
            builder: (button) => FilledButton.tonalIcon(
              onPressed: () => openShare(button, week: week),
              icon: const Icon(Icons.share_outlined),
              label: const Text('Share this week'),
            ),
          ),
        ),
    ];
  }
}

/// Which week it is, between the ways to the weeks before and after it.
class _WhichWeek extends StatelessWidget {
  const _WhichWeek({
    required this.week,
    required this.onEarlier,
    required this.onLater,
  });
  final WeekSummary week;

  /// Null where there is none.
  final VoidCallback? onEarlier;
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: 'The week before',
        onPressed: onEarlier,
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: Column(
          children: [
            Text(
              'Week ${week.number}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(dateSpan(week.from, week.to), textAlign: TextAlign.center),
          ],
        ),
      ),
      IconButton(
        tooltip: 'The week after',
        onPressed: onLater,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.icon,
    required this.name,
    required this.value,
    required this.note,
  });
  final IconData icon;
  final String name;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(icon),
      title: Text(name, style: theme.textTheme.bodySmall),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: theme.textTheme.titleMedium),
          Text(note, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
