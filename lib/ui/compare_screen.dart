import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app_controller.dart';
import '../data/app_state.dart';
import '../data/comparison.dart';
import 'city_picker.dart';
import 'health_chart.dart';
import 'lung_character.dart';
import 'motion.dart';
import 'number_dialog.dart';
import 'theme.dart';
import 'trends_screen.dart' show ChartCard, labelsThatFit, seriesColours;
import 'words.dart';

/// As for every other number of cigarettes in the app.
const _most = 999;

/// The lung beside the one it would be, had its owner smoked a different
/// amount or lived in another city (ADR-0032).
class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({super.key});
  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  /// Null until the user picks an amount.
  int? _perDay;

  /// The city compared with. It stays while another one is being loaded.
  CityAir? _city;

  /// The city picked last.
  Place? _asked;
  var _busy = false;
  String? _problem;

  Future<void> _pickCity() async {
    final place = await askCity(context, title: 'What if I lived in');
    if (place != null && mounted) await _load(place);
  }

  Future<void> _load(Place place) async {
    setState(() {
      _asked = place;
      _busy = true;
      _problem = null;
    });
    final app = ref.read(appProvider.notifier);
    Lung? lung() => ref.read(appProvider).value?.lung;
    CityAir? city;
    String? problem;
    try {
      city = CityAir(
        place,
        await ref.read(servicesProvider).store.pm25In(place),
      );
      if (city.pm25ByDay.isEmpty) {
        problem = 'There is no air data for ${place.shortLabel} in these days.';
      } else if (mounted && city.startsFor(lung()!) == null) {
        await app.refresh();
        if (mounted && city.startsFor(lung()!) == null) {
          problem =
              'There is no air data yet for ${lung()!.name}’s own days, so '
              '${place.shortLabel} cannot be compared.';
        }
      }
    } on Exception {
      problem =
          'The air in ${place.shortLabel} could not be loaded. Check your '
          'connection.';
    }
    // Another city may have been picked meanwhile, or none.
    if (!mounted || _asked != place) return;
    setState(() {
      _busy = false;
      _problem = problem;
      if (problem == null) _city = city;
    });
  }

  void _ownAir() => setState(() {
    _asked = _city = _problem = null;
    _busy = false;
  });

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    final lung = app?.lung;
    if (app == null || lung == null) return const Scaffold();
    final theme = Theme.of(context);
    final name = lung.name;
    final comparison = compare(lung, perDay: _perDay, city: _city);
    return Scaffold(
      body: PageBody(
        maxWidth: 640,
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
          const PageTitle('What if?'),
          const SizedBox(height: 8),
          if (comparison == null) ...[
            const SizedBox(height: 12),
            Text('Come back tomorrow', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              '$name was born today. Once its first day is over, you can see '
              'how it would be if you smoked a different amount, or lived in '
              'another city.',
            ),
          ] else ...[
            Text(
              '$name’s own days since ${shortDate(comparison.bornDay)}, with '
              'only the ${_changed(comparison)} changed.',
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _AmountPicker(
                      comparison: comparison,
                      onPick: (n) => setState(() => _perDay = n),
                    ),
                    const Divider(endIndent: 8),
                    _CityChoice(
                      city: _city?.place,
                      onPick: _pickCity,
                      onClear: _ownAir,
                    ),
                    if (_busy)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(0, 8, 8, 8),
                        child: LinearProgressIndicator(),
                      ),
                    if (_problem case final problem?)
                      _Problem(problem, onRetry: () => _load(_asked!)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _BothLungs(comparison: comparison, look: app.look),
            const SizedBox(height: 16),
            Text(
              _outcome(name, comparison),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (comparison.air case final air?
                when air.from > comparison.bornDay)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Life in ${air.city.shortLabel} starts on '
                  '${longDate(air.from)}, as far back as the air data goes. '
                  'Before that, both lungs breathe the air as it was.',
                  textAlign: TextAlign.center,
                ),
              ),
            const SizedBox(height: 16),
            _YearsDayByDay(comparison),
            const SizedBox(height: 20),
            Text(
              'This can differ a little from the home screen, because today is '
              'left out until it is over. Infections are left out too, because '
              'they are chance. They strike weak lungs more often, so a lot of '
              'smoke or dirty air would really do more harm than this.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(
              'Estimate, not medical advice',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _changed(Comparison c) => switch ((c.air, c.perDay)) {
  (null, _) => 'cigarettes',
  (_, null) => 'air',
  _ => 'air and the cigarettes',
};

/// "With 5 a day", "Without cigarettes", "In Oslo" or "In Oslo with 5 a day".
String _with(Comparison c) {
  final amount = switch (c.perDay) {
    null => null,
    0 => 'without cigarettes',
    final n => 'with $n a day',
  };
  final words = [
    if (c.air case final air?) 'in ${air.city.shortLabel}',
    ?amount,
  ].join(' ');
  return words[0].toUpperCase() + words.substring(1);
}

/// What the change would have done, in the same plain words whichever
/// way it goes. Counts from the figures as shown, so that they add up.
String _outcome(String name, Comparison c) {
  if (c.other.diedDay case final day?) {
    return '${_with(c)}, $name would have died on ${longDate(day)}, at the '
        'age of ${c.other.lifespan.toStringAsFixed(1)}.';
  }
  if (c.real.diedDay != null) return '${_with(c)}, $name would be alive.';
  final more =
      roundedYears(c.other.yearsLost.last) -
      roundedYears(c.real.yearsLost.last);
  if ((more * 12).round() != 0) {
    return '${_with(c)}, $name would lose ${timeSpan(more.abs())} '
        '${more > 0 ? 'more' : 'less'}.';
  }
  // After a clean week the lungs can still look different.
  final points = c.other.health.last.round() - c.real.health.last.round();
  return points == 0
      ? '${_with(c)}, $name would be about the same.'
      : '${_with(c)}, $name would lose about as much time, but its health '
            'would be ${points.abs()} ${points.abs() == 1 ? 'point' : 'points'} '
            '${points > 0 ? 'higher' : 'lower'}.';
}

/// A choice with its name before it, or above it where there is no room.
class _Choice extends StatelessWidget {
  const _Choice(this.name, {required this.children});
  final String name;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(name),
      Row(mainAxisSize: MainAxisSize.min, children: children),
    ],
  );
}

class _AmountPicker extends StatelessWidget {
  const _AmountPicker({required this.comparison, required this.onPick});
  final Comparison comparison;

  /// Null is for as many as were smoked.
  final ValueChanged<int?> onPick;

  Future<void> _type(BuildContext context, int perDay) async {
    final n = await askNumber(
      context,
      title: 'What if I smoked',
      label: 'Cigarettes a day',
      initial: perDay,
      max: _most,
    );
    if (n != null) onPick(n);
  }

  @override
  Widget build(BuildContext context) {
    final picked = comparison.perDay;
    final smoked = comparison.real.smoked, perDay = picked ?? smoked.round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Choice(
          'Cigarettes a day',
          children: [
            IconButton.filledTonal(
              tooltip: 'One less a day',
              onPressed: perDay > 0 ? () => onPick(perDay - 1) : null,
              icon: const Icon(Icons.remove),
            ),
            Tooltip(
              message: 'Type an amount',
              child: TextButton(
                onPressed: () => _type(context, perDay),
                child: Text(
                  picked == null ? _average(smoked) : '$picked',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'One more a day',
              onPressed: perDay < _most ? () => onPick(perDay + 1) : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        // With the same air too, there would be nothing to compare.
        if (comparison.air != null && picked != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => onPick(null),
              child: const Text('Use what I smoked'),
            ),
          ),
      ],
    );
  }
}

class _CityChoice extends StatelessWidget {
  const _CityChoice({
    required this.city,
    required this.onPick,
    required this.onClear,
  });
  final Place? city;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Text('City'),
      const SizedBox(width: 12),
      Expanded(
        child: Align(
          alignment: Alignment.centerRight,
          child: Tooltip(
            message: 'Pick another city',
            child: TextButton.icon(
              onPressed: onPick,
              icon: const Icon(Icons.location_city),
              label: Text(city?.shortLabel ?? 'Pick a city'),
            ),
          ),
        ),
      ),
      if (city != null)
        IconButton(
          tooltip: 'Back to my own air',
          onPressed: onClear,
          icon: const Icon(Icons.close),
        ),
    ],
  );
}

class _Problem extends StatelessWidget {
  const _Problem(this.text, {required this.onRetry});
  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 4, right: 8),
        child: Text(text),
      ),
      TextButton(onPressed: onRetry, child: const Text('Try again')),
    ],
  );
}

