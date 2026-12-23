import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';

import 'hold_to_log.dart';
import 'mochi_lung.dart';
import 'number_dialog.dart';
import 'open_sky.dart';
import 'place_sheet.dart';
import 'words.dart';

/// The lung standing in the air it breathes. On phones the details slide up
/// from below and there are no tabs; wide windows show them at the side
/// (ADR-0028).
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _sheet = DraggableScrollableController();
  var _coughs = 0;

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(AppStore) change) =>
      ref.read(appProvider.notifier).run(change);

  /// Starts from [soFar], or from nothing when the user has yet to answer.
  Future<void> _setTotal([int? soFar]) async {
    final count = await askNumber(
      context,
      title: 'Cigarettes smoked today',
      label: 'So far',
      initial: soFar,
    );
    if (count != null) await _run((s) => s.setTodayTotal(count));
  }

  void _log() {
    setState(() => _coughs++);
    _run((s) => s.logCigarette());
  }

  void _heldTooShort() => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(
        duration: Duration(seconds: 2),
        content: Text('Keep holding to log a cigarette.'),
      ),
    );

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    final lung = app?.lung;
    if (app == null || lung == null) return const Scaffold();
    final sky = OpenSky(pm25: lung.today.pm25);

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, box) {
          // A low window has no height to spare for a sheet.
          if (box.maxWidth >= (box.maxHeight < 480 ? 560 : 680)) {
            return Row(
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      sky,
                      SafeArea(child: _stage(app, lung)),
                    ],
                  ),
                ),
                SizedBox(
                  width: min(340, box.maxWidth * 0.36),
                  child: SafeArea(
                    left: false,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
                      children: [
                        _Figures(state: lung.state),
                        const SizedBox(height: 16),
                        const _Meanings(),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }
          final inset = MediaQuery.paddingOf(context).bottom;
          final scaler = MediaQuery.textScalerOf(context);
          // What shows of the sheet when it is down: its handle, the three
          // figures and the disclaimer. Only the handle where the lung and
          // its buttons need the height.
          final figures = scaler.scale(68) + 16;
          final roomy =
              box.maxHeight - _handleHeight - figures - inset >
              370 + scaler.scale(190);
          final peek = _handleHeight + (roomy ? figures : 0) + inset;
          final low = min(peek / box.maxHeight, 0.5);
          return Stack(
            fit: StackFit.expand,
            children: [
              sky,
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.only(bottom: low * box.maxHeight),
                  child: _stage(app, lung),
                ),
              ),
              DraggableScrollableSheet(
                controller: _sheet,
                initialChildSize: low,
                minChildSize: low,
                maxChildSize: 0.6,
                snap: true,
                builder: (context, scroll) => _Sheet(
                  scroll: scroll,
                  handle: IconButton(
                    tooltip: 'More about ${lung.name}',
                    onPressed: () => _sheet.animateTo(
                      _sheet.size > low + 0.05 ? low : 0.6,
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOut,
                    ),
                    icon: ListenableBuilder(
                      listenable: _sheet,
                      builder: (_, _) => Icon(
                        _sheet.isAttached && _sheet.size > low + 0.05
                            ? Icons.keyboard_arrow_down
                            : Icons.keyboard_arrow_up,
                      ),
                    ),
                  ),
                  children: [
                    // Keeps the figures out of sight behind the system's bar.
                    if (!roomy) SizedBox(height: inset),
                    ..._details(lung, gap: roomy ? inset : 0),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _stage(AppSnapshot app, Lung lung) {
    final top = _TopRow(app: app, lung: lung);
    final tally = _Tally(
      lung: lung,
      onSetTotal: () => _setTotal(lung.today.logged ?? 0),
      onUndo: () => _run((s) => s.undoCigarette()),
    );
    final view = _LungView(lung: lung, coughs: _coughs);
    final evening = app.askSmokeFree
        ? _EveningCard(
            onYes: () => _run((s) => s.confirmSmokeFree()),
            onNo: _setTotal,
          )
        : null;
    final actions = _Actions(
      app: app,
      worn: lung.today.n95,
      quiet: !app.habits.smokes && (lung.today.logged ?? 0) == 0,
      onLog: _log,
      onShort: _heldTooShort,
      onN95: () => _run((s) => s.setN95(!lung.today.n95)),
    );
    return LayoutBuilder(
      builder: (context, box) {
        // Low and wide, such as a phone on its side: the lung goes beside the
        // words, so neither gets squeezed.
        if (box.maxHeight < 560 && box.maxWidth >= 400) {
          // Large text over the lung would leave it no height.
          final large = MediaQuery.textScalerOf(context).scale(10) > 13;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      if (!large) top,
                      Expanded(child: view),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            child: Column(
                              children: [if (large) top, tally, ?evening],
                            ),
                          ),
                        ),
                      ),
                      actions,
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        // Fills the height when there is room, and scrolls when there is not.
        // The buttons stay in reach either way.
        return Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                      child: Column(
                        children: [
                          top,
                          const SizedBox(height: 4),
                          tally,
                          if (evening != null) ...[
                            const SizedBox(height: 8),
                            evening,
                            const SizedBox(height: 8),
                          ],
                          Expanded(child: view),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: actions,
            ),
          ],
        );
      },
    );
  }

  /// [gap] keeps the links out of sight while only the figures show.
  List<Widget> _details(Lung lung, {required double gap}) {
    Widget link(IconData icon, String title, String detail, String path) =>
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(detail),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.go(path),
        );
    return [
      _Figures(state: lung.state, onExplain: _explain),
      SizedBox(height: 12 + gap),
      link(Icons.show_chart, 'Trends', 'Day by day, and past lungs', '/trends'),
      link(
        Icons.settings,
        'Settings',
        'City, habits and reminders',
        '/settings',
      ),
      SizedBox(height: 16 + MediaQuery.paddingOf(context).bottom),
    ];
  }

  Future<void> _explain() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: _Meanings(),
      ),
    ),
  );
}

