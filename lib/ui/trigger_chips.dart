import 'package:flutter/material.dart';

import '../data/app_store.dart';
import 'theme.dart';
import 'trigger_words.dart';
import 'words.dart';

/// All triggers at once, so that one tap is always enough. A tap on the
/// [picked] one takes it back.
class TriggerChips extends StatelessWidget {
  const TriggerChips({super.key, required this.picked, required this.onPick});
  final Trigger? picked;
  final ValueChanged<Trigger?> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final trigger in Trigger.values)
        ChoiceChip(
          label: Text(triggerName(trigger)),
          // Three rows on most phones, to leave the lung as much room as
          // possible, and still easy to hit.
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
          materialTapTargetSize: MaterialTapTargetSize.padded,
          showCheckmark: false,
          selected: trigger == picked,
          onSelected: (on) => onPick(on ? trigger : null),
        ),
    ],
  );
}

/// Asks what set off [cigarette], to add, change or remove it.
Future<void> askTrigger(
  BuildContext context,
  Cigarette cigarette, {
  required ValueChanged<Trigger?> onPick,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) {
    void pick(Trigger? trigger) {
      Navigator.pop(context);
      onPick(trigger);
    }

    return SheetBody(
      title: triggerQuestion,
      children: [
        Text('The cigarette of ${smokedAt(context, cigarette)}.'),
        const SizedBox(height: 12),
        TriggerChips(picked: cigarette.trigger, onPick: pick),
        if (cigarette.trigger != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => pick(null),
              child: const Text('Remove'),
            ),
          ),
      ],
    );
  },
);

/// "1 Mar, 14:20".
String smokedAt(BuildContext context, Cigarette cigarette) {
  final clock24 = MediaQuery.alwaysUse24HourFormatOf(context);
  return '${shortDate(cigarette.day)}, '
      '${clockTime(cigarette.at, clock24: clock24)}';
}
