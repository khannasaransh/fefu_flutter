import 'package:flutter/material.dart';
import 'package:lung_model/lung_model.dart';

import '../data/app_state.dart';
import '../data/steps.dart';
import 'trigger_words.dart';
import 'words.dart';

String _days(int n) => '$n of 7 days';

String stepTitle(WeekStep step, {required bool clock24}) => switch (step.kind) {
  StepKind.limit when step.target == 1 =>
    'At most 1 cigarette on ${_days(step.days)}',
  StepKind.limit => '${step.target} or fewer cigarettes on ${_days(step.days)}',
  StepKind.laterStart =>
    'No cigarette before ${clock(step.target, clock24: clock24)} on '
        '${_days(step.days)}',
  StepKind.smokeFree when step.days == 1 => '1 day without a cigarette',
  StepKind.smokeFree when step.days == 7 => 'No cigarettes all week',
  StepKind.smokeFree => 'No cigarettes on ${_days(step.days)}',
  StepKind.without =>
    '${withoutWords(step.trigger!).step}, on ${_days(step.days)}',
  StepKind.mask when step.days == 7 =>
    'Wear an N95 outside on every bad-air day',
  StepKind.mask =>
    'Wear an N95 outside on ${step.days} bad-air '
        '${step.days == 1 ? 'day' : 'days'}',
  StepKind.purifier => 'Get an air purifier for home',
};

/// Why this step was picked, from the user's own days.
String _why(
  WeekStep step,
  WeekPlan week,
  String name, {
  required bool clock24,
}) {
  final recent = week.recent;
  final from = switch (step.kind) {
    StepKind.mask =>
      'It keeps most of the fine dust out while you are outside. If fewer days '
          'have bad air, wearing it on those is enough.',
    StepKind.purifier =>
      'Much of the dust outside gets into your home. A purifier takes out '
          'about half of that.',
    StepKind.without => switch (week.triggers.daysWith(step.trigger!)) {
      // It has become rare since the step was taken.
      0 => 'It is only one, but at a moment you know.',
      final days =>
        'You smoked ${smokedWhen(step.trigger!)} on $days of your last 7 days. '
            'It is only one, but at a moment you know.',
    },
    _ when recent.days == 0 => 'You said you smoke about ${recent.upTo} a day.',
    StepKind.limit =>
      '${recent.days == 1 ? 'Yesterday' : 'On most of your last '
                    '${recent.days} days'} it was up to '
          '${recent.upTo}.',
    StepKind.laterStart when recent.firstAt == null =>
      'It counts only cigarettes that you log as you smoke them.',
    StepKind.laterStart =>
      'Your first one is usually around '
          '${clock(recent.firstAt!, clock24: clock24)}.',
    StepKind.smokeFree =>
      '${recent.days == 1 ? 'Your last day' : 'Your last ${recent.days} days'} '
          'had ${recent.freeDays == 0 ? 'none' : '${recent.freeDays}'} without '
          'a cigarette.',
  };
  if (step.kind.isSmoking && recent.isSmokeFree) {
    return 'Your last 7 days had no cigarette at all. Now it is about staying '
        'there.';
  }
  if (week.ended case final ended?
      when step == week.next &&
          (step.kind.isSmoking || step.kind == ended.step.kind)) {
    return switch (ended.result) {
      StepResult.notNeeded => 'There was no need for it, so here it is again.',
      StepResult.met when step == ended.step =>
        'You managed it. Now it is about keeping it up.',
      StepResult.met =>
        'You managed the last one, so this asks for a bit more.',
      _ when step == ended.step =>
        'The same again. Most people need more than one try.',
      _ when step == week.easier(ended.step) =>
        'A bit easier than the last one.',
      // Another kind of step says why by itself.
      _ => from,
    };
  }
  return week.poorHealth && week.past.isEmpty && step == week.next
      ? '$from $name is in poor health, so what helps it most comes first.'
      : from;
}

/// Offers a step, easier and harder ones, and other kinds.
class StepOffer extends StatefulWidget {
  const StepOffer({
    super.key,
    required this.week,
    required this.name,
    required this.onStart,
    this.running,
    this.onCancel,
  });
  final WeekPlan week;
  final String name;
  final ValueChanged<WeekStep> onStart;

  /// The step to start from, when it is to be changed.
  final WeekStep? running;

  /// Null when there is no step to go back to.
  final VoidCallback? onCancel;