/// An average, so the same number every day can differ a little.
String _average(double smoked) => smoked == 0 ? '0' : '≈ ${count(smoked)}';

/// "Delhi", "Delhi and Goa" or "Delhi and elsewhere".
String _places(List<String> names) => switch (names) {
  [final one] => one,
  [final one, final two] => '$one and $two',
  [final most, ...] => '$most and elsewhere',
  [] => '',
};

/// The colours of the two lungs. The same as in the forecast on Plan: orange
/// for how things are, blue for how they could be.
({Color real, Color other}) _colours(BuildContext context) {
  final c = seriesColours(context);
  return (real: c.smoked, other: c.air);
}

const _reality = 'As it was';

class _BothLungs extends StatelessWidget {
  const _BothLungs({required this.comparison, required this.look});
  final Comparison comparison;
  final CharacterLook look;

  @override
  Widget build(BuildContext context) {
    final colours = _colours(context), air = comparison.air;
    final smoked = _average(comparison.real.smoked);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Expanded(
            child: _LungCard(
              title: _reality,
              amount: '$smoked a day',
              place: air == null ? null : _places(air.ownPlaces),
              pm25: air?.own,
              lung: comparison.real,
              colour: colours.real,
              look: look,
            ),
          ),
          Expanded(
            child: _LungCard(
              title: 'What if',
              amount: '${comparison.perDay ?? smoked} a day',
              place: air?.city.shortLabel,
              pm25: air?.other,
              lung: comparison.other,
              colour: colours.other,
              look: look,
            ),
          ),
        ],
      ),
    );
  }
}

