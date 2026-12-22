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

  Future<void> _setTotal() async {
    final count = await askNumber(
      context,
      title: 'Cigarettes smoked today',
      label: 'So far today',
    );
    if (count != null) await _run((s) => s.setTodayTotal(count));
  }

  void _log() {
    setState(() => _coughs++);
    _run((s) => s.logCigarette());
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    final lung = app?.lung;
    if (app == null || lung == null) return const Scaffold();
    final sky = OpenSky(pm25: lung.today.pm25);

    return Scaffold(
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
                      children: _details(app, lung),
                    ),
                  ),
                ),
              ],
            );
          }
          // What shows of the sheet when it is down: its handle, the three
          // figures and the disclaimer.
          final inset = MediaQuery.paddingOf(context).bottom;
          final peek = 54 + MediaQuery.textScalerOf(context).scale(68) + inset;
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
                    icon: const _Handle(),
                  ),
                  children: _details(app, lung),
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
      onSetTotal: _setTotal,
      onUndo: () => _run((s) => s.undoCigarette()),
    );
    final view = _LungView(lung: lung, coughs: _coughs);
    final actions = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (app.askSmokeFree)
          _EveningCard(
            onYes: () => _run((s) => s.confirmSmokeFree()),
            onNo: _setTotal,
          ),
        _Actions(
          app: app,
          worn: lung.today.n95,
          quiet: !app.habits.smokes && (lung.today.logged ?? 0) == 0,
          onLog: _log,
          onN95: () => _run((s) => s.setN95(!lung.today.n95)),
        ),
      ],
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
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(children: [if (large) top, tally, actions]),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        // Fills the height when there is room, and scrolls when there is not.
        return CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                child: Column(
                  children: [
                    top,
                    const SizedBox(height: 10),
                    tally,
                    Expanded(child: view),
                    const SizedBox(height: 8),
                    actions,
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _details(AppSnapshot app, Lung lung) {
    final theme = Theme.of(context);
    final state = lung.state;
    Widget link(
      IconData icon,
      String title,
      String detail,
      VoidCallback onTap,
    ) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(detail),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, value) in [
            ('Health', '${state.health.round()}'),
            ('Immunity', '${state.immunity.round()}'),
            ('Lung age', state.lungAge.toStringAsFixed(1)),
          ])
            Expanded(
              child: _Figure(label: label, value: value),
            ),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        'Estimate, not medical advice.',
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 16),
      const Divider(height: 1),
      const SizedBox(height: 8),
      link(
        Icons.hourglass_bottom,
        'Projected lifespan ${state.projectedLifespan.toStringAsFixed(1)}',
        'If the last week’s exposure continued',
        () => context.go('/trends'),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: const Icon(Icons.air),
        title: const Text('Home has an air purifier'),
        value: app.habits.purifier,
        onChanged: (on) => _run((s) => s.updateHabits(purifier: on)),
      ),
      link(
        Icons.show_chart,
        'Trends',
        'Day by day, and past lungs',
        () => context.go('/trends'),
      ),
      link(
        Icons.settings,
        'Settings',
        'City, habits and reminders',
        () => context.go('/settings'),
      ),
      SizedBox(height: 16 + MediaQuery.paddingOf(context).bottom),
    ];
  }
}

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
    return Column(
      children: [
        Text(
          '${lung.name} has breathed',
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
        Tooltip(
          message: 'Set today’s total',
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: onSetTotal,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Flexible(
                    child: Text(
                      today.airEstimated && today.pm25 == 0
                          ? 'today · $logged smoked, no air data yet'
                          : 'today · ${today.airDose.toStringAsFixed(1)} from '
                                'the air, $logged smoked',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const Icon(Icons.edit_outlined, size: 16),
                ],
              ),
            ),
          ),
        ),
        if (logged > 0)
          TextButton.icon(
            onPressed: onUndo,
            icon: const Icon(Icons.undo, size: 18),
            label: const Text('Undo'),
          ),
      ],
    );
  }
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
    required this.onN95,
  });
  final AppSnapshot app;
  final bool worn;
  final bool quiet;
  final VoidCallback onLog;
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
            child: _RoundAction(
              icon: worn ? Icons.check : Icons.masks,
              label: worn ? 'N95 on' : 'Wore N95',
              on: worn,
              onTap: onN95,
            ),
          ),
          Expanded(
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: HoldToLog(onDone: onLog, quiet: quiet),
                ),
                const SizedBox(height: 6),
                const ExcludeSemantics(child: _ActionLabel('Hold to log one')),
              ],
            ),
          ),
          Expanded(
            child: _RoundAction(
              icon: Icons.checklist,
              label: switch (app.plan?.today) {
                null || [] => 'What helps',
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
          SizedBox(height: 36, child: handle),
          ...children,
        ],
      ),
    ),
  );
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 5,
    decoration: BoxDecoration(
      color: Theme.of(
        context,
      ).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(5),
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
      margin: EdgeInsets.zero,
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
          Text(
            value,
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(label, textAlign: TextAlign.center, style: text.bodySmall),
        ],
      ),
    );
  }
}
