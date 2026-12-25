import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'theme.dart';
import 'trends_screen.dart' show seriesColours;
import 'trigger_chips.dart';
import 'trigger_words.dart';
import 'words.dart';

/// What sets off the user's cigarettes and when, with a way to put each one
/// right (ADR-0050).
class TriggersScreen extends ConsumerStatefulWidget {
  const TriggersScreen({super.key});
  @override
  ConsumerState<TriggersScreen> createState() => _TriggersScreenState();
}

class _TriggersScreenState extends ConsumerState<TriggersScreen> {
  static const _more = 20;
  var _shown = 5;

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    if (app == null) return const Scaffold();
    final log = app.triggers;
    final counts = log.counts, byTime = log.byTime;
    final timed = byTime.fold(0, (sum, n) => sum + n);
    final most = counts.isEmpty ? 0 : counts.first.times;
    final clock24 = MediaQuery.alwaysUse24HourFormatOf(context);

    /// "9 AM to 12 PM", which fits on one line without the minutes.
    String block(int i) => [
      for (final n in [i, i + 1])
        clockTime(
          DateTime(2000, 1, 1, n * TriggerLog.hoursInBlock),
          clock24: clock24,
        ).replaceFirst(clock24 ? '' : ':00', ''),
    ].join(' to ');
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/trends'),
        ),
        title: const Text('What sets it off'),
      ),
      body: PageBody(
        children: [
          if (log.all.isEmpty)
            const Text(
              'After you log a cigarette on the home screen, you can say what '
              'set it off with one tap. Here you then see what comes up most, '
              'and at what time of day.',
            )
          else ...[
            Text(
              log.answered < enoughAnswers
                  ? '${triggerLine(log)}. Once there are more, the Plan can '
                        'suggest a step that fits.'
                  : '${triggerLine(log)}.',
            ),
            const SizedBox(height: 4),
            const Text(
              'Reasons and times are from the last $triggerWeeks weeks.',
            ),
            if (counts.isNotEmpty) ...[
              const SectionTitle('Reasons'),
              Card(
                child: _Bars([
                  for (final (:trigger, :times) in counts)
                    (triggerName(trigger), times),
                ], most: most),
              ),
            ],
            if (timed > 0) ...[
              const SectionTitle('Times of day'),
              Card(
                child: _Bars([
                  for (final (i, n) in byTime.indexed)
                    if (n > 0) (block(i), n),
                ], most: byTime.reduce(max)),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text(
                  'Only cigarettes that you log one by one have a time.',
                ),
              ),
            ],
            const SectionTitle('Your last cigarettes'),
            Card(
              child: Column(
                children: [
                  for (final c in log.all.reversed.take(_shown))
                    ListTile(
                      title: Text(smokedAt(context, c)),
                      subtitle: Text(switch (c.trigger) {
                        null => 'No reason yet',
                        final trigger => triggerName(trigger),
                      }),
                      trailing: Icon(
                        c.trigger == null ? Icons.add : Icons.edit_outlined,
                        size: 20,
                      ),
                      onTap: () => askTrigger(
                        context,
                        c,
                        onPick: (trigger) => ref
                            .read(appProvider.notifier)
                            .run((s) => s.setTrigger(c.id, trigger)),
                      ),
                    ),
                  if (log.all.length > _shown)
                    TextButton(
                      onPressed: () => setState(() => _shown += _more),
                      child: const Text('Show earlier ones'),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A name, a bar and a number in each row. The number says all that the bar
/// does.
class _Bars extends StatelessWidget {
  const _Bars(this.rows, {required this.most});
  final List<(String, int)> rows;
  final int most;

  @override
  Widget build(BuildContext context) {
    final colour = seriesColours(context).smoked;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        spacing: 12,
        children: [
          for (final (name, n) in rows)
            MergeSemantics(
              child: Row(
                spacing: 12,
                children: [
                  Expanded(flex: 4, child: Text(name)),
                  Expanded(
                    flex: 5,
                    child: ExcludeSemantics(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: most == 0 ? 0 : n / most,
                          child: Container(
                            height: 12,
                            decoration: BoxDecoration(
                              color: colour,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 36),
                    child: Text('$n', textAlign: TextAlign.end),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
