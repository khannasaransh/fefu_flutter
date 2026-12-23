import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
    return AlertDialog(
      title: Text(widget.title),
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
                labelText: widget.label,
                errorText: tooHigh ? 'At most ${widget.max}' : null,
              ),
              onChanged: (v) => setState(() => _value = int.tryParse(v)),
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