const _handleHeight = 40.0;

/// Where the air is from, and what the official index calls it.
class _TopRow extends StatelessWidget {
  const _TopRow({required this.app, required this.lung});
  final AppSnapshot app;
  final Lung lung;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = lung.today;
    final index = aqi(app.aqiScale, today.pm25);
    final bold = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 8,
      children: [
        Flexible(
          flex: 2,
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => choosePlace(context),
            child: Semantics(
              button: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 4,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Icon(
                      Icons.location_on,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    Flexible(
                      child: Text(
                        app.place?.shortLabel ?? 'Set your city',
                        style: bold,
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down, size: 18),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (today.pm25 > 0)
          Flexible(
            flex: 3,
            child: _Pill(
              child: Text(
                'AQI ${index.value} · ${index.label}'
                '${today.airEstimated ? ' · latest known' : ''}',
                style: bold,
              ),
            ),
          ),
      ],
    );
  }
}

/// Today in cigarettes, and how to put it right.
class _Tally extends StatelessWidget {
  const _Tally({
    required this.lung,
    required this.onSetTotal,
    required this.onUndo,
  });
  final Lung lung;
  final VoidCallback onSetTotal;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final today = lung.today, logged = today.logged ?? 0;
    final noAir = today.airEstimated && today.pm25 == 0;
    return Column(
      children: [
        Text(
          'Today ${lung.name} has breathed',
          style: text.titleMedium,
          textAlign: TextAlign.center,
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            cigarettes(logged + today.airDose),
            style: text.displaySmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Text(
              noAir
                  ? 'No air data yet'
                  : '${today.airDose.toStringAsFixed(1)} from the air',
            ),
            Tooltip(
              message: 'Set today’s total',
              child: TextButton.icon(
                style: _small.copyWith(
                  backgroundColor: WidgetStatePropertyAll(
                    Theme.of(
                      context,
                    ).colorScheme.surface.withValues(alpha: 0.8),
                  ),
                ),
                onPressed: onSetTotal,
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: Text('$logged smoked'),
              ),
            ),
            if (logged > 0)
              IconButton(
                tooltip: 'Undo the last one',
                color: Theme.of(context).colorScheme.primary,
                onPressed: onUndo,
                icon: const Icon(Icons.undo, size: 20),
              ),
          ],
        ),
      ],
    );
  }

  static final _small = TextButton.styleFrom(
    minimumSize: const Size(48, 36),
    padding: const EdgeInsets.symmetric(horizontal: 12),
  );
}

