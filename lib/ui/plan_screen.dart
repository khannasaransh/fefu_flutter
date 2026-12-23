import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'theme.dart';
import 'trends_screen.dart' show ChartCard, labelSpace, seriesColours;
import 'words.dart';

/// What would help this lung most, and what was agreed for today (ADR-0026).
class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appProvider).value;
    final lung = app?.lung, plan = app?.plan;
    if (app == null || lung == null || plan == null) return const Scaffold();
    final text = Theme.of(context).textTheme;
    Future<void> run(Future<void> Function(AppStore) change) =>
        ref.read(appProvider.notifier).run(change);

    final smokes = plan.options.any((o) => o.action.isSmoking);
    // What is already in the plan is under Today.
    final options = [
      for (final o in plan.options)
        if (o.action == PlanAction.quit && plan.goal == null ||
            !o.action.isSmoking && !plan.choices.also.contains(o.action))
          o,
    ];
    void added() => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('Added to your plan'),
        ),
      );

    return Scaffold(
      body: PageBody(
        children: [
          const PageTitle('Plan'),
          const SizedBox(height: 8),
          Text(_situation(lung.name, plan)),
          if (plan.today.isNotEmpty) ...[
            const SectionTitle('Today'),
            Card(
              child: Column(
                children: [
                  for (final (i, step) in plan.today.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    if (step.action.isSmoking)
                      _SmokingStep(
                        state: step.state,
                        plan: plan,
                        logged: lung.today.logged,
                        onStop: () => run((s) => s.planSmoking(null)),
                      )
                    else
                      _StepTile(
                        step: step,
                        onTick: (done) => run(
                          (s) => step.action == PlanAction.mask
                              ? s.setN95(done)
                              : s.updateHabits(purifier: done),
                        ),
                        onRemove: () =>
                            run((s) => s.planAlso(step.action, false)),
                      ),
                  ],
                ],
              ),
            ),
          ],
          if (plan.cleanestHour case final hour?) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.air),
                title: Text(
                  'Cleanest air: ${_clock(hour)} to ${_clock(hour + 3)}',
                ),
                subtitle: const Text(
                  'The best time today to go out or open the windows',
                ),
              ),
            ),
          ],
          if (plan.withPlan case final then?) ...[
            SectionTitle('${lung.name} in $planDays days'),
            _ForecastChart(now: plan.asNow, then: then),
          ],
          if (options.isNotEmpty || plan.today.isEmpty) ...[
            const SectionTitle('What would help most in $planDays days'),
            if (options.isEmpty)
              Text(
                'You are already doing well. Nothing here would make a real '
                'difference to ${lung.name}.',
              ),
            // The biggest gain first.
            for (final (i, o) in options.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              if (o.action.isSmoking)
                _SmokingCard(
                  plan: plan,
                  quit: o,
                  onChoose: (goal) {
                    run((s) => s.planSmoking(goal));
                    added();
                  },
                )
              else
                _OptionTile(
                  option: o,
                  onAdd: () {
                    run((s) => s.planAlso(o.action, true));
                    added();
                  },
                ),
            ],
          ],
          const SectionTitle('Good to know'),
          Card(
            child: Column(
              children: [
                if (smokes || plan.goal != null) ...[
                  ListTile(
                    leading: const Icon(Icons.support_agent),
                    title: const Text('Help with stopping'),
                    subtitle: Text(
                      '${quitline(app.place?.country)}\n'
                      'Support and medicine both raise your chances. Ask a '
                      'doctor or pharmacist what suits you.',
                    ),
                  ),
                  const Divider(height: 1),
                ],
                ExpansionTile(
                  leading: const Icon(Icons.favorite_outline),
                  title: const Text('For your own lungs'),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final tip in const [
                      'Stay active. When the air is bad, exercise indoors.',
                      'Keep your home and car smoke-free, whoever is smoking.',
                      'Take the flu and pneumonia vaccines you are offered.',
                      'See a doctor about a cough that does not go away, '
                          'coughing up blood, or getting out of breath easily.',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 8,
                          children: [
                            const Text('•'),
                            Expanded(child: Text(tip)),
                          ],
                        ),
                      ),
                    Text('${lung.name} does not react to these, but you do.'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Estimate, not medical advice',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

String _clock(int hour) => '${'$hour'.padLeft(2, '0')}:00';

String _situation(String name, LungPlan plan) {
  if (plan.smoked == 0) {
    return plan.air < 1
        ? '$name’s air is clean: it does less harm than one cigarette a day.'
        : 'All of $name’s harm comes from the air: about '
              '${cigarettes(plan.air).replaceFirst('≈ ', '')} a day.';
  }
  final n = count(plan.smoked);
  return '${plan.goal == null ? 'A usual day' : 'A usual day before the plan'}: '
      '$n ${n == '1' ? 'cigarette' : 'cigarettes'} smoked, and air as harmful '
      'as ${plan.air.toStringAsFixed(1)} more.'
      '${plan.withPlan == null ? ' At this rate, $name’s health will be '
                '${plan.asNow.health.last.round()} of 100 in $planDays days.' : ''}';
}

String? _progress(LungPlan plan) {
  if (plan.goal == null) return null;
  if (plan.smokeFreeDays > 1) {
    return '${plan.smokeFreeDays} days smoke-free in a row.';
  }
  return plan.loggedDays == 0
      ? null
      : 'Within the limit on ${plan.keptDays} of ${plan.loggedDays} logged '
            '${plan.loggedDays == 1 ? 'day' : 'days'}.';
}

/// The limits of cutting down, week by week: "8, 6, 4, 2, 0".
String _schedule(int from) {
  final limits = PlanChoices(goal: PlanAction.cutDown, from: from);
  return [
    for (var w = 0; w <= cutDownWeeks; w++) '${limits.limitOn(w * 7)}',
  ].join(', ');
}

class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.step,
    required this.onTick,
    required this.onRemove,
  });
  final ({PlanAction action, PlanStepState state}) step;
  final ValueChanged<bool> onTick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => CheckboxListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    controlAffinity: ListTileControlAffinity.leading,
    value: step.state == PlanStepState.done,
    onChanged: (on) => onTick(on ?? false),
    title: Text(
      step.action == PlanAction.mask
          ? 'Wear an N95 outside'
          : 'Get an air purifier for home',
    ),
    secondary: IconButton(
      tooltip: 'Remove from plan',
      onPressed: onRemove,
      icon: const Icon(Icons.close, size: 20),
    ),
  );
}

