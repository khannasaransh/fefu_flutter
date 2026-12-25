import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import '../services/screen_awake.dart';
import 'breathe_screen.dart';
import 'lung_character.dart';
import 'motion.dart';
import 'theme.dart';
import 'trigger_chips.dart';
import 'trigger_words.dart';
import 'words.dart';

/// Something to do and something to think. Where both come from is in
/// docs/research/craving-support.md.
({String todo, String thought}) cravingWords(
  CravingHelp help, {
  required String name,
  required bool mayGoOut,
}) => switch (help) {
  CravingHelp.move => (
    todo: mayGoOut
        ? 'Take a brisk walk, or go up and down some stairs.'
        : 'Walk around indoors, or go up and down some stairs.',
    thought: 'I don’t have to decide about forever. Just this one.',
  ),
  CravingHelp.leave => (
    todo: 'Go to another room, away from cigarettes and anyone smoking.',
    thought: 'I can come back here later.',
  ),
  CravingHelp.breathe => (
    todo:
        'Breathe along with $name. In through your nose, and slowly out '
        'through your lips.',
    thought: 'Just this breath, and then the next one.',
  ),
  CravingHelp.letPass => (
    todo: 'Notice where in your body you feel it, and let it be there.',
    thought: 'Cravings rise and fall. I don’t have to act on this one.',
  ),
};

/// "12 cravings passed", and never that the app did it.
String cravingsPassed(int n) => '$n ${n == 1 ? 'craving' : 'cravings'} passed';

String wantedToSmokeAt(BuildContext context, DateTime at) {
  final clock24 = MediaQuery.alwaysUse24HourFormatOf(context);
  return 'You wanted to smoke at ${clockTime(at, clock24: clock24)}.';
}

/// Goes on with [craving], or with the one under way, or starts one.
void openCraving(BuildContext context, [Craving? craving]) => context.push(
  craving == null ? '/craving' : '/craving?id=${craving.id}',
  extra: openFrom(context),
);

/// Starts the help, from Home and the Plan.
class CravingButton extends StatelessWidget {
  const CravingButton({super.key, this.color});

  /// For where the usual one would not stand out, as in front of the sea.
  final Color? color;

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
    style: FilledButton.styleFrom(
      minimumSize: const Size(64, 44),
      backgroundColor: color,
    ),
    onPressed: () => openCraving(context),
    icon: const Icon(Icons.spa_outlined, size: 20),
    label: const Text('I want to smoke'),
  );
}

/// Help with a craving, which has begun by the time the screen is there
/// (ADR-0046). The lung is calm company here: no health, no cough, no smoke.
class CravingScreen extends ConsumerStatefulWidget {
  const CravingScreen({super.key, this.cravingId});

  /// The id of one to come back to. Null starts one, or goes on with it.
  final String? cravingId;

  @override
  ConsumerState<CravingScreen> createState() => _CravingScreenState();
}

