import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Asks for a whole number. Returns null when cancelled.
Future<int?> askNumber(
  BuildContext context, {
  required String title,
  required String label,
  int max = 999,
}) => showDialog<int>(
  context: context,
  builder: (_) => _NumberDialog(title: title, label: label, max: max),
);

class _NumberDialog extends StatefulWidget {
  const _NumberDialog({
    required this.title,
    required this.label,
    required this.max,
  });
  final String title;
  final String label;
  final int max;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  int? _value;

  @override
  Widget build(BuildContext context) {
    final value = _value;
    final tooHigh = value != null && value > widget.max;
    final save = value == null || tooHigh
        ? null
        : () => Navigator.pop(context, value);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(3),
        ],
        decoration: InputDecoration(
          labelText: widget.label,
          errorText: tooHigh ? 'Enter ${widget.max} or less' : null,
        ),
        onChanged: (v) => setState(() => _value = int.tryParse(v)),
        onSubmitted: (_) => save?.call(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: save, child: const Text('Save')),
      ],
    );
  }
}
