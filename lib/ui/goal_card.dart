import 'dart:math';

import 'package:flutter/material.dart';

import '../data/app_store.dart';
import 'number_dialog.dart';
import 'words.dart';

/// Said wherever a few a day can be the goal (ADR-0026).
const _harmsTheHeart = 'even a few a day still harm the heart.';
const _fewIsNotTheEnd = 'A step on the way, not the end: $_harmsTheHeart';

const _aboutMask = 'It keeps most of the fine dust out while you are outside.';
const _aboutPurifier =
    'It takes out about half of the dust that gets into your home.';

String goalTitle(FinalGoal goal) => switch (goal.kind) {
  GoalKind.smokeFree when goal.from != null =>
    'Smoke-free from ${longDate(goal.from!)}',
  GoalKind.smokeFree => 'Smoke-free',
  GoalKind.fewer => 'No more than ${goal.most} a day',
  GoalKind.mask => 'An N95 on every bad-air day',
  GoalKind.purifier => 'An air purifier at home',
};

/// Where cutting down begins and when it ends. The weeks between go down evenly.
String cutDownSchedule(int from) {
  final limits = PlanChoices(goal: PlanAction.cutDown, from: from);
  final last = Iterable<int>.generate(
    cutDownWeeks + 1,
  ).firstWhere((week) => limits.limitOn(week * 7) == 0);
  return 'at most ${limits.limitOn(0)} a day at first, and none after $last '
      'weeks';
}

/// The time an action wins back when it is kept up for [planDays] days.
class Gains extends StatelessWidget {
  const Gains(this.option, {super.key});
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

/// The final goals that suit someone. One that cannot be set in another way is
/// left out while they have it.
class GoalChoices {
  const GoalChoices._({
    required this.quit,
    required this.stay,
    required this.air,
  });

  factory GoalChoices.of(LungPlan plan, Habits habits) {
    final has = plan.finalGoal?.kind;
    // After a week without one, cutting down would be a step back.
    final quit = plan.week.recent.isSmokeFree
        ? null
        : plan.options.where((o) => o.action == PlanAction.quit).firstOrNull;
    return GoalChoices._(
      quit: quit,
      stay: quit == null && habits.smokes && has != GoalKind.smokeFree,
      air: [
        if (quit == null)
          for (final o in plan.options)
            if (o.action == PlanAction.mask && has != GoalKind.mask)
              GoalKind.mask
            else if (o.action == PlanAction.purifier &&
                has != GoalKind.purifier &&
                !habits.purifier)
              GoalKind.purifier,
      ],
    );
  }

  /// What stopping would do, for someone who smokes.
  final PlanOption? quit;

  /// Staying smoke-free, for someone who smoked until lately.
  final bool stay;

  /// Protection from bad air, for someone who does not smoke.
  final List<GoalKind> air;

  bool get isEmpty => quit == null && !stay && air.isEmpty;
}

/// Ways to stop, and goals without a day.
class GoalChooser extends StatelessWidget {
  const GoalChooser({
    super.key,
    required this.plan,
    required this.choices,
    required this.stopOnly,
    required this.onStop,
    required this.onPickDay,
    required this.onAim,
    this.onNotYet,
  });
  final LungPlan plan;
  final GoalChoices choices;

  /// Without the goals that have no day.
  final bool stopOnly;

  /// [PlanAction.quit] or [PlanAction.cutDown].
  final ValueChanged<PlanAction> onStop;
  final VoidCallback onPickDay;
  final ValueChanged<FinalGoal> onAim;

  /// Null unless the user is being asked.
  final VoidCallback? onNotYet;

  Future<void> _askFew(BuildContext context, int most) async {
    final n = await askNumber(
      context,
      title: 'No more than',
      label: 'Cigarettes a day',
      initial: min(3, most),
      max: most,
    );
    if (n == null) return;
    onAim(
      n == 0
          ? const FinalGoal(GoalKind.smokeFree)
          : FinalGoal(GoalKind.fewer, most: n),
    );
  }