class _LungCard extends StatelessWidget {
  const _LungCard({
    required this.title,
    required this.amount,
    required this.place,
    required this.pm25,
    required this.lung,
    required this.colour,
    required this.look,
  });
  final String title;
  final String amount;

  /// Null, like [pm25], when both lungs breathe the same air.
  final String? place;
  final double? pm25;
  final Replay lung;
  final Color colour;
  final CharacterLook look;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), text = theme.textTheme;
    final quiet = text.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final died = lung.diedDay;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: DefaultTextStyle.merge(
          textAlign: TextAlign.center,
          child: Column(
            children: [
              // First, so that both lungs are level however long the words get.
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 170),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Opacity(
                    opacity: died == null ? 1 : 0.35,
                    child: LungCharacter(
                      look: look,
                      health: lung.health.last,
                      mood: lung.end.mood,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(title, style: text.titleMedium),
              Text(amount, style: quiet),
              if (place case final place?) Text(place, style: quiet),
              if (pm25 case final pm25?)
                Text('${count(pm25)} µg/m³ of PM2.5', style: quiet),
              const SizedBox(height: 8),
              if (died == null) ...[
                CountingText(
                  lung.yearsLost.last,
                  timeSpan,
                  style: text.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text('lost at this rate', style: quiet),
              ] else ...[
                Text('Died ${longDate(died)}', style: text.titleMedium),
                Text(
                  'at the age of ${lung.lifespan.toStringAsFixed(1)}',
                  style: quiet,
                ),
              ],
              const SizedBox(height: 10),
              // Ties it to its line in the chart.
              Container(
                width: 28,
                height: 4,
                decoration: BoxDecoration(
                  color: colour,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _YearsDayByDay extends StatelessWidget {
  const _YearsDayByDay(this.comparison);
  final Comparison comparison;

  @override
  Widget build(BuildContext context) {
    final c = comparison, colours = _colours(context);
    final lines = [
      YearsLine(_reality, c.real.yearsLost, colours.real),
      YearsLine(_with(c), c.other.yearsLost, colours.other, imagined: true),
    ];
    final days = lines.map((l) => l.years.length - 1).reduce(max);
    return ChartCard(
      title: 'Years lost, day by day',
      note: 'At the rate of each day, up to the start of today',
      legend: [for (final l in lines) (l.name, l.colour)],
      chart: YearsChart(
        lines: lines,
        days: days,
        every: max(1, (days / labelsThatFit(context, 4)).ceil()),
        // The end of one day is the start of the next.
        dayName: (i) => shortDate(c.bornDay + i),
      ),
    );
  }
}
