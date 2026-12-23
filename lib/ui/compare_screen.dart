import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app_controller.dart';
import '../data/app_state.dart';
import '../data/comparison.dart';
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
/// amount (ADR-0032).
class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({super.key});
  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  /// Null until the user picks an amount.
  int? _perDay;

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    final lung = app?.lung;
    if (app == null || lung == null) return const Scaffold();
    final theme = Theme.of(context);
    final name = lung.name;
    final comparison = compareSmoking(lung, perDay: _perDay);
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
              'how it would be if you smoked a different amount.',
            ),
          ] else ...[
            Text(
              '$name’s own days since ${shortDate(comparison.bornDay)}, with '
              'only the cigarettes changed.',
            ),
            const SizedBox(height: 16),
            _AmountPicker(
              perDay: comparison.other.smoked.round(),
              onPick: (n) => setState(() => _perDay = n),
            ),
            const SizedBox(height: 12),
            _BothLungs(comparison: comparison, look: app.look),
            const SizedBox(height: 16),
            Text(
              _outcome(name, comparison),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            _HealthSinceBirth(comparison),
            const SizedBox(height: 20),
            Text(
              '$name’s health here can differ from the home screen. Today is '
              'left out until it is over, and so are infections, because they '
              'are chance. They strike weak lungs more often, so smoking a lot '
              'would really do more harm than this.',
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

/// "With 5 a day", or "Without cigarettes".
String _with(Comparison c) => c.other.smoked == 0
    ? 'Without cigarettes'
    : 'With ${count(c.other.smoked)} a day';

/// What the other amount would have done, in the same plain words whichever
/// way it goes. Counts from the figures as shown, so that they add up.
String _outcome(String name, Comparison c) {
  if (c.other.diedDay case final day?) {
    return '${_with(c)}, $name would have died on ${longDate(day)}, at the '
        'age of ${c.other.lifespan.toStringAsFixed(1)}.';
  }
  if (c.real.diedDay != null) return '${_with(c)}, $name would be alive.';
  final points = c.other.health.last.round() - c.real.health.last.round();
  final tenths =
      (c.other.lifespan * 10).round() - (c.real.lifespan * 10).round();
  final parts = [
    if (points != 0)
      'health would be ${points.abs()} ${points.abs() == 1 ? 'point' : 'points'}'
          ' ${points > 0 ? 'higher' : 'lower'}',
    if (tenths != 0)
      '${points == 0 ? 'lifespan would be' : 'its lifespan'} '
          '${(tenths.abs() / 10).toStringAsFixed(1)} years '
          '${tenths > 0 ? 'longer' : 'shorter'}',
  ];
  return parts.isEmpty
      ? '${_with(c)}, $name would be about the same.'
      : '${_with(c)}, $name’s ${parts.join(' and ')}.';
}

class _AmountPicker extends StatelessWidget {
  const _AmountPicker({required this.perDay, required this.onPick});
  final int perDay;
  final ValueChanged<int> onPick;

  Future<void> _type(BuildContext context) async {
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
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('Cigarettes a day'),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton.filledTonal(
                tooltip: 'One less a day',
                onPressed: perDay > 0 ? () => onPick(perDay - 1) : null,
                icon: const Icon(Icons.remove),
              ),
              Tooltip(
                message: 'Type an amount',
                child: TextButton(
                  onPressed: () => _type(context),
                  child: Text(
                    '$perDay',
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
        ],
      ),
    ),
  );
}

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
    final colours = _colours(context), smoked = comparison.real.smoked;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Expanded(
            child: _LungCard(
              title: _reality,
              // An average, so the same number every day can differ a little.
              amount: smoked == 0 ? '0 a day' : '≈ ${count(smoked)} a day',
              lung: comparison.real,
              colour: colours.real,
              look: look,
            ),
          ),
          Expanded(
            child: _LungCard(
              title: 'What if',
              amount: '${count(comparison.other.smoked)} a day',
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
    required this.lung,
    required this.colour,
    required this.look,
  });
  final String title;
  final String amount;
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
              const SizedBox(height: 8),
              if (died == null) ...[
                CountingText(
                  lung.health.last,
                  (v) => '${v.round()}',
                  style: text.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text('health of 100', style: quiet),
                const SizedBox(height: 8),
                CountingText(
                  lung.lifespan,
                  (v) => '${v.toStringAsFixed(1)} years',
                  style: text.titleMedium,
                ),
                Text('projected lifespan', style: quiet),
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

class _HealthSinceBirth extends StatelessWidget {
  const _HealthSinceBirth(this.comparison);
  final Comparison comparison;

  @override
  Widget build(BuildContext context) {
    final c = comparison, colours = _colours(context);
    final lines = [
      HealthLine(_reality, c.real.health, colours.real),
      HealthLine(_with(c), c.other.health, colours.other, imagined: true),
    ];
    final days = lines.map((l) => l.health.length - 1).reduce(max);
    return ChartCard(
      title: 'Health since birth',
      note: 'Up to the start of today',
      legend: [for (final l in lines) (l.name, l.colour)],
      chart: HealthChart(
        lines: lines,
        days: days,
        every: max(1, (days / labelsThatFit(context, 4)).ceil()),
        // The end of one day is the start of the next.
        dayName: (i) => shortDate(c.bornDay + i),
      ),
    );
  }
}