/// Today's limit, how it is going, and the goal behind it.
class _SmokingStep extends StatelessWidget {
  const _SmokingStep({
    required this.state,
    required this.plan,
    required this.logged,
    required this.onStop,
  });
  final PlanStepState state;
  final LungPlan plan;
  final int? logged;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    final limit = plan.limitToday!, since = shortDate(plan.choices.startDay);
    final (icon, colour) = switch (state) {
      PlanStepState.done => (Icons.check_circle, scheme.primary),
      PlanStepState.missed => (Icons.error_outline, scheme.error),
      PlanStepState.open => (Icons.radio_button_unchecked, null),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          leading: Icon(icon, color: colour),
          title: Text(limit == 0 ? 'Stay smoke-free' : 'Smoke $limit or fewer'),
          subtitle: Text(
            state == PlanStepState.missed
                ? '$logged so far. A slip does not undo the plan: every one '
                      'you skip from here still counts.'
                : logged == null
                ? 'Nothing logged yet'
                : '$logged so far',
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            [
              plan.goal == PlanAction.quit
                  ? 'No cigarettes since $since.'
                  : 'At most ${_schedule(plan.choices.from)} a day, a week at '
                        'a time, from $since.',
              ?_progress(plan),
            ].join(' '),
            style: theme.textTheme.bodySmall,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: TextButton(
            onPressed: onStop,
            child: const Text('Stop this goal'),
          ),
        ),
      ],
    );
  }
}

