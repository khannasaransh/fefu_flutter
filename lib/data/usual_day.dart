import 'dart:math';

import 'package:lung_model/lung_model.dart';

import 'app_state.dart';

/// How far ahead the plan and the comparison look, in real days.
const planDays = 30;

const _week = 7;

/// The last finished days of a lung, which stand for how it lives now.
List<T> lastWeek<T>(List<T> finished) =>
    finished.sublist(max(0, finished.length - _week));

double mean(Iterable<double> values) =>
    values.reduce((a, b) => a + b) / values.length;

/// A day as the lung has them now. Every look ahead goes on with this one, so
/// that Plan and the comparison agree.
class UsualDay {
  const UsualDay({
    required this.cigarettes,
    required this.pm25,
    required this.hoursOutside,
    required this.masked,
    required this.purifier,
  });

  factory UsualDay.of(Lung lung) {
    final week = lastWeek(lung.finishedDays);
    // Zero is a day without data, before the first measured one.
    final aired = [
      for (final d in week)
        if (d.pm25 > 0) d.pm25,
    ];
    final today = lung.today;
    return UsualDay(
      cigarettes: week.isEmpty ? null : mean(week.map((d) => d.wholeDay)),
      pm25: aired.isEmpty ? today.pm25 : mean(aired),
      hoursOutside: today.hoursOutside,
      masked: week.isEmpty ? 0 : mean(week.map((d) => d.n95 ? 1 : 0)),
      purifier: today.purifier,
    );
  }

  /// Null until the first day is over. A birth day that is only a part counts
  /// as a whole one (ADR-0033).
  final double? cigarettes;

  /// In µg/m³.
  final double pm25;
  final double hoursOutside;

  /// The part of the days with an N95 outside, 0 to 1.
  final double masked;
  final bool purifier;

  /// Cigarette-equivalents from the air, with anything given here instead.
  double airDoseWith({double? pm25, double? masked, bool? purifier}) {
    double dose({required bool n95}) => airDose(
      pm25 ?? this.pm25,
      hoursOutside: hoursOutside,
      n95: n95,
      purifier: purifier ?? this.purifier,
    );
    final share = masked ?? this.masked;
    return share * dose(n95: true) + (1 - share) * dose(n95: false);
  }
}
