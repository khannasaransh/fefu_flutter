import 'package:flutter/material.dart';
import 'package:lung_model/lung_model.dart' show dayOf;

import 'words.dart';

/// Puts the day before the month in the date picker, as everywhere else in the
/// app. Flutter's own English is that of the US.
class DayFirst extends StatelessWidget {
  const DayFirst({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [_Delegate()],
    child: child,
  );
}

class _Delegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _Delegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) async =>
      const _DayFirstWords();

  @override
  bool shouldReload(_Delegate old) => false;
}

class _DayFirstWords extends DefaultMaterialLocalizations {
  const _DayFirstWords();

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static String _weekday(DateTime date) => _weekdays[date.weekday - 1];
  static String _two(int n) => '$n'.padLeft(2, '0');

  @override
  String formatCompactDate(DateTime date) =>
      '${_two(date.day)}/${_two(date.month)}/${date.year}';

  @override
  String formatShortDate(DateTime date) => longDate(dayOf(date));

  @override
  String formatMediumDate(DateTime date) =>
      '${_weekday(date).substring(0, 3)}, ${shortDate(dayOf(date))}';

  @override
  String formatFullDate(DateTime date) =>
      '${_weekday(date)}, ${longDate(dayOf(date))}';

  @override
  String formatShortMonthDay(DateTime date) => shortDate(dayOf(date));

  @override
  DateTime? parseCompactDate(String? text) {
    final parts = [...?text?.split('/').map((p) => int.tryParse(p.trim()))];
    if (parts case [final day?, final month?, final year?]) {
      final date = DateTime(year, month, day);
      // 31/02 would pass for a day in March.
      if (date.day == day && date.month == month && date.year == year) {
        return date;
      }
    }
    return null;
  }

  @override
  String get dateHelpText => 'dd/mm/yyyy';
}
