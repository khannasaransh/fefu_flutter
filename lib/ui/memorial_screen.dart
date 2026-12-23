import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_state.dart';
import 'theme.dart';
import 'words.dart';

String causeOf(Memorial m) => switch (m.cause) {
  DeathCause.crisis => 'A crisis, after heavy exposure and infections',
  DeathCause.lifespan => 'Reached the end of its lifespan',
};

/// Shown after a death, until a new lung is started.
class MemorialScreen extends ConsumerStatefulWidget {
  const MemorialScreen({super.key});
  @override
  ConsumerState<MemorialScreen> createState() => _MemorialScreenState();
}

class _MemorialScreenState extends ConsumerState<MemorialScreen> {
  var _name = '';

  /// Enter can come before the last key is drawn, so this looks again.
  void _start() {
    if (_name.isEmpty) return;
    ref.read(appProvider.notifier).run((s) => s.startNewLung(_name));
  }

  @override
  Widget build(BuildContext context) {
    final m = ref.watch(appProvider).value?.memorials.firstOrNull;
    if (m == null) return const Scaffold();
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: PageBody(
        children: [
          const SizedBox(height: 40),
          Text('${m.name} has died', style: text.headlineMedium),
          const SizedBox(height: 12),
          Text('${causeOf(m)}.'),
          const SizedBox(height: 24),
          for (final (label, value) in [
            ('Reached age', m.age.toStringAsFixed(1)),
            ('With you for', '${m.daysLived} days'),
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
          Text('A new, healthy lung is ready', style: text.titleLarge),
          const SizedBox(height: 16),
          TextField(
            maxLength: 20,
            decoration: const InputDecoration(labelText: 'Name it'),
            onChanged: (v) => setState(() => _name = v.trim()),
            onSubmitted: (_) => _start(),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _name.isEmpty ? null : _start,
            child: const Text('Start again'),
          ),
        ],
      ),
    );
  }
}
