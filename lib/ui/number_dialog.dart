import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'enter_key.dart';

/// Three packs of 20. More than that a day is rare, and a typing mistake such as
/// 200 for 20 is above it.
const _manyCigarettes = 60;

/// Above this many cigarettes a day, the app asks before it saves the number. Not
/// up to one that the user has [said] before.
int asksAbove([num said = 0]) => max(_manyCigarettes, said.ceil());

/// Whether [count] can be saved: at once when it is not [above], and otherwise
/// if the user says that it is right. [when] ends the question.
Future<bool> isNoTypo(
  BuildContext context,
  int count, {
  required int above,
  String when = 'a day',
}) async =>
    count <= above ||
    (await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text('$count cigarettes $when?'),
            content: const Text(
              'That is an unusually high number. Is it right, or a typing '
              'mistake?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Change it'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text('Yes, $count'),
              ),
            ],
          ),
        ) ??
        false);

/// Asks for a whole number, starting from [initial]. Returns null when
/// cancelled. For cigarettes that are saved, [askAbove] and [when] are as in
/// [isNoTypo].
Future<int?> askNumber(
  BuildContext context, {
  required String title,
  required String label,
  int? initial,
  int max = 999,
  int? askAbove,
  String when = 'a day',
}) => showDialog<int>(
  context: context,
  builder: (_) => _NumberDialog(
    title: title,
    label: label,
    initial: initial,
    max: max,
    askAbove: askAbove ?? max,
    when: when,
  ),
);

class _NumberDialog extends StatefulWidget {
  const _NumberDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.max,
    required this.askAbove,
    required this.when,
  });
  final String title;
  final String label;
  final int? initial;
  final int max;
  final int askAbove;
  final String when;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late int? _value = widget.initial;
  // All of it selected, so typing replaces it.
  late final _text = TextEditingController.fromValue(_shown(_value));

  static TextEditingValue _shown(int? n) {
    final text = n == null ? '' : '$n';
    return TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: 0, extentOffset: text.length),
    );
  }

  void _step(int by) => setState(() {
    _value = ((_value ?? 0) + by).clamp(0, widget.max);
    _text.value = _shown(_value);
  });

  bool get _ready => switch (_value) {
    final n? => n <= widget.max,
    null => false,
  };

  /// Enter can come before the last key is drawn, so this looks again.
  Future<void> _save() async {
    final value = _value;
    if (value == null || !_ready) return;
    final isRight = await isNoTypo(
      context,
      value,
      above: widget.askAbove,
      when: widget.when,
    );
    if (isRight && mounted) Navigator.pop(context, value);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = _value;
    final tooHigh = value != null && value > widget.max;
    // A phone on its side leaves little above its keyboard. The number has to
    // show there, and without a scroll it would end up behind the buttons.
    final isLow =
        MediaQuery.sizeOf(context).height -
            MediaQuery.viewInsetsOf(context).bottom <
        320;
    // Large text leaves no height for a title there, so the field says it.
    final isTight = isLow && MediaQuery.textScalerOf(context).scale(10) > 13;
    return AlertDialog(
      scrollable: true,
      insetPadding: isLow
          ? const EdgeInsets.symmetric(horizontal: 40, vertical: 4)
          : null,
      titlePadding: isLow ? const EdgeInsets.fromLTRB(24, 10, 24, 0) : null,
      contentPadding: isLow ? const EdgeInsets.fromLTRB(24, 8, 24, 0) : null,
      actionsPadding: isLow ? const EdgeInsets.fromLTRB(24, 4, 24, 4) : null,
      titleTextStyle: isLow ? Theme.of(context).textTheme.titleMedium : null,
      title: isTight ? null : Text(widget.title),
      content: Row(
        spacing: 8,
        children: [
          IconButton.filledTonal(
            tooltip: 'One less',
            onPressed: (value ?? 0) > 0 ? () => _step(-1) : null,
            icon: const Icon(Icons.remove),
          ),
          Expanded(
            child: TextField(
              controller: _text,
              autofocus: true,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              decoration: InputDecoration(
                labelText: isTight ? widget.title : widget.label,
                errorText: tooHigh ? 'At most ${widget.max}' : null,
              ),
              onChanged: (v) => setState(() => _value = int.tryParse(v)),
              onEditingComplete: stayUntil(_ready && value! <= widget.askAbove),
              onSubmitted: (_) => _save(),
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'One more',
            onPressed: (value ?? 0) < widget.max ? () => _step(1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _ready ? _save : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
