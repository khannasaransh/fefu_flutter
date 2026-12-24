import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'breathe_screen.dart';
import 'health_chart.dart';
import 'theme.dart';
import 'trends_screen.dart' show ChartCard, seriesColours;
import 'week_card.dart';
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
    // What is already in the plan has a place of its own.
    final quit = plan.goal == null
        ? plan.options.where((o) => o.action == PlanAction.quit).firstOrNull
        : null;
    final week = plan.week;
    // Nor is the step of the week said twice.
    final shown = (week.running?.step ?? week.next)?.kind;
    final options = [
      for (final o in plan.options)
        if (!o.action.isSmoking &&
            !plan.choices.also.contains(o.action) &&
            o.action.step != shown)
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

    Future<void> pickStopDay() async {
      final today = lung.today.day;
      final picked = await showDatePicker(
        context: context,
        helpText: 'Pick your stop day',
        firstDate: dayStart(today + 1),
        initialDate: dayStart(plan.stopDay ?? today + 7),
        lastDate: dayStart(today + longestWait),
      );
      if (picked == null) return;
      await run((s) => s.planSmoking(PlanAction.quit, on: dayOf(picked)));
    }

    void start(WeekStep step) => run((s) => s.acceptStep(step));
    final offer = week.next == null
        ? null
        : StepOffer(week: week, name: lung.name, onStart: start);
    final stopping = quit == null
        ? null
        : _SmokingCard(
            plan: plan,
            quit: quit,
            onChoose: (goal) {
              run((s) => s.planSmoking(goal));
              added();
            },
            onPickDay: pickStopDay,
            onNotYet: week.askStopDay
                ? () => run((s) => s.postponeStopDay())
                : null,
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
          if (plan.stopDay case final day?) ...[
            const SectionTitle('Your stop day'),
            _StopDayCard(
              day: day,
              daysLeft: day - lung.today.day,
              onStopToday: () => run((s) => s.planSmoking(PlanAction.quit)),
              onChange: pickStopDay,
              onRemove: () => run((s) => s.planSmoking(null)),
            ),
          ],
          if (week.ended != null) ...[
            const SectionTitle('How your week went'),
            StepOutcome(week.ended!),
          ],
          // Stopping comes before a new step. Only one in progress is above it,
          // unless it is time to ask again.
          if (stopping != null && week.askStopDay) ...[
            const SectionTitle('Is it time to pick a day to stop?'),
            stopping,
          ],
          if (week.running != null) ...[
            const SectionTitle('This week'),
            StepProgress(
              lung: lung,
              week: week,
              onStart: start,
              onDrop: () => run((s) => s.dropStep()),
              onMask: (on) => run((s) => s.setN95(on)),
              onPurifier: () => run((s) => s.updateHabits(purifier: true)),
            ),
          ],
          if (stopping != null && !week.askStopDay) ...[
            const SectionTitle('Ready to stop?'),
            stopping,
          ],
          if (week.running == null && offer != null) ...[
            SectionTitle(
              plan.stopDay != null
                  ? 'One small step until then'
                  : week.ended != null
                  ? stopping != null
                        ? 'Or your next small step'
                        : 'Your next small step'
                  : stopping != null
                  ? 'Or one small step this week'
                  : plan.limitToday != null
                  ? 'If you want to do more this week'
                  : 'One small step this week',
            ),
            offer,
          ],
          if (week.past.isNotEmpty) ...[
            const SizedBox(height: 12),
            EarlierSteps(week.past),
          ],
          if (plan.cleanestHour case final hour?) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.air),
                title: Text(
                  'Cleanest air: ${clock(hour * 60)} to ${clock((hour + 3) * 60)}',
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
          if (options.isNotEmpty) ...[
            SectionTitle(
              'What ${smokes ? 'else ' : ''}would help in $planDays days',
            ),
            // The biggest gain first.
            for (final (i, o) in options.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              _OptionTile(
                option: o,
                onAdd: () {
                  run((s) => s.planAlso(o.action, true));
                  added();
                },
              ),
            ],
          ],
          if (plan.airIsFine) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.eco_outlined),
                title: const Text('Nothing more is needed for the air'),
                subtitle: Text(
                  '${smokes ? '' : 'You are already doing well. '}A mask or a '
                  'purifier would make no real difference to ${lung.name}.',
                ),
              ),
            ),
          ],
          const SectionTitle('Slow breathing'),
          BreathingCard(
            week: app.breathing,
            name: lung.name,
            onAdd: () => run((s) => s.practiseBreathing(true)),
            onRemove: () => run((s) => s.practiseBreathing(false)),
          ),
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