/// What an action would add in [planDays] days.
class _Gains extends StatelessWidget {
  const _Gains(this.option);
  final PlanOption option;

  @override
  Widget build(BuildContext context) => Text(
    '+${option.healthGain.round()} health · '
    '+${option.yearsGain.toStringAsFixed(1)} years lifespan',
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.primary,
      fontWeight: FontWeight.w600,
    ),
  );
}

class _SmokingCard extends StatelessWidget {
  const _SmokingCard({
    required this.plan,
    required this.quit,
    required this.onChoose,
  });
  final LungPlan plan;
  final PlanOption quit;
  final ValueChanged<PlanAction> onChoose;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Stop smoking', style: text.titleMedium),
            const SizedBox(height: 4),
            _Gains(quit),
            const SizedBox(height: 12),
            const Text('Both ways work about equally well. Pick one:'),
            const SizedBox(height: 12),
            // Equals, so they look the same (ADR-0026).
            FilledButton(
              onPressed: () => onChoose(PlanAction.quit),
              child: const Text('Stop from today'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => onChoose(PlanAction.cutDown),
              child: const Text('Cut down over 4 weeks'),
            ),
            const SizedBox(height: 8),
            Text(
              'Cutting down: at most '
              '${_schedule(max(1, plan.smoked.round()))} a day, a week at a '
              'time.',
              style: text.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.option, required this.onAdd});
  final PlanOption option;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(
        option.action == PlanAction.mask
            ? 'Wear an N95 when you go out'
            : 'Run an air purifier at home',
      ),
      subtitle: _Gains(option),
      trailing: IconButton.filledTonal(
        tooltip: 'Add to plan',
        onPressed: onAdd,
        icon: const Icon(Icons.add),
      ),
      onTap: onAdd,
    ),
  );
}

class _ForecastChart extends StatelessWidget {
  const _ForecastChart({required this.now, required this.then});
  final Forecast now;
  final Forecast then;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    final colours = seriesColours(context);
    final lines = [
      ('With your plan', then.health, colours.air),
      ('If nothing changes', now.health, colours.smoked),
    ];
    Widget label(double v, TitleMeta meta) => SideTitleWidget(
      meta: meta,
      child: Text(
        '${v.round()}',
        style: theme.textTheme.bodySmall,
        softWrap: false,
      ),
    );
    return ChartCard(
      title: 'Health ${then.health.last.round()} of 100 with your plan',
      note: '${now.health.last.round()} if nothing changes',
      legend: [for (final l in lines) (l.$1, l.$3)],
      height: 170,
      chart: LineChart(
        LineChartData(
          minY: 0,
          maxY: 100,
          minX: 0,
          maxX: planDays.toDouble(),
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: 25,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: scheme.outlineVariant, strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: labelSpace(context, 36),
                interval: 25,
                getTitlesWidget: label,
              ),
            ),
            bottomTitles: AxisTitles(
              axisNameSize: labelSpace(context, 16),
              axisNameWidget: Text(
                'Days from now',
                style: theme.textTheme.bodySmall,
              ),
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: labelSpace(context, 26),
                interval: 10,
                getTitlesWidget: label,
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipColor: (_) => scheme.inverseSurface,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem(
                    '${lines[s.barIndex].$1}: ${s.y.round()}',
                    TextStyle(color: scheme.onInverseSurface),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            for (final (_, health, colour) in lines)
              LineChartBarData(
                spots: [
                  for (final (i, h) in health.indexed) FlSpot(i.toDouble(), h),
                ],
                color: colour,
                barWidth: 2,
                dotData: FlDotData(
                  checkToShowDot: (spot, _) => spot.x == planDays,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