  @override
  State<StepOffer> createState() => _StepOfferState();
}

class _StepOfferState extends State<StepOffer> {
  /// Null for the step that is suggested.
  WeekStep? _picked;

  @override
  void didUpdateWidget(StepOffer old) {
    super.didUpdateWidget(old);
    if (old.week.next != widget.week.next) _picked = null;
  }

  void _pick(WeekStep step) => setState(() => _picked = step);

  @override
  Widget build(BuildContext context) {
    final week = widget.week, running = widget.running;
    final text = Theme.of(context).textTheme;
    // Someone who has a step may have no other one to take any more.
    final step = _picked ?? running ?? week.next;
    if (step == null) return const SizedBox.shrink();
    // Two of the same kind can be about different moments of the day.
    bool isLike(WeekStep s) => s.kind == step.kind && s.trigger == step.trigger;
    final kinds = [?week.next, ...week.others];
    final after = kinds.indexWhere(isLike) + 1;
    final other = kinds.isEmpty ? null : kinds[after % kinds.length];
    final clock24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final easier = week.easier(step), harder = week.harder(step);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(stepTitle(step, clock24: clock24), style: text.titleMedium),
            const SizedBox(height: 4),
            Text(_why(step, week, widget.name, clock24: clock24)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: step == running ? null : () => widget.onStart(step),
              child: const Text('Start this step'),
            ),
            const SizedBox(height: 4),
            Wrap(
              children: [
                if (easier != null || harder != null) ...[
                  TextButton(
                    onPressed: easier == null ? null : () => _pick(easier),
                    child: const Text('Easier'),
                  ),
                  TextButton(
                    onPressed: harder == null ? null : () => _pick(harder),
                    child: const Text('Harder'),
                  ),
                ],
                if (other != null && !isLike(other))
                  TextButton(
                    onPressed: () => _pick(other),
                    child: const Text('Something else'),
                  ),
                if (widget.onCancel case final cancel?)
                  TextButton(
                    onPressed: cancel,
                    child: const Text('Keep my step'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _weekOf(StepRun run) =>
    '${shortDate(run.startDay)} to ${shortDate(run.endDay - 1)}';

String _score(StepRun run) => switch (run.step.kind) {
  StepKind.purifier => run.isMet ? 'done' : 'not yet',
  _ when run.result == StepResult.notNeeded => 'no bad-air days',
  _ => daysOf(run.kept, run.needed),
};

/// "3 of 5 days". Whoever did more than was asked gets to see that.
String daysOf(int kept, int needed) => kept > needed
    ? '$kept days, $needed needed'
    : '$kept of $needed ${needed == 1 ? 'day' : 'days'}';

/// How a week went, in words that never blame.
class StepOutcome extends StatelessWidget {
  const StepOutcome(this.run, {super.key});
  final StepRun run;

  @override
  Widget build(BuildContext context) {
    final clock24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              switch (run.result) {
                StepResult.met => 'You did it!',
                StepResult.notNeeded => 'Nothing to count this time',
                _ => 'Not quite, and that is fine',
              },
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              '${stepTitle(run.step, clock24: clock24)}: ${_score(run)}, ${_weekOf(run)}.',
            ),
            if (run.step.kind != StepKind.purifier) ...[
              const SizedBox(height: 12),
              StepDays(startDay: run.startDay, marks: run.marks),
            ],
          ],
        ),
      ),
    );
  }
}

/// The steps before this one, and how they went.
class EarlierSteps extends StatelessWidget {
  const EarlierSteps(this.past, {super.key});
  final List<StepRun> past;

  @override
  Widget build(BuildContext context) {
    final clock24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.history),
        title: const Text('Earlier steps'),
        children: [
          for (final run in past)
            ListTile(
              leading: run.isMet
                  ? Icon(Icons.check_circle, color: scheme.primary)
                  : const Icon(Icons.remove_circle_outline),
              title: Text(stepTitle(run.step, clock24: clock24)),
              subtitle: Text('${_score(run)}, ${_weekOf(run)}'),
            ),
        ],
      ),
    );
  }
}

/// The step of this week and how it is going.
class StepProgress extends StatefulWidget {
  const StepProgress({
    super.key,
    required this.lung,
    required this.week,
    required this.onStart,
    required this.onDrop,
    required this.onMask,
    required this.onWithout,
    required this.onPurifier,
  });
  final Lung lung;
  final WeekPlan week;
  final ValueChanged<WeekStep> onStart;
  final VoidCallback onDrop;