class _CravingScreenState extends ConsumerState<CravingScreen>
    with SingleTickerProviderStateMixin {
  static const _exercise = BreathingExercise.pursedLips;

  String? _id;
  late final Future<void> _begun;
  late final Timer _clock;
  var _awake = false;

  /// Its value is the number of breaths so far.
  late final _breaths = AnimationController.unbounded(
    vsync: this,
    value: 0,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _lungful = Lungful(_breaths, () => _exercise);

  AppStore get _store => ref.read(servicesProvider).store;

  @override
  void initState() {
    super.initState();
    _id = widget.cravingId;
    // After the first frame, which has the help on it already.
    final app = ref.read(appProvider.notifier);
    _begun = _id != null
        ? Future.value()
        : Future(() => app.run((s) async => _id = await s.beginCraving()));
    // Only for the minutes and the question, so it need not be exact. It goes
    // by the start of the craving, so time away from the app counts, too.
    _clock = Timer.periodic(const Duration(seconds: 5), (_) => setState(() {}));
  }

  @override
  void dispose() {
    if (_awake) unawaited(keepScreenOn(false));
    _clock.cancel();
    _breaths.dispose();
    super.dispose();
  }

  /// Also when the screen is closed right after the tap.
  Future<void> _change(
    Future<void> Function(AppStore store, String craving) change,
  ) async {
    final app = ref.read(appProvider.notifier);
    await _begun;
    await app.run((s) => change(s, _id!));
  }

  /// Breathes for as long as that is the help on the screen.
  void _breathe(bool on, {required bool keepOn}) {
    if (on && !_breaths.isAnimating) {
      // Hours of it. Nobody is told how long to go on.
      const many = 1000;
      _breaths.value = 0;
      unawaited(
        _breaths.animateTo(many * 1.0, duration: _exercise.breath * many),
      );
    } else if (!on && _breaths.isAnimating) {
      _breaths.stop();
    }
    if (_awake != keepOn) unawaited(keepScreenOn(_awake = keepOn));
  }

  /// A web page can be opened here directly, with nothing to go back to.
  void _close() => context.canPop() ? context.pop() : context.go('/');

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    if (app == null || app.today == null) return const Scaffold();
    final now = _store.now;
    final craving =
        app.cravings[_id] ??
        app.cravings.underWayAt(now) ??
        // Not stored yet, but the help is the same.
        Craving(id: '', startedAt: now, help: app.cravings.firstHelp);
    final asks = craving.asksAt(now);
    // Hours later there is nothing to get through any more, only an answer.
    final late = craving.end == null && !craving.goesOnAt(now);
    final breathes =
        craving.end == null && !late && craving.help == CravingHelp.breathe;
    // Once there is no answer to the question, nobody may be there any more, so
    // the phone may go to sleep as always.
    _breathe(breathes, keepOn: breathes && !asks);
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
      body: LayoutBuilder(
        builder: (context, box) {
          final company = ExcludeSemantics(
            child: LungCharacter(
              look: app.look,
              // Well and calm here, however it is doing.
              health: 100,
              mood: Mood.content,
              playful: false,
              lungful: breathes ? _lungful : null,
            ),
          );
          // The help has to be in sight at once, so the lung makes room for it.
          final beside = box.maxHeight < 480 && box.maxWidth > box.maxHeight;
          final grown = MediaQuery.textScalerOf(context).scale(14) / 14;
          final page = PageBody(
            // Other words start at the top again.
            key: ValueKey((
              late,
              craving.help,
              craving.stillThereAt,
              craving.end,
            )),
            children: [
              if (!beside) ...[
                SizedBox(
                  height: min(200, box.maxHeight * 0.26) / max(1, grown),
                  child: company,
                ),
                const SizedBox(height: 12),
              ],
              ...switch (craving.end) {
                CravingEnd.smoked => _smoked(
                  context,
                  app,
                  // Not the one before this craving, when this one only came
                  // with a total.
                  cigarette: app.triggers.firstSince(craving.startedAt),
                  canUndo: craving.canUndoAt(now),
                ),
                CravingEnd.passed => _passed(app),
                _ when late => [_question(craving, late: true)],
                null || CravingEnd.noAnswer => _help(
                  context,
                  app,
                  craving,
                  asks: asks,
                  soFar: now.difference(craving.startedAt),
                ),
              },
            ],
          );
          if (!beside) return page;
          return Row(
            children: [
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(left: 20, bottom: 20),
                  child: company,
                ),
              ),
              Expanded(flex: 3, child: page),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _help(
    BuildContext context,
    AppSnapshot app,
    Craving craving, {
    required bool asks,
    required Duration soFar,
  }) {
    final text = Theme.of(context).textTheme;
    // It keeps the user company also while there is no lung.
    final name = app.lung?.name ?? appName, today = app.today!;
    final words = cravingWords(
      craving.help,
      name: name,
      // Only when the air is known to be fine.
      mayGoOut:
          !today.airEstimated && app.oldAirAt == null && !isBadAir(today.pm25),
    );
    return [
      if (asks)
        _question(craving)
      else if (craving.isStubborn) ...[
        const PageTitle('Still strong? That’s normal.'),
        const SizedBox(height: 4),
        const Text('You don’t have to act on it. Let’s try another way.'),
      ] else ...[
        const PageTitle('Glad you’re here.'),
        const SizedBox(height: 4),
        const Text('Let’s get through the next few minutes.'),
      ],
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Do', style: text.labelLarge),
              Semantics(
                liveRegion: true,
                child: Text(words.todo, style: text.titleLarge),
              ),
              if (craving.help == CravingHelp.breathe) ...[
                const SizedBox(height: 12),
                BreathingWords(breaths: _breaths, exercise: _exercise),
                Text(
                  'Stop if you feel dizzy. Do not do this while driving.',
                  textAlign: TextAlign.center,
                  style: text.bodySmall,
                ),
              ],
              const SizedBox(height: 16),
              Text('Think', style: text.labelLarge),
              Text('“${words.thought}”', style: text.titleMedium),
            ],
          ),
        ),
      ),
      if (soFar.inMinutes case final minutes when minutes > 0) ...[
        const SizedBox(height: 8),
        Text(
          '$minutes ${minutes == 1 ? 'minute' : 'minutes'} so far',
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
      ],
      const SizedBox(height: 16),
      if (craving.help != CravingHelp.breathe) ...[
        FilledButton.tonal(
          onPressed: () =>
              _change((s, id) => s.tryHelp(id, CravingHelp.breathe)),
          child: Text('Breathe with $name'),
        ),
        const SizedBox(height: 8),
      ],
      OutlinedButton(
        onPressed: () => _change((s, id) => s.tryHelp(id, craving.nextHelp)),
        child: const Text('Something else'),
      ),
      if (!asks) ...[
        const SizedBox(height: 4),
        TextButton(onPressed: _smoke, child: const Text('I smoked')),
      ],
      if (craving.isStubborn) ...[
        const SizedBox(height: 12),
        _SomeoneToTalkTo(country: app.place?.country),
      ],
    ];
  }

  Widget _question(Craving craving, {bool late = false}) => _Question(
    // The time of one from hours ago, and null for one that goes on.
    startedAt: late ? craving.startedAt : null,
    onPassed: () => _change((s, id) => s.endCraving(id, CravingEnd.passed)),
    onStillThere: () => _change((s, id) => s.stillThere(id)),
    onSmoked: _smoke,
  );

  void _smoke() => _change((s, id) => s.endCraving(id, CravingEnd.smoked));

  List<Widget> _passed(AppSnapshot app) => [
    const PageTitle('You got through that one.'),
    const SizedBox(height: 8),
    Text('${cravingsPassed(app.cravings.passed)}. You find them in Trends.'),
    const SizedBox(height: 20),
    FilledButton(onPressed: _close, child: const Text('Done')),
  ];

  /// No blame, and no lung that suffers. What matters now is to go on.
  List<Widget> _smoked(
    BuildContext context,
    AppSnapshot app, {
    required Cigarette? cigarette,
    required bool canUndo,
  }) {
    final text = Theme.of(context).textTheme;
    final free = app.smokeFreeDays;
    return [
      const PageTitle('Logged. Thanks for being honest.'),
      const SizedBox(height: 8),
      if (free != null && free.inAll > 0) ...[
        const Text('One cigarette doesn’t erase your smoke-free days.'),
        const SizedBox(height: 4),
        Text(smokeFreeLine(free), style: text.titleMedium),
      ] else
        const Text('One cigarette doesn’t decide the rest of your day.'),
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('For the rest of today', style: text.labelLarge),
              Text(
                'Put your cigarettes out of reach, somewhere you have to get '
                'up and go to.',
                style: text.titleLarge,
              ),
            ],
          ),
        ),
      ),
      if (cigarette != null) ...[
        const SizedBox(height: 16),
        Text(triggerQuestion, style: text.titleMedium),
        const Text('You can skip this.'),
        const SizedBox(height: 4),
        TriggerChips(
          picked: cigarette.trigger,
          onPick: (trigger) =>
              _change((s, _) => s.setTrigger(cigarette.id, trigger)),
        ),
      ],
      const SizedBox(height: 20),
      FilledButton(onPressed: _close, child: const Text('Done')),
      if (canUndo) ...[
        const SizedBox(height: 4),
        TextButton(
          onPressed: () => _change((s, id) => s.undoCravingSmoke(id)),
          child: const Text('Undo, I didn’t smoke'),
        ),
      ],
    ];
  }
}

class _Question extends StatelessWidget {
  const _Question({
    required this.startedAt,
    required this.onPassed,
    required this.onStillThere,
    required this.onSmoked,
  });
  final DateTime? startedAt;
  final VoidCallback onPassed;
  final VoidCallback onStillThere;
  final VoidCallback onSmoked;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        liveRegion: true,
        child: PageTitle(
          startedAt == null ? 'How is it now?' : 'How did it go?',
        ),
      ),
      if (startedAt case final at?) ...[
        const SizedBox(height: 4),
        Text(wantedToSmokeAt(context, at)),
      ],
      const SizedBox(height: 12),
      for (final (words, onTap) in [
        ('It passed', onPassed),
        ('Still there', onStillThere),
        ('I smoked', onSmoked),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          // Alike, because none of them is the right answer.
          child: FilledButton.tonal(onPressed: onTap, child: Text(words)),
        ),
    ],
  );
}

class _SomeoneToTalkTo extends StatelessWidget {
  const _SomeoneToTalkTo({required this.country});
  final String? country;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.support_agent),
      title: const Text('Or talk to someone'),
      subtitle: Text('${quitline(country)}\n\n${someoneForLowMood(country)}'),
    ),
  );
}
