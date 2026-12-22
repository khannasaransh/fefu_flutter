import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import '../lung3d/lung_3d.dart';

import 'number_dialog.dart';
import 'theme.dart';
import 'words.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  var _coughs = 0;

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

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    final lung = app?.lung;
    if (app == null || lung == null) return const Scaffold();

    final theme = Theme.of(context);
    final today = lung.today, state = lung.state;
    final logged = today.logged ?? 0;
    final index = aqi(app.aqiScale, today.pm25);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final log = [
      const Icon(Icons.smoking_rooms),
      const Flexible(
        child: Text('Log a cigarette', textAlign: TextAlign.center),
      ),
    ];
    void onLog() {
      setState(() => _coughs++);
      _run((s) => s.logCigarette());
    }

    return Scaffold(
      body: PageBody(
        children: [
          if (app.askSmokeFree) ...[
            _EveningCard(
              onYes: () => _run((s) => s.confirmSmokeFree()),
              onNo: _setTotal,
            ),
            const SizedBox(height: 16),
          ],
          Text(
            lung.name,
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 320,
            child: Semantics(
              image: true,
              label:
                  '${lung.name}: ${state.mood.name}, '
                  'health ${state.health.round()} of 100',
              child: Lung3D(state: state, coughs: _coughs),
            ),
          ),
          Center(
            child: TextButton.icon(
              onPressed: () => context.push('/explore'),
              icon: const Icon(Icons.threed_rotation),
              label: const Text('Explore in 3D'),
            ),
          ),
          Text(
            moodLine(lung.name, state.mood),
            textAlign: TextAlign.center,
            style: state.isCritical
                ? TextStyle(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  )
                : null,
          ),
          const SizedBox(height: 20),
          Text(
            '${cigarettes(logged + today.airDose)} today',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            today.airEstimated && today.pm25 == 0
                ? '$logged smoked · No air data yet'
                : '${today.airDose.toStringAsFixed(1)} from air · '
                      '$logged smoked',
            textAlign: TextAlign.center,
          ),
          if (today.pm25 > 0)
            Text(
              'AQI ${index.value} · ${index.label}'
              '${today.airEstimated ? ' · latest known' : ''}',
              textAlign: TextAlign.center,
              style: quiet,
            ),
          Text(
            app.place?.shortLabel ?? '',
            textAlign: TextAlign.center,
            style: quiet,
          ),
          const SizedBox(height: 20),
          if (app.habits.smokes || logged > 0)
            FilledButton(
              onPressed: onLog,
              child: Row(mainAxisSize: .min, spacing: 8, children: log),
            )
          else
            OutlinedButton(
              onPressed: onLog,
              child: Row(mainAxisSize: .min, spacing: 8, children: log),
            ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              if (logged > 0)
                TextButton(
                  onPressed: () => _run((s) => s.undoCigarette()),
                  child: const Text('Undo'),
                ),
              TextButton(
                onPressed: _setTotal,
                child: const Text('Set today’s total'),
              ),
            ],
          ),
          Center(
            child: FilterChip(
              avatar: const Icon(Icons.masks),
              label: const Text('Wore an N95 outside'),
              selected: today.n95,
              showCheckmark: false,
              onSelected: (worn) => _run((s) => s.setN95(worn)),
            ),
          ),
          Center(
            child: TextButton.icon(
              onPressed: () => context.go('/plan'),
              icon: const Icon(Icons.checklist),
              label: Text(switch (app.plan?.today) {
                null || [] => 'See what would help most',
                final steps =>
                  'Today’s plan: '
                      '${steps.where((s) => s.state == PlanStepState.done).length} '
                      'of ${steps.length} done',
              }),
            ),
          ),
          const SizedBox(height: 16),
          _Meter(label: 'Health', value: state.health),
          const SizedBox(height: 16),
          _Meter(label: 'Immunity', value: state.immunity),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Figure(
                  label: 'Lung age',
                  value: state.lungAge.toStringAsFixed(1),
                ),
              ),
              Expanded(
                child: _Figure(
                  label: 'Lifespan at this rate',
                  value: state.projectedLifespan.toStringAsFixed(1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Estimate, not medical advice.',
            textAlign: TextAlign.center,
            style: quiet,
          ),
        ],
      ),
    );
  }
}

class _EveningCard extends StatelessWidget {
  const _EveningCard({required this.onYes, required this.onNo});
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Smoke-free today?',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          const Text('Without an answer, today counts as a usual day.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: onYes, child: const Text('Yes, smoke-free')),
          TextButton(onPressed: onNo, child: const Text('No, enter how many')),
        ],
      ),
    ),
  );
}

class _Meter extends StatelessWidget {
  const _Meter({required this.label, required this.value});
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(child: Text(label)),
            Text('${value.round()} / 100'),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: value / 100,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    ),
  );
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(value, style: Theme.of(context).textTheme.headlineSmall),
      Text(label, textAlign: TextAlign.center),
    ],
  );
}
