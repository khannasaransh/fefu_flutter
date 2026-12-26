import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import 'theme.dart';
import 'words.dart';

String causeOf(DeathCause cause) => switch (cause) {
  DeathCause.crisis => 'A crisis, after heavy exposure and infections',
  DeathCause.lifespan => 'Reached the end of its lifespan',
};

/// Shown after a death. What a new lung costs is never on this page
/// (ADR-0035).
class MemorialScreen extends ConsumerWidget {
  const MemorialScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(appProvider).value?.memorials.firstOrNull;
    if (m == null) return const Scaffold();
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: PageBody(
        children: [
          const SizedBox(height: 40),
          Text('${m.name} has died', style: text.headlineMedium),
          const SizedBox(height: 12),
          Text('${causeOf(m.cause)}.'),
          const SizedBox(height: 24),
          for (final (label, value) in [
            ('Reached age', m.age.toStringAsFixed(1)),
            (
              'With you for',
              m.daysLived == 1 ? '1 day' : '${m.daysLived} days',
            ),
            ('Average day', cigarettes(m.averageDose)),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                spacing: 16,
                children: [
                  Text(label),
                  Expanded(
                    child: Text(
                      value,
                      style: text.titleMedium,
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          const Text('An estimate from averages, not a prediction about you.'),
          const SizedBox(height: 32),
          FilledButton(
            onPressed: () => context.push('/new-lung'),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }
}
