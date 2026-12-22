import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'theme.dart';
import 'trends_screen.dart' show Legend, labelSpace, seriesColours;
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

    PlanOption? option(PlanAction a) =>
        plan.options.where((o) => o.action == a).firstOrNull;
    final smoking = option(PlanAction.quit);
    final others = [
      for (final o in plan.options)
        if (!o.action.isSmoking) o,
    ];
    final smokingCard = smoking == null
        ? null
        : _SmokingCard(
            name: lung.name,
            plan: plan,
            quit: smoking,
            onChoose: (goal) => run((s) => s.planSmoking(goal)),
          );

    Widget header(String title) => Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 8),
      child: Text(title, style: text.titleMedium),
    );

    return Scaffold(
      body: PageBody(
        children: [
          Text('Plan', style: text.headlineMedium),
          const SizedBox(height: 4),
          Text(_situation(lung.name, plan)),
          if (plan.today.isNotEmpty) ...[
            header('Today'),
            for (final step in plan.today)
              _StepTile(
                step: step,
                plan: plan,
                logged: lung.today.logged,
                onTick: (done) => run(
                  (s) => step.action == PlanAction.mask
                      ? s.setN95(done)
                      : s.updateHabits(purifier: done),
                ),
              ),
            if (_progress(plan) case final line?)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(line),
              ),
          ],
          header('${lung.name} in $planDays days'),
          _ForecastChart(plan: plan),
          if (plan.cleanestHour case final hour?) ...[
            header('Cleanest air today'),
            Text(
              'About ${_clock(hour)} to ${_clock(hour + 3)}. If you are going '
              'out or opening the windows, that is the best time.',
            ),
          ],
          header('What would help most'),
          if (plan.options.isEmpty)
            Text(
              'You are already doing well. Nothing here would make a real '
              'difference to ${lung.name}.',
            )
          else ...[
            // The biggest gain first.
            if (smokingCard != null && plan.options.first.action.isSmoking) ...[
              smokingCard,
              const SizedBox(height: 12),
            ],
            for (final o in others) ...[
              _OptionTile(
                option: o,
                chosen: plan.choices.also.contains(o.action),
                onChoose: (on) => run((s) => s.planAlso(o.action, on)),
              ),
              const SizedBox(height: 12),
            ],
            if (smokingCard != null && !plan.options.first.action.isSmoking)
              smokingCard,
          ],
          if (smoking != null || plan.goal != null) ...[
            header('Help with stopping'),
            Text(
              'Support and stop-smoking medicine both raise your chances. A '
              'doctor or pharmacist can tell you which medicine suits you.',
            ),
            const SizedBox(height: 8),
            Text(quitline(app.place?.country)),
          ],
          header('For your own lungs'),
          for (final tip in const [
            'Stay active. When the air is bad, exercise indoors.',
            'Keep your home and car smoke-free, whoever is smoking.',
            'Take the flu and pneumonia vaccines you are offered.',
            'See a doctor about a cough that does not go away, coughing up '
                'blood, or getting out of breath easily.',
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
          const SizedBox(height: 24),
          Text(
            'Estimate, not medical advice.',
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

String _clock(int hour) => '${'$hour'.padLeft(2, '0')}:00';

String _count(double n) =>
    n < 10 && n != n.roundToDouble() ? n.toStringAsFixed(1) : '${n.round()}';

String _situation(String name, LungPlan plan) {
  if (plan.smoked == 0) {
    return plan.air < 1
        ? '$name’s air is clean: it does less harm than one cigarette a day.'
        : 'All of $name’s harm comes from the air: about '
              '${cigarettes(plan.air).replaceFirst('≈ ', '')} a day.';
  }
  final n = _count(plan.smoked);
  return '$name’s ${plan.goal == null ? 'usual day' : 'usual day before the plan'}: '
      '$n ${n == '1' ? 'cigarette' : 'cigarettes'} smoked, and air as harmful '
      'as ${plan.air.toStringAsFixed(1)} more. '
      '${plan.smoked >= plan.air ? 'Smoking' : 'The air'} does the most harm.';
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

String _gain(PlanOption o) =>
    '+${o.healthGain.round()} health in $planDays days, '
    '+${o.yearsGain.toStringAsFixed(1)} years of lifespan at that rate';

class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.step,
    required this.plan,
    required this.logged,
    required this.onTick,
  });
  final ({PlanAction action, PlanStepState state}) step;
  final LungPlan plan;
  final int? logged;
  final ValueChanged<bool> onTick;

  @override
  Widget build(BuildContext context) {
    final done = step.state == PlanStepState.done;
    if (!step.action.isSmoking) {
      return CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: done,
        onChanged: (on) => onTick(on ?? false),
        title: Text(
          step.action == PlanAction.mask
              ? 'Wear an N95 outside'
              : 'Get an air purifier for home',
        ),
      );
    }
    final limit = plan.limitToday!, scheme = Theme.of(context).colorScheme;
    final missed = step.state == PlanStepState.missed;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: Icon(
        done
            ? Icons.check_circle
            : missed
            ? Icons.error_outline
            : Icons.radio_button_unchecked,
        color: done
            ? scheme.primary
            : missed
            ? scheme.error
            : null,
      ),
      title: Text(limit == 0 ? 'Stay smoke-free' : 'Smoke $limit or fewer'),
      subtitle: Text(
        missed
            ? '$logged so far. A slip does not undo the plan: every one you '
                  'skip from here still counts.'
            : logged == null
            ? 'Nothing logged yet'
            : '$logged so far',
      ),
    );
  }
}

class _SmokingCard extends StatelessWidget {
  const _SmokingCard({
    required this.name,
    required this.plan,
    required this.quit,
    required this.onChoose,
  });
  final String name;
  final LungPlan plan;
  final PlanOption quit;
  final ValueChanged<PlanAction?> onChoose;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme, goal = plan.goal;
    final limits = PlanChoices(
      goal: PlanAction.cutDown,
      from: max(1, plan.smoked.round()),
    );
    final schedule = [
      for (var w = 0; w <= cutDownWeeks; w++) '${limits.limitOn(w * 7)}',
    ].join(', ');
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Stop smoking', style: text.titleMedium),
            const SizedBox(height: 4),
            Text(_gain(quit)),
            const SizedBox(height: 12),
            if (goal == null) ...[
              const Text(
                'Stopping at once and cutting down first work about equally '
                'well. Pick the one you can see yourself doing.',
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => onChoose(PlanAction.quit),
                child: const Text('Stop from today'),
              ),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: () => onChoose(PlanAction.cutDown),
                child: const Text('Cut down over 4 weeks'),
              ),
              const SizedBox(height: 8),
              Text(
                'Cutting down means at most $schedule a day, a week at a time.',
                style: text.bodySmall,
              ),
            ] else ...[
              Text(
                goal == PlanAction.quit
                    ? 'Your goal: no cigarettes since '
                          '${shortDate(plan.choices.startDay)}.'
                    : 'Your goal: at most $schedule a day, a week at a time, '
                          'from ${shortDate(plan.choices.startDay)}.',
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => onChoose(null),
                  child: const Text('Stop this goal'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.option,
    required this.chosen,
    required this.onChoose,
  });
  final PlanOption option;
  final bool chosen;
  final ValueChanged<bool> onChoose;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: SwitchListTile(
      title: Text(
        option.action == PlanAction.mask
            ? 'Wear an N95 when you go out'
            : 'Run an air purifier at home',
      ),
      subtitle: Text(_gain(option)),
      value: chosen,
      onChanged: onChoose,
    ),
  );
}

class _ForecastChart extends StatelessWidget {
  const _ForecastChart({required this.plan});
  final LungPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    final colours = seriesColours(context);
    final now = plan.asNow, then = plan.withPlan;
    final lines = [
      if (then != null) ('With your plan', then.health, colours.air),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          then == null
              ? 'Health ${now.health.last.round()} of 100 if nothing changes.'
              : 'Health ${then.health.last.round()} of 100 with your plan, '
                    '${now.health.last.round()} if nothing changes.',
        ),
        if (lines.length > 1) ...[
          const SizedBox(height: 8),
          Legend([for (final l in lines) (l.$1, l.$3)]),
        ],
        const SizedBox(height: 16),
        SizedBox(
          height: 170,
          child: LineChart(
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
                      for (final (i, h) in health.indexed)
                        FlSpot(i.toDouble(), h),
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
        ),
      ],
    );
  }
}