String _situation(String name, LungPlan plan) {
  if (plan.smoked == 0) {
    return plan.air < 1 && plan.airIsFine
        ? '$name’s air is clean: it does less harm than one cigarette a day.'
        : 'All of $name’s harm comes from the air: about '
              '${cigarettes(plan.air).replaceFirst('≈ ', '')} a day.';
  }
  final n = count(plan.smoked);
  return '${plan.goal == null ? 'A usual day' : 'A usual day before the plan'}: '
      '$n ${n == '1' ? 'cigarette' : 'cigarettes'} smoked, and air as harmful '
      'as ${count(plan.air)} more.'
      '${plan.withPlan == null ? ' At this rate, $name loses '
                '${timeSpan(plan.asNow.yearsLost.last)}.' : ''}';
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

/// The time an action wins back when it is kept up for [planDays] days.
class _Gains extends StatelessWidget {
  const _Gains(this.option);
  final PlanOption option;

  @override
  Widget build(BuildContext context) => Text(
    // Late in life even a real gain can be under a month.
    'Get back '
    '${option.yearsGain * 12 < 0.5 ? 'a few days' : timeSpan(option.yearsGain)}',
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
    required this.onPickDay,
    required this.onNotYet,
  });
  final LungPlan plan;
  final PlanOption quit;
  final ValueChanged<PlanAction> onChoose;
  final VoidCallback onPickDay;

  /// Null unless the user is being asked.
  final VoidCallback? onNotYet;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // From one a day there is nothing to cut down to.
    final canCutDown = plan.smoked.round() > 1;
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
            if (canCutDown) ...[
              const Text('Both ways work about equally well. Pick one:'),
              const SizedBox(height: 12),
            ],
            // Equals, so they look the same (ADR-0026).
            FilledButton(
              onPressed: () => onChoose(PlanAction.quit),
              child: const Text('Stop from today'),
            ),
            if (canCutDown) ...[
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => onChoose(PlanAction.cutDown),
                child: const Text('Cut down over 4 weeks'),
              ),
              const SizedBox(height: 8),
              Text(
                'Cutting down: at most ${_schedule(plan.smoked.round())} a '
                'day, a week at a time.',
                style: text.bodySmall,
              ),
            ],
            const SizedBox(height: 4),
            Wrap(
              children: [
                TextButton(
                  onPressed: onPickDay,
                  child: const Text('Pick a stop day'),
                ),
                if (onNotYet case final notYet?)
                  TextButton(onPressed: notYet, child: const Text('Not yet')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The day picked to stop, while it is still to come.
class _StopDayCard extends StatelessWidget {
  const _StopDayCard({
    required this.day,
    required this.daysLeft,
    required this.onStopToday,
    required this.onChange,
    required this.onRemove,
  });
  final int day;
  final int daysLeft;
  final VoidCallback onStopToday;
  final VoidCallback onChange;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          leading: const Icon(Icons.event_available),
          title: Text(longDate(day)),
          subtitle: Text(
            '${daysLeft == 1 ? 'That is tomorrow' : 'In $daysLeft days'}. '
            'You can stop sooner whenever you like.',
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Wrap(
            children: [
              TextButton(
                onPressed: onStopToday,
                child: const Text('Stop today'),
              ),
              TextButton(
                onPressed: onChange,
                child: const Text('Change the day'),
              ),
              TextButton(onPressed: onRemove, child: const Text('Remove')),
            ],
          ),
        ),
      ],
    ),
  );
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
    final colours = seriesColours(context);
    final lines = [
      YearsLine('With your plan', then.yearsLost, colours.air),
      YearsLine('If nothing changes', now.yearsLost, colours.smoked),
    ];
    return ChartCard(
      title: '${timeSpan(then.yearsLost.last)} lost with your plan',
      note: '${timeSpan(now.yearsLost.last)} if nothing changes',
      legend: [for (final l in lines) (l.name, l.colour)],
      height: 170,
      chart: YearsChart(
        lines: lines,
        days: planDays,
        every: 10,
        dayName: (day) => '$day',
        axisName: 'Days from now',
      ),
    );
  }
}