  @override
  Widget build(BuildContext context) {
    final usual = plan.smoked.round();
    final tiles = [
      if (choices.quit != null && !stopOnly) ...[
        if (plan.finalGoal != const FinalGoal(GoalKind.smokeFree))
          ListTile(
            title: const Text('Smoke-free, one small step at a time'),
            subtitle: const Text('Without a day for it yet'),
            onTap: () => onAim(const FinalGoal(GoalKind.smokeFree)),
          ),
        // From one a day there is only none.
        if (usual > 1)
          ListTile(
            title: const Text('Only a few a day, for now'),
            subtitle: const Text(_fewIsNotTheEnd),
            onTap: () => _askFew(context, usual - 1),
          ),
      ],
      if (choices.stay)
        ListTile(
          title: const Text('Stay smoke-free'),
          onTap: () => onAim(const FinalGoal(GoalKind.smokeFree)),
        ),
      for (final kind in choices.air)
        ListTile(
          title: Text(goalTitle(FinalGoal(kind))),
          subtitle: Text(kind == GoalKind.mask ? _aboutMask : _aboutPurifier),
          onTap: () => onAim(FinalGoal(kind)),
        ),
    ];
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (choices.quit case final quit?) _ways(context, quit, usual),
          for (final (i, tile) in tiles.indexed) ...[
            if (i > 0 || choices.quit != null) const Divider(height: 1),
            tile,
          ],
        ],
      ),
    );
  }

  Widget _ways(BuildContext context, PlanOption quit, int usual) {
    final text = Theme.of(context).textTheme;
    final canCutDown = usual > 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Stop smoking', style: text.titleMedium),
          const SizedBox(height: 4),
          Gains(quit),
          const SizedBox(height: 12),
          if (canCutDown) ...[
            const Text('Both ways work about equally well. Pick one:'),
            const SizedBox(height: 12),
          ],
          // Equals, so they look the same (ADR-0026).
          FilledButton(
            onPressed: () => onStop(PlanAction.quit),
            child: const Text('Stop from today'),
          ),
          if (canCutDown) ...[
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => onStop(PlanAction.cutDown),
              child: const Text('Cut down over 4 weeks'),
            ),
            const SizedBox(height: 8),
            Text(
              'Cutting down: ${cutDownSchedule(usual)}.',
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
    );
  }
}

/// The final goal, and how to change it.
class GoalCard extends StatefulWidget {
  const GoalCard({
    super.key,
    required this.plan,
    required this.goal,
    required this.today,
    required this.chooser,
    required this.onStopToday,
    required this.onPickDay,
    required this.onRemove,
  });
  final LungPlan plan;
  final FinalGoal goal;
  final int today;

  /// Offers other goals, and says when one is chosen. Null when none would
  /// suit.
  final Widget Function(VoidCallback onChosen)? chooser;
  final VoidCallback onStopToday;
  final VoidCallback onPickDay;
  final VoidCallback onRemove;

  @override
  State<GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends State<GoalCard> {
  var _changing = false;

  String _about() {
    final goal = widget.goal, reached = widget.plan.goalReached;
    return switch (goal.kind) {
      GoalKind.smokeFree when reached =>
        'You are there: a week without a cigarette. Now it is about staying '
            'there.',
      GoalKind.smokeFree => switch (goal.from) {
        null when widget.plan.smoked == 0 =>
          'A week without a cigarette gets you there.',
        null =>
          'The weekly steps lead there at your own pace. You can stop sooner '
              'whenever you like.',
        final day when day > widget.today =>
          '${day - widget.today == 1 ? 'That is tomorrow' : 'In ${day - widget.today} days'}. '
              'You can stop sooner whenever you like.',
        _ => 'Every cigarette you skip counts.',
      },
      GoalKind.fewer when widget.plan.smoked == 0 =>
        'You are past it: your last days had none at all.',
      GoalKind.fewer when reached =>
        'You are there, and that took work. The next goal is none at all: '
            '$_harmsTheHeart',
      GoalKind.fewer => _fewIsNotTheEnd,
      GoalKind.mask when reached =>
        'You are there: you wore it on every bad-air day of the last 7 days.',
      GoalKind.mask => _aboutMask,
      GoalKind.purifier when reached => 'You are there. Keep it running.',
      GoalKind.purifier => _aboutPurifier,
    };
  }

  @override
  Widget build(BuildContext context) {
    final chooser = widget.chooser;
    if (_changing && chooser != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          chooser(() {
            if (mounted) setState(() => _changing = false);
          }),
          TextButton(
            onPressed: () => setState(() => _changing = false),
            child: const Text('Keep my goal'),
          ),
        ],
      );
    }
    final plan = widget.plan, goal = widget.goal;
    final canStop =
        plan.limitToday != 0 &&
        plan.smoked > 0 &&
        (goal.kind == GoalKind.smokeFree || goal.kind == GoalKind.fewer);
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: Icon(
              plan.goalReached ? Icons.emoji_events : Icons.flag_outlined,
            ),
            title: Text(goalTitle(goal)),
            subtitle: Text(_about()),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: Wrap(
              children: [
                if (canStop) ...[
                  TextButton(
                    onPressed: widget.onStopToday,
                    child: const Text('Stop today'),
                  ),
                  if (plan.goal != PlanAction.cutDown)
                    TextButton(
                      onPressed: widget.onPickDay,
                      child: Text(
                        plan.stopDay == null
                            ? 'Pick a stop day'
                            : 'Change the day',
                      ),
                    ),
                ],
                if (chooser != null)
                  TextButton(
                    onPressed: () => setState(() => _changing = true),
                    child: const Text('Another goal'),
                  ),
                TextButton(
                  onPressed: widget.onRemove,
                  child: const Text('Remove'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
