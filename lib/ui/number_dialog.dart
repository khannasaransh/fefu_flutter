import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'enter_key.dart';

/// Asks for a whole number, starting from [initial]. Returns null when
/// cancelled.
Future<int?> askNumber(
  BuildContext context, {
  required String title,
  required String label,
  int? initial,
  int max = 999,
}) => showDialog<int>(
  context: context,
  builder: (_) =>
      _NumberDialog(title: title, label: label, initial: initial, max: max),
);

class _NumberDialog extends StatefulWidget {
  const _NumberDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.max,
  });
  final String title;
  final String label;
  final int? initial;
  final int max;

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
  void _save() {
    if (_ready) Navigator.pop(context, _value);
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
              onEditingComplete: stayUntil(_ready),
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
