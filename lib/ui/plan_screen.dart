import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'breathe_screen.dart';
import 'craving_screen.dart';
import 'day_first.dart';
import 'goal_card.dart';
import 'health_chart.dart';
import 'if_then_sheet.dart';
import 'motion.dart';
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
    if (app == null) return const Scaffold();
    final lung = app.lung, plan = app.plan;
    if (lung == null || plan == null) return _WithoutLung(app);
    final text = Theme.of(context).textTheme;
    Future<void> run(Future<void> Function(AppStore) change) =>
        ref.read(appProvider.notifier).run(change);
    // For answers about the day that is shown here.
    Future<void> runToday(Future<void> Function(AppStore) change) =>
        ref.read(appProvider.notifier).runToday(change);

    final clock24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final smokes = plan.options.any((o) => o.action.isSmoking);
    final week = plan.week, goal = plan.finalGoal;
    final choices = GoalChoices.of(plan, app.habits);
    final asksStopDay = week.askStopDay && choices.quit != null;
    // The step of the week is not said twice.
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

    Future<bool> pickStopDay() async {
      final today = lung.today.day;
      final picked = await showDatePicker(
        context: context,
        helpText: 'Pick your stop day',
        firstDate: dayStart(today + 1),
        initialDate: dayStart(plan.stopDay ?? today + 7),
        lastDate: dayStart(today + longestWait),
        builder: (_, picker) => DayFirst(child: picker!),
      );
      if (picked == null) return false;
      await run((s) => s.planSmoking(PlanAction.quit, on: dayOf(picked)));
      return true;
    }

    void start(WeekStep step) => run((s) => s.acceptStep(step));
    GoalChooser chooser({
      VoidCallback? onNotYet,
      VoidCallback? onChosen,
      bool stopOnly = false,
    }) => GoalChooser(
      plan: plan,
      choices: choices,
      stopOnly: stopOnly,
      onStop: (way) {
        run((s) => s.planSmoking(way));
        added();
        onChosen?.call();
      },
      onPickDay: () async {
        if (await pickStopDay()) onChosen?.call();
      },
      onAim: (goal) {
        run((s) => s.aimFor(goal));
        onChosen?.call();
      },
      onNotYet: onNotYet,
    );
    void notYet() => run((s) => s.postponeStopDay());

    final daily = [
      // Only good for today, so it stands with it.
      if (plan.cleanestHour case final hour?) ...[
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.air),
            title: Text(
              'Cleanest air: ${clock(hour * 60, clock24: clock24)} to '
              '${clock((hour + 3) * 60, clock24: clock24)}',
            ),
            subtitle: const Text(
              'The best time today to go out or open the windows',
            ),
          ),
        ),
      ],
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
                    smokeFree: app.smokeFreeDays?.inARow ?? 0,
                  )
                else
                  _StepTile(
                    step: step,
                    onTick: (done) => step.action == PlanAction.mask
                        ? runToday((s) => s.setN95(done))
                        : run((s) => s.updateHabits(purifier: done)),
                    onRemove: () => run((s) => s.planAlso(step.action, false)),
                  ),
              ],
            ],
          ),
        ),
      ],
    ];

    return Scaffold(
      body: PageBody(
        children: [
          // Next to the title, so that this week's step stays in sight on a
          // small phone.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const PageTitle('Plan'),
              if (app.offersCravingHelp) const CravingButton(),
            ],
          ),
          if (app.isPaused) ...[
            const SizedBox(height: 8),
            Text(
              '${lung.name} is paused, so nothing here changes it now. Your own '
              'steps go on.',
            ),
          ] else if (plan.withPlan == null) ...[
            const SizedBox(height: 8),
            Text(_situation(lung.name, plan)),
          ],
          // The step of the week is what to see first (ADR-0036).
          if (week.running != null) ...[
            const SectionTitle('This week'),
            StepProgress(
              lung: lung,
              week: week,
              onStart: start,
              onDrop: () => run((s) => s.dropStep()),
              onMask: (on) => runToday((s) => s.setN95(on)),
              onWithout: (done) => runToday(
                (s) => s.tickWithout(week.running!.step.trigger!, done),
              ),
              onPurifier: () => run((s) => s.updateHabits(purifier: true)),
            ),
          ],
          // Today’s limit is the step, once a smoking goal has begun.
          if (plan.limitToday != null) ...daily,
          if (week.ended != null) ...[
            const SectionTitle('How your week went'),
            StepOutcome(week.ended!),
          ],
          if (week.running == null && week.next != null) ...[
            SectionTitle(
              plan.stopDay != null
                  ? 'One small step until your stop day'
                  : week.ended != null
                  ? 'Your next small step'
                  : plan.limitToday != null
                  ? 'If you want to do more this week'
                  : 'One small step this week',
            ),
            StepOffer(week: week, name: lung.name, onStart: start),
          ],
          if (plan.limitToday == null) ...daily,
          if (week.past.isNotEmpty) ...[
            const SizedBox(height: 12),
            EarlierSteps(week.past),
          ],
          if (app.ifThens.isNotEmpty || app.missingIfThen != null) ...[
            const SectionTitle('If it gets hard'),
            IfThenCard(plans: app.ifThens, missing: app.missingIfThen),
          ],
          if (asksStopDay) ...[
            const SectionTitle('Is it time to pick a day to stop?'),
            chooser(onNotYet: notYet, stopOnly: goal != null),
          ],
          if (goal != null) ...[
            const SectionTitle('Your final goal'),
            GoalCard(
              plan: plan,
              goal: goal,
              today: lung.today.day,
              chooser: choices.isEmpty
                  ? null
                  : (onChosen) => chooser(onChosen: onChosen),
              onStopToday: () => run((s) => s.planSmoking(PlanAction.quit)),
              onPickDay: pickStopDay,
              onRemove: () => run((s) => s.aimFor(null)),
            ),
          ] else if (!asksStopDay && !choices.isEmpty) ...[
            const SectionTitle('Your final goal'),
            _GoalOffer(
              quit: choices.quit,
              chooser: (onChosen) => chooser(onChosen: onChosen),
            ),
          ],
          if (plan.withPlan case final then? when !app.isPaused) ...[
            SectionTitle('${lung.name} in $planDays days'),
            Text(_situation(lung.name, plan)),
            const SizedBox(height: 12),
            _Milestone(plan: plan, then: then),
          ],
          if (options.isNotEmpty && !app.isPaused) ...[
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
          if (plan.airIsFine && !app.isPaused) ...[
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
          _Breathing(app),
          const SectionTitle('Good to know'),
          Card(
            child: Column(
              children: [
                if (app.breathing == null) ...[
                  _BreathingOffer(app),
                  const Divider(height: 1),
                ],
                if (smokes || plan.goal != null) ...[
                  _HelpWithStopping(app.place?.country),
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

/// What of the plan is about the user alone, while there is no lung.
class _WithoutLung extends ConsumerWidget {
  const _WithoutLung(this.app);
  final AppSnapshot app;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: PageBody(
      children: [
        const PageTitle('Plan'),
        const SizedBox(height: 8),
        const Text(
          'Your weekly steps go by a lung, so they come back with a new one. '
          'What helps you is still here.',
        ),
        if (app.offersCravingHelp) ...[
          const SizedBox(height: 20),
          const CravingButton(),
        ],
        if (app.ifThens.isNotEmpty || app.missingIfThen != null) ...[
          const SectionTitle('If it gets hard'),
          IfThenCard(plans: app.ifThens, missing: app.missingIfThen),
        ],
        _Breathing(app),
        if (app.smokeFreeDays != null || app.breathing == null) ...[
          const SectionTitle('Good to know'),
          Card(
            child: Column(
              children: [
                if (app.breathing == null) _BreathingOffer(app),
                if (app.smokeFreeDays != null) ...[
                  if (app.breathing == null) const Divider(height: 1),
                  _HelpWithStopping(app.place?.country),
                ],
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

class _Breathing extends ConsumerWidget {
  const _Breathing(this.app);
  final AppSnapshot app;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (app.breathing) {
    null => const SizedBox.shrink(),
    final week => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Slow breathing'),
        BreathingCard(
          week: week,
          name: app.lung?.name ?? appName,
          onRemove: () => ref
              .read(appProvider.notifier)
              .run((s) => s.practiseBreathing(false)),
        ),
      ],
    ),
  };
}

/// Can be tried at once, or made a habit.
class _BreathingOffer extends ConsumerWidget {
  const _BreathingOffer(this.app);
  final AppSnapshot app;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    leading: const Icon(Icons.spa_outlined),
    title: const Text('Slow breathing, $breathingMinutes minutes'),
    subtitle: Text(
      'Good practice, but it does not change ${app.lung?.name ?? appName}’s '
      'health.',
    ),
    trailing: IconButton.filledTonal(
      tooltip: 'Add to my week',
      onPressed: () =>
          ref.read(appProvider.notifier).run((s) => s.practiseBreathing(true)),
      icon: const Icon(Icons.add),
    ),
    onTap: () => context.push('/breathe', extra: openFrom(context)),
  );
}

/// One line about a final goal, until the user wants to choose one.
class _GoalOffer extends StatefulWidget {
  const _GoalOffer({required this.quit, required this.chooser});

  /// What stopping would do, for someone who smokes.
  final PlanOption? quit;
  final Widget Function(VoidCallback onChosen) chooser;

  @override
  State<_GoalOffer> createState() => _GoalOfferState();
}

class _GoalOfferState extends State<_GoalOffer> {
  var _open = false;

  void _close() {
    if (mounted) setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) => _open
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            widget.chooser(_close),
            TextButton(onPressed: _close, child: const Text('Not now')),
          ],
        )
      : Card(
          child: ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: Text(widget.quit == null ? 'Choose a goal' : 'Stop smoking'),
            subtitle: switch (widget.quit) {
              null => const Text('Where you want to get to in the end'),
              final quit => Gains(quit),
            },
            trailing: const Icon(Icons.chevron_right),
            onTap: () => setState(() => _open = true),
          ),
        );
}

class _HelpWithStopping extends StatelessWidget {
  const _HelpWithStopping(this.country);
  final String? country;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.support_agent),
    title: const Text('Help with stopping'),
    subtitle: Text(
      '${quitline(country)}\n'
      'Support and medicine both raise your chances. Ask a doctor or '
      'pharmacist what suits you.',
    ),
  );
}

String _situation(String name, LungPlan plan) {
  // Nothing measured yet, which must not pass for clean air.
  if (plan.air == 0) {
    return plan.smoked == 0
        ? 'There is no air data yet.'
        : 'A usual day: ${cigaretteCount(plan.smoked)} smoked. There is no air '
              'data yet.';
  }
  if (plan.smoked == 0) {
    return plan.air < 1 && plan.airIsFine
        ? '$name’s air is clean: it does less harm than one cigarette a day.'
        : 'All of $name’s harm comes from the air: about '
              '${cigarettes(plan.air).replaceFirst('≈ ', '')} a day.';
  }
  final n = count(plan.smoked);
  return '${plan.goal == null ? 'A usual day' : 'A usual day before the plan'}: '
      '$n ${n == '1' ? 'cigarette' : 'cigarettes'} smoked, and air as harmful '
      'as ${count(plan.air)} more.';
}

String? _progress(LungPlan plan, int smokeFree) {
  if (plan.goal == null) return null;
  if (smokeFree > 1) return '$smokeFree days smoke-free in a row.';
  return plan.loggedDays == 0
      ? null
      : 'Within the limit on ${plan.keptDays} of ${plan.loggedDays} logged '
            '${plan.loggedDays == 1 ? 'day' : 'days'}.';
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

/// Today's limit and how it is going.
class _SmokingStep extends StatelessWidget {
  const _SmokingStep({
    required this.state,
    required this.plan,
    required this.logged,
    required this.smokeFree,
  });
  final PlanStepState state;
  final LungPlan plan;
  final int? logged;

  /// The finished days in a row without one, as Trends counts them.
  final int smokeFree;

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
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text(
            [
              plan.goal == PlanAction.quit
                  ? 'No cigarettes since $since.'
                  : 'Since $since: ${cutDownSchedule(plan.choices.from)}.',
              ?_progress(plan, smokeFree),
            ].join(' '),
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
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
      subtitle: Gains(option),
      trailing: IconButton.filledTonal(
        tooltip: 'Add to plan',
        onPressed: onAdd,
        icon: const Icon(Icons.add),
      ),
      onTap: onAdd,
    ),
  );
}

/// Where the lung could be if the plan is kept, beside where it is heading.
class _Milestone extends StatelessWidget {
  const _Milestone({required this.plan, required this.then});
  final LungPlan plan;
  final Forecast then;

  @override
  Widget build(BuildContext context) {
    final colours = seriesColours(context);
    final way = plan.isUnderWay
        ? 'with your plan'
        : 'with a small step each week';
    final lines = [
      YearsLine(
        '${way[0].toUpperCase()}${way.substring(1)}',
        then.yearsLost,
        colours.air,
      ),
      YearsLine('If nothing changes', plan.asNow.yearsLost, colours.smoked),
    ];
    final kept = timeSpan(then.yearsLost.last);
    final asNow = timeSpan(plan.asNow.yearsLost.last);
    final before = switch (plan.before) {
      null => null,
      final b => (day: shortDate(b.day), lost: timeSpan(b.yearsLost)),
    };
    // The two figures say it. The way there is for who wants to know more.
    return ChartCard(
      folded: true,
      // The first small steps can make too little difference to be seen, and
      // saying so would only put people off.
      title: kept == asNow && !plan.isUnderWay
          ? '$asNow lost if nothing changes'
          : '$kept lost $way',
      note: kept != asNow
          ? '$asNow if nothing changes'
          : plan.isUnderWay
          ? 'The same as if nothing changes'
          : 'Day by day',
      legend: [for (final l in lines) (l.name, l.colour)],
      height: 170,
      chart: YearsChart(
        lines: lines,
        days: planDays,
        every: 10,
        dayName: (day) => '$day',
        axisName: 'Days from now',
      ),
      remarks: [
        if (before != null && before.lost != kept)
          'This has moved. On ${before.day} it was ${before.lost}.',
        if (plan.mayBeTooHopeful && kept != asNow)
          'It may be too hopeful: people who cut down often smoke the '
              'remaining ones harder.',
        'Years lost are at the rate of that day, and are worked out again as '
            'your days come in.',
      ],
    );
  }
}