  /// Whether an N95 was worn today.
  final ValueChanged<bool> onMask;

  /// Whether they did without a cigarette today, for [StepKind.without].
  final ValueChanged<bool> onWithout;

  /// There is a purifier at home now.
  final VoidCallback onPurifier;

  @override
  State<StepProgress> createState() => _StepProgressState();
}

class _StepProgressState extends State<StepProgress> {
  var _changing = false;

  @override
  Widget build(BuildContext context) {
    final week = widget.week, run = week.running!;
    if (_changing) {
      return StepOffer(
        week: week,
        name: widget.lung.name,
        running: run.step,
        onStart: (step) {
          setState(() => _changing = false);
          widget.onStart(step);
        },
        onCancel: () => setState(() => _changing = false),
      );
    }
    final text = Theme.of(context).textTheme;
    final clock24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final last = shortDate(run.endDay - 1);
    final today = widget.lung.today, logged = today.logged;
    if (run.step.kind == StepKind.purifier) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                stepTitle(run.step, clock24: clock24),
                style: text.titleMedium,
              ),
              const SizedBox(height: 4),
              Text('You have until $last.'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: widget.onPurifier,
                child: const Text('I have one now'),
              ),
              const SizedBox(height: 4),
              Align(alignment: Alignment.centerLeft, child: _buttons()),
            ],
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              stepTitle(run.step, clock24: clock24),
              style: text.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              _score(run),
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            StepDays(startDay: run.startDay, marks: run.marks),
            const SizedBox(height: 12),
            if (run.step.kind == StepKind.mask)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: today.n95,
                onChanged: (on) => widget.onMask(on ?? false),
                title: const Text('I wore an N95 outside today'),
              )
            else if (run.step.trigger case final trigger?)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: run.markOn(today.day) == StepMark.kept,
                onChanged: (on) => widget.onWithout(on ?? false),
                title: Text(withoutWords(trigger).done),
              ),
            Text(
              run.isMet
                  ? 'You did it. The week still runs until $last.'
                  : run.step.kind == StepKind.mask
                  ? today.airEstimated
                        ? 'There is no air data for today yet.'
                        : isBadAir(today.pm25)
                        ? 'The air is bad today, so today counts.'
                        : 'The air is not bad today, so today does not count.'
                  : run.step.kind == StepKind.without
                  ? 'Once a day is enough. A day counts as soon as you tick it.'
                  : logged == null
                  ? 'Nothing logged yet today. A day counts once it is over, '
                        'and only if you logged it.'
                  : '$logged so far today. A day counts once it is over.',
            ),
            _buttons(),
          ],
        ),
      ),
    );
  }

  Widget _buttons() => Wrap(
    children: [
      if (widget.week.next != null)
        TextButton(
          onPressed: () => setState(() => _changing = true),
          child: const Text('Change'),
        ),
      TextButton(onPressed: widget.onDrop, child: const Text('Drop this step')),
    ],
  );
}

/// One mark for each day of the week.
class StepDays extends StatelessWidget {
  const StepDays({super.key, required this.startDay, required this.marks});
  final int startDay;
  final List<StepMark> marks;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (final (i, mark) in marks.indexed)
          Expanded(
            child: () {
              final day = startDay + i;
              // Never a cross or red: a slip is not a fault.
              final (icon, colour, words) = switch (mark) {
                StepMark.kept => (Icons.check_circle, scheme.primary, 'done'),
                StepMark.missed => (
                  Icons.remove_circle_outline,
                  scheme.onSurfaceVariant,
                  'not this time',
                ),
                StepMark.unknown => (
                  Icons.help_outline,
                  scheme.onSurfaceVariant,
                  'not logged',
                ),
                StepMark.today => (
                  Icons.radio_button_checked,
                  scheme.primary,
                  'today',
                ),
                StepMark.notNeeded => (
                  Icons.horizontal_rule,
                  scheme.onSurfaceVariant,
                  'did not count',
                ),
                StepMark.toCome => (
                  Icons.circle_outlined,
                  scheme.outlineVariant,
                  'to come',
                ),
              };
              return Tooltip(
                message: '${shortDate(day)}: $words',
                child: Column(
                  children: [
                    Icon(icon, color: colour, size: 26),
                    ExcludeSemantics(
                      child: Text(
                        'MTWTFSS'[dayStart(day).weekday - 1],
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              );
            }(),
          ),
      ],
    );
  }
}
