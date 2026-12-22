import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import 'theme.dart';

class CatchUpScreen extends ConsumerStatefulWidget {
  const CatchUpScreen({super.key});
  @override
  ConsumerState<CatchUpScreen> createState() => _CatchUpScreenState();
}

class _CatchUpScreenState extends ConsumerState<CatchUpScreen> {
  int? _perDay;

  @override
  Widget build(BuildContext context) {
    final perDay = _perDay;
    final answer = perDay == null
        ? null
        : () => ref
              .read(appProvider.notifier)
              .run((s) => s.answerCatchUp(perDay.toDouble()));
    return Scaffold(
      body: PageBody(
        children: [
          const SizedBox(height: 48),
          Text(
            'Welcome back',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          const Text(
            'Roughly how many cigarettes a day did you smoke while you were '
            'away? Enter 0 if you were smoke-free.',
          ),
          const SizedBox(height: 24),
          TextField(
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            decoration: const InputDecoration(labelText: 'Cigarettes a day'),
            onChanged: (v) => setState(() => _perDay = int.tryParse(v)),
            onSubmitted: (_) => answer?.call(),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: answer, child: const Text('Continue')),
        ],
      ),
    );
  }
}
