import 'package:lung_model/lung_model.dart';

/// Measures how often a steady dose ends in a crisis within a year.
/// Run: dart tool/crisis_rate.dart [dose] [lungs]
void main(List<String> args) {
  final dose = double.parse(args[0]), lungs = int.parse(args[1]);
  final deaths = <int>[];
  for (var n = 0; n < lungs; n++) {
    final s = simulate(
      lungId: 'rate-$n',
      startAge: 30,
      days: List.filled(365, DayInput(dose: dose)),
    );
    if (s.last.death == DeathCause.crisis) deaths.add(s.length);
  }
  String within(int d) =>
      '${(100 * deaths.where((x) => x <= d).length / lungs).toStringAsFixed(2)}%';
  print('$dose: 30d ${within(30)}, 90d ${within(90)}, 365d ${within(365)}');
}
