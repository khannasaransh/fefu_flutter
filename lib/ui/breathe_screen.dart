import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import '../services/screen_awake.dart';
import 'lung_character.dart';
import 'motion.dart';
import 'theme.dart';
import 'words.dart';
import 'week_card.dart';

const _title =
    '$breathingMinutes minutes of slow breathing on $breathingDays of 7 days';

/// The breathing habit on the Plan, beside whatever else is on it. It never
/// says more than is known: it is good practice, and does nothing for the lung.
class BreathingCard extends StatelessWidget {
  const BreathingCard({
    super.key,
    required this.week,
    required this.name,
    required this.onAdd,
    required this.onRemove,
  });

  /// Null when it is not added.
  final BreathingWeek? week;
  final String name;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme, week = this.week;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_title, style: text.titleMedium),
            const SizedBox(height: 4),
            if (week != null) ...[
              Text(
                '${week.kept} of $breathingDays days',
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              StepDays(startDay: week.startDay, marks: week.marks),
              const SizedBox(height: 12),
            ],
            Text('Good practice, but it does not change $name’s health.'),
            const SizedBox(height: 12),
            if (week == null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: onAdd,
                  child: const Text('Add to my week'),
                ),
              )
            else ...[
              Builder(
                builder: (context) => FilledButton.tonal(
                  onPressed: () =>
                      context.push('/breathe', extra: openFrom(context)),
                  child: const Text('Breathe now'),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: onRemove,
                  child: const Text('Remove from my week'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

(String, String) exerciseWords(BreathingExercise e) => switch (e) {
  BreathingExercise.pursedLips => (
    'Pursed lips',
    'Breathe in through your nose. Breathe out slowly through your lips, as if '
        'you were blowing out a candle, for twice as long.',
  ),
  BreathingExercise.belly => (
    'Belly breathing',
    'Put a hand on your belly. Breathe in through your nose and feel it rise. '
        'Breathe out slowly through your mouth and feel it fall.',
  ),
};

enum _Stage { ready, running, paused, done }

/// Breathing along with the lung, for [breathingMinutes] minutes. Only a
/// session that goes on to its end is kept.
class BreatheScreen extends ConsumerStatefulWidget {
  const BreatheScreen({super.key});
  @override
  ConsumerState<BreatheScreen> createState() => _BreatheScreenState();
}

class _BreatheScreenState extends ConsumerState<BreatheScreen>
    with SingleTickerProviderStateMixin {
  var _exercise = BreathingExercise.pursedLips;
  var _stage = _Stage.ready;

  /// Its value is the number of breaths so far. It keeps its pace when the
  /// device asks for less motion, because the words follow it too.
  late final AnimationController _breaths;
  late final _lungful = Lungful(_breaths, () => _exercise);
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _breaths = AnimationController.unbounded(
      vsync: this,
      value: 0,
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener(_ended);
    // Nobody is breathing along with a screen they cannot see.
    _lifecycle = AppLifecycleListener(onHide: _pause);
  }

  @override
  void dispose() {
    unawaited(keepScreenOn(false));
    _lifecycle.dispose();
    _breaths.dispose();
    super.dispose();
  }

  void _run() {
    unawaited(keepScreenOn(true));
    setState(() => _stage = _Stage.running);
    final left = _exercise.breaths - _breaths.value;
    _breaths.animateTo(
      _exercise.breaths.toDouble(),
      duration: _exercise.breath * left,
    );
  }

  void _pause() {
    if (_stage != _Stage.running) return;
    unawaited(keepScreenOn(false));
    _breaths.stop();
    setState(() => _stage = _Stage.paused);
  }

  void _stop() {
    unawaited(keepScreenOn(false));
    _breaths.value = 0;
    setState(() => _stage = _Stage.ready);
  }

  void _ended(AnimationStatus status) {
    if (status != AnimationStatus.completed || _stage != _Stage.running) return;
    unawaited(keepScreenOn(false));
    setState(() => _stage = _Stage.done);
    ref.read(appProvider.notifier).run((s) => s.finishBreathing(_exercise));
  }

  /// A web page can be opened here directly, with nothing to go back to.
  void _close() => context.canPop() ? context.pop() : context.go('/plan');

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    if (app == null) return const Scaffold();
    final lung = app.lung;
    return Scaffold(
      appBar: AppBar(
        // The phone's own icons above it take their colour from this one.
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        leading: IconButton(
          tooltip: 'Close',
          onPressed: _close,
          icon: const Icon(Icons.close),
        ),
      ),
      body: PageBody(
        children: [
          SizedBox(
            height: 260,
            child: ExcludeSemantics(
              child: LungCharacter(
                look: app.look,
                health: lung?.state.health ?? 100,
                // Calm company, however it is doing.
                mood: Mood.content,
                playful: false,
                lungful: _stage == _Stage.ready || _stage == _Stage.done
                    ? null
                    : _lungful,
              ),
            ),
          ),
          const SizedBox(height: 16),
          ...switch (_stage) {
            _Stage.ready => _ready(context, lung?.name ?? appName),
            _Stage.running || _Stage.paused => _running(context),
            _Stage.done => _done(context, app.breathing),
          },
        ],
      ),
    );
  }

  List<Widget> _ready(BuildContext context, String name) => [
    const PageTitle('Slow breathing'),
    const SizedBox(height: 16),
    SegmentedButton(
      showSelectedIcon: false,
      segments: [
        for (final e in BreathingExercise.values)
          ButtonSegment(value: e, label: Text(exerciseWords(e).$1)),
      ],
      selected: {_exercise},
      onSelectionChanged: (picked) => setState(() => _exercise = picked.single),
    ),
    const SizedBox(height: 16),
    Text(exerciseWords(_exercise).$2),
    const SizedBox(height: 16),
    const Text(
      'Sit comfortably and let your shoulders drop. Stop if you feel dizzy. '
      'Do not do this while driving.',
    ),
    const SizedBox(height: 20),
    FilledButton(
      onPressed: _run,
      child: const Text('Start $breathingMinutes minutes'),
    ),
    const SizedBox(height: 20),
    Text(
      'If you have a lung condition or are often short of breath, ask a doctor '
      'first. This is good practice, but it does not change $name’s health.',
      style: Theme.of(context).textTheme.bodySmall,
    ),
  ];

  List<Widget> _running(BuildContext context) {
    final text = Theme.of(context).textTheme, paused = _stage == _Stage.paused;
    return [
      AnimatedBuilder(
        animation: _breaths,
        builder: (context, _) {
          final left = _exercise.breath * (_exercise.breaths - _breaths.value);
          return Column(
            children: [
              BreathingWords(
                breaths: _breaths,
                exercise: _exercise,
                paused: paused,
              ),
              const SizedBox(height: 8),
              Text(_timeLeft(left)),
            ],
          );
        },
      ),
      const SizedBox(height: 20),
      FilledButton.tonal(
        onPressed: paused ? _run : _pause,
        child: Text(paused ? 'Go on' : 'Pause'),
      ),
      const SizedBox(height: 4),
      TextButton(onPressed: _stop, child: const Text('Stop here')),
      const SizedBox(height: 12),
      Text(
        'Stop if you feel dizzy.',
        textAlign: TextAlign.center,
        style: text.bodySmall,
      ),
    ];
  }

  List<Widget> _done(BuildContext context, BreathingWeek? week) => [
    const PageTitle('Well done'),
    const SizedBox(height: 8),
    Text(
      week == null
          ? 'That was $breathingMinutes minutes.'
          : 'That was $breathingMinutes minutes. Today is ticked off: '
                '${week.kept} of $breathingDays days this week.',
    ),
    const SizedBox(height: 20),
    FilledButton(onPressed: _close, child: const Text('Done')),
  ];
}

/// When to breathe in and out, counted, for people who cannot see the lung move.
class BreathingWords extends StatelessWidget {
  const BreathingWords({
    super.key,
    required this.breaths,
    required this.exercise,
    this.paused = false,
  });

  /// The number of breaths so far.
  final Animation<double> breaths;
  final BreathingExercise exercise;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.headlineMedium;
    return AnimatedBuilder(
      animation: breaths,
      builder: (context, _) {
        final at = exercise.phaseAt(breaths.value);
        return Column(
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                paused
                    ? 'Paused'
                    : at.isIn
                    ? 'Breathe in'
                    : 'Breathe out',
                style: style?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            ExcludeSemantics(
              child: Text(paused ? '' : '${at.second}', style: style),
            ),
          ],
        );
      },
    );
  }
}

String _timeLeft(Duration left) {
  final seconds = (left.inMilliseconds / 1000).ceil();
  return '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')} left';
}

/// How full of air the lung is, from the number of breaths so far.
class Lungful extends Animation<double> with AnimationWithParentMixin<double> {
  Lungful(this.parent, this._exercise);
  @override
  final Animation<double> parent;
  final BreathingExercise Function() _exercise;

  @override
  double get value {
    final at = _exercise().phaseAt(parent.value);
    final share = Curves.easeInOutSine.transform(at.share);
    return at.isIn ? share : 1 - share;
  }
}