class _LungView extends StatelessWidget {
  const _LungView({required this.lung, required this.coughs});
  final Lung lung;
  final int coughs;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final state = lung.state;
    return Column(
      children: [
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 170),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Semantics(
                  image: true,
                  label:
                      '${lung.name}: ${state.mood.name}, '
                      'health ${state.health.round()} of 100',
                  child: MochiLung(
                    health: state.health,
                    mood: state.mood,
                    coughs: coughs,
                  ),
                ),
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton.filledTonal(
                    tooltip: 'Explore in 3D',
                    style: IconButton.styleFrom(
                      backgroundColor: colors.surface.withValues(alpha: 0.8),
                      foregroundColor: colors.primary,
                    ),
                    onPressed: () => context.push('/explore'),
                    icon: const Icon(Icons.threed_rotation),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        if (state.isCritical)
          _Pill(
            color: colors.errorContainer,
            child: Text(
              moodLine(lung.name, state.mood),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.onErrorContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        else
          Text(moodLine(lung.name, state.mood), textAlign: TextAlign.center),
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.app,
    required this.worn,
    required this.quiet,
    required this.onLog,
    required this.onShort,
    required this.onN95,
  });
  final AppSnapshot app;
  final bool worn;
  final bool quiet;
  final VoidCallback onLog;
  final VoidCallback onShort;
  final VoidCallback onN95;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            flex: 4,
            child: _RoundAction(
              icon: worn ? Icons.check : Icons.masks,
              label: worn ? 'N95 on' : 'Wore N95',
              on: worn,
              onTap: onN95,
            ),
          ),
          Expanded(
            flex: 5,
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: HoldToLog(
                    onDone: onLog,
                    onShort: onShort,
                    quiet: quiet,
                  ),
                ),
                const SizedBox(height: 6),
                const ExcludeSemantics(child: _ActionLabel('Hold to log one')),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: _RoundAction(
              icon: Icons.checklist,
              label: switch (app.plan?.today) {
                null || [] => 'Plan',
                final steps =>
                  'Plan '
                      '${steps.where((s) => s.state == PlanStepState.done).length} '
                      'of ${steps.length}',
              },
              onTap: () => context.go('/plan'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.on,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// For buttons that switch something on and off.
  final bool? on;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final lit = on ?? false;
    return MergeSemantics(
      child: Semantics(
        button: true,
        toggled: on,
        child: Column(
          children: [
            Material(
              color: lit ? colors.primary : colors.surface,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: SizedBox.square(
                  dimension: 58,
                  child: Icon(
                    icon,
                    color: lit ? colors.onPrimary : colors.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            _ActionLabel(label),
          ],
        ),
      ),
    );
  }
}

class _ActionLabel extends StatelessWidget {
  const _ActionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.child, this.color});
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color:
          color ?? Theme.of(context).colorScheme.surface.withValues(alpha: 0.8),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: child,
    ),
  );
}

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.scroll,
    required this.handle,
    required this.children,
  });
  final ScrollController scroll;
  final Widget handle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    elevation: 12,
    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
    clipBehavior: Clip.antiAlias,
    // A mouse can pull it up too.
    child: ScrollConfiguration(
      behavior: ScrollConfiguration.of(
        context,
      ).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
      child: ListView(
        controller: scroll,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          SizedBox(height: _handleHeight, child: handle),
          ...children,
        ],
      ),
    ),
  );
}

class _EveningCard extends StatelessWidget {
  const _EveningCard({required this.onYes, required this.onNo});
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Smoke-free today?',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Text('Without an answer, today counts as a usual day.'),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: onNo,
                  child: const Text('No, enter how many'),
                ),
                FilledButton(
                  onPressed: onYes,
                  child: const Text('Yes, smoke-free'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// How the lung is doing, in numbers.
class _Figures extends StatelessWidget {
  const _Figures({required this.state, this.onExplain});
  final LungState state;

  /// Opens the meanings, where they are not already beside the numbers.
  final VoidCallback? onExplain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final explain = onExplain;
    final figures = Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (label, value) in [
              ('Health', '${state.health.round()}'),
              ('Immunity', '${state.immunity.round()}'),
              ('Lung age', state.lungAge.toStringAsFixed(1)),
              ('Lifespan', state.projectedLifespan.toStringAsFixed(1)),
            ])
              Expanded(
                child: _Figure(label: label, value: value),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            Flexible(
              child: Text(
                'Estimate, not medical advice',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
            if (explain != null)
              Icon(Icons.info_outline, size: 16, color: muted),
          ],
        ),
      ],
    );
    if (explain == null) return figures;
    return Tooltip(
      message: 'What these numbers mean',
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: explain,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: figures,
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: text.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _Meanings extends StatelessWidget {
  const _Meanings();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('What the numbers mean', style: text.titleMedium),
        for (final (name, meaning) in const [
          (
            'Health',
            'How well the lung is, out of 100. Clean days heal it, but scars '
                'stay.',
          ),
          (
            'Immunity',
            'Its defences, out of 100. When they are low, it can catch an '
                'infection.',
          ),
          ('Lung age', 'In years. It ages ten days for each of yours.'),
          (
            'Lifespan',
            'The age it would reach if the last week’s exposure continued.',
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: text.titleSmall),
                Text(meaning),
              ],
            ),
          ),
      ],
    );
  }
}
