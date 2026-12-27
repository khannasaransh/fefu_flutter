import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import 'enter_key.dart';
import 'number_dialog.dart';
import 'theme.dart';

class CatchUpScreen extends ConsumerStatefulWidget {
  const CatchUpScreen({super.key});
  @override
  ConsumerState<CatchUpScreen> createState() => _CatchUpScreenState();
}

class _CatchUpScreenState extends ConsumerState<CatchUpScreen> {
  int? _perDay;

  /// Enter can come before the last key is drawn, so this looks again.
  Future<void> _answer() async {
    final perDay = _perDay;
    if (perDay == null) return;
    if (!await isNoTypo(context, perDay, above: _askAbove) || !mounted) return;
    await ref
        .read(appProvider.notifier)
        .run((s) => s.answerCatchUp(perDay.toDouble()));
  }

  int get _askAbove =>
      asksAbove(ref.read(appProvider).value?.habits.baseline ?? 0);

  @override
  Widget build(BuildContext context) {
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
            onEditingComplete: stayUntil(
              _perDay != null && _perDay! <= _askAbove,
            ),
            onSubmitted: (_) => _answer(),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _perDay == null ? null : _answer,
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }
}
