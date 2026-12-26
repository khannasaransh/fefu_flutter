import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'enter_key.dart';
import 'theme.dart';
import 'trigger_words.dart';

/// Asks what to do instead of smoking when [trigger] comes up, and saves it.
Future<void> askIfThen(BuildContext context, Trigger trigger) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _IfThenSheet(trigger),
    );

class _IfThenSheet extends ConsumerStatefulWidget {
  const _IfThenSheet(this.trigger);
  final Trigger trigger;
  @override
  ConsumerState<_IfThenSheet> createState() => _IfThenSheetState();
}

class _IfThenSheetState extends ConsumerState<_IfThenSheet> {
  late final _before = ref
      .read(appProvider)
      .requireValue
      .ifThens[widget.trigger];
  late final _own = TextEditingController(text: _before);

  Future<void> _use(String? then) async {
    final app = ref.read(appProvider.notifier);
    Navigator.pop(context);
    await app.run((s) => s.setIfThen(widget.trigger, then));
  }

  /// The field says "I" already.
  String get _typed =>
      _own.text.trim().replaceFirst(RegExp(r'^I\s+', caseSensitive: false), '');

  void _save() {
    if (_typed.isNotEmpty) _use(_typed);
  }

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (:moment, :ideas) = ifThenWords(widget.trigger);
    return SheetBody(
      title: 'If I $moment, then I …',
      children: [
        const Text('One answer that you can do on the spot.'),
        const SizedBox(height: 12),
        for (final idea in ideas)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FilledButton.tonal(
              onPressed: () => _use(idea),
              child: Text('… $idea', textAlign: TextAlign.center),
            ),
          ),
        const SizedBox(height: 8),
        TextField(
          controller: _own,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.none,
          inputFormatters: [LengthLimitingTextInputFormatter(120)],
          decoration: const InputDecoration(
            labelText: 'Or in your own words',
            prefixText: 'I ',
          ),
          onChanged: (_) => setState(() {}),
          onEditingComplete: stayUntil(_typed.isNotEmpty),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          children: [
            if (_before != null)
              TextButton(
                onPressed: () => _use(null),
                child: const Text('Remove'),
              ),
            FilledButton(
              onPressed: _typed.isEmpty ? null : _save,
              child: const Text('Save'),
            ),
          ],
        ),
      ],
    );
  }
}

/// The user's if-then plans, and an offer to make one for the most common
/// trigger without any.
class IfThenCard extends StatelessWidget {
  const IfThenCard({super.key, required this.plans, required this.missing});
  final Map<Trigger, String> plans;
  final Trigger? missing;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        for (final trigger in Trigger.values)
          if (plans[trigger] case final then?)
            ListTile(
              title: Text('If I ${ifThenWords(trigger).moment},'),
              subtitle: Text('then I $then'),
              trailing: const Icon(Icons.edit_outlined, size: 20),
              onTap: () => askIfThen(context, trigger),
            ),
        if (plans.isNotEmpty && missing != null) const Divider(height: 1),
        if (missing case final trigger?)
          ListTile(
            leading: const Icon(Icons.add),
            title: Text(
              'Make a plan for ${triggerName(trigger).toLowerCase()}',
            ),
            subtitle: Text(
              // Also for someone who has just stopped.
              'Lately you often smoked ${smokedWhen(trigger)}. It can help to '
              'have an answer ready.',
            ),
            onTap: () => askIfThen(context, trigger),
          ),
      ],
    ),
  );
}
