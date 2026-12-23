import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Raise this when any formula or number here changes. Each lung keeps the
/// version it was born with, so an update cannot kill or revive it.
const currentModelVersion = 1;

/// Sim days in one real day.
const stepsPerDay = 10;

/// At or below this health the lung is critical.
const criticalHealth = 10.0;

/// Sim days in a row at critical health that kill the lung.
const _crisisSteps = 20;

/// Fewest sim days between two infections.
const _infectionGap = 14;

/// One real day of exposure, in cigarette-equivalents.
class DayInput {
  const DayInput({required this.dose, this.steps = stepsPerDay, this.wholeDay});
  final double dose;

  /// Below [stepsPerDay] for the birth day and for today.
  final int steps;

  /// The dose a whole day would have, for the birth day, which is only a part.
  /// It moves the projection and nothing else.
  final double? wholeDay;
}

enum DeathCause { lifespan, crisis }

enum Mood { critical, sick, happy, sad, content, uneasy }

class LungState {
  const LungState({
    required this.scarring,
    required this.reversible,
    required this.infection,
    required this.infectionStarted,
    required this.immunity,
    required this.lungAge,
    required this.projectedLifespan,
    required this.projectedYearsLost,
    required this.mood,
    this.death,
  });

  /// Permanent damage. Never heals.
  final double scarring;

  /// Damage that heals when exposure is low.
  final double reversible;

  /// Damage from infections, which fades over days.
  final double infection;

  /// Whether a new infection began on this day.
  final bool infectionStarted;

  final double immunity;
  final double lungAge;

  /// Age at death if the average dose of the last 7 finished days continues.
  final double projectedLifespan;

  /// How far [projectedLifespan] falls short of a full life in clean air.
  final double projectedYearsLost;

  final Mood mood;

  /// Set only on the day the lung dies.
  final DeathCause? death;

  double get health => _health(scarring, reversible, infection);
  bool get isCritical => health <= criticalHealth;
}

double _health(double scarring, double reversible, double infection) =>
    max(0, 100 - scarring - reversible - infection);

Mood _mood({
  required double health,
  required double before,
  required double infection,
  required double dose,
}) {
  if (health <= criticalHealth) return Mood.critical;
  if (infection > 5) return Mood.sick;
  if (health - before >= 2) return Mood.happy;
  if (health - before <= -2) return Mood.sad;
  return dose < 3 ? Mood.content : Mood.uneasy;
}

/// Uniform in [0, 1) and identical on every platform. Multiplies instead of
/// shifting because 32-bit shifts go negative when compiled to JavaScript.
double _seeded(String lungId, int simDay, String purpose) {
  final b = sha256.convert(utf8.encode('$lungId:$simDay:$purpose')).bytes;
  return (b[0] * 16777216 + b[1] * 65536 + b[2] * 256 + b[3]) / 4294967296;
}

/// Returns the state at the end of each day, stopping at the day of death.
///
/// Without [infections] nothing is left to chance, so two lungs differ only by
/// their doses. The living lung always has them.
List<LungState> simulate({
  required String lungId,
  required double startAge,
  required List<DayInput> days,
  int modelVersion = currentModelVersion,
  bool infections = true,
}) {
  if (modelVersion != currentModelVersion) {
    throw ArgumentError.value(modelVersion, 'modelVersion', 'unknown');
  }
  final base = max(80.0, startAge + 15);
  final states = <LungState>[];
  final finished = <double>[];
  var s = 0.0, r = 0.0, i = 100.0, yearsLost = 0.0;
  var a = 0.0;
  var step = 0, criticalSteps = 0, lastInfection = -_infectionGap;
  for (var day = 0; day < days.length; day++) {
    final d = days[day].dose;
    final rTarget = 70 * d / (d + 10);
    final iTarget = 100 * (1 - 0.9 * d / (d + 12));
    var infected = false;
    DeathCause? death;
    for (var n = 0; n < days[day].steps && death == null; n++) {
      s += 0.000078 * d;
      r += (rTarget - r) * (1 - exp(-1 / (rTarget > r ? 30 : 90)));
      i += (iTarget - i) * (1 - exp(-1 / 14));
      final weakness = max(0.0, (50 - i) / 50);
      a *= exp(-1 / (14 + 60 * weakness));
      if (infections &&
          weakness > 0 &&
          step - lastInfection >= _infectionGap &&
          _seeded(lungId, step, 'infection') < 0.06 * weakness) {
        a += 15 + 80 * weakness * _seeded(lungId, step, 'severity');
        lastInfection = step;
        infected = true;
      }
      yearsLost += d / 72 / 365;
      step++;
      criticalSteps = _health(s, r, a) <= criticalHealth
          ? criticalSteps + 1
          : 0;
      if (criticalSteps >= _crisisSteps) {
        death = DeathCause.crisis;
      } else if (startAge + step / 365 + yearsLost >= base) {
        death = DeathCause.lifespan;
      }
    }
    final age = startAge + step / 365;
    // A part day after the birth day is today. Its dose is still growing, so it
    // would make the projection look better every morning.
    if (day == 0) {
      finished.add(days[day].wholeDay ?? d);
    } else if (days[day].steps == stepsPerDay) {
      finished.add(d);
    }
    final week = finished.skip(max(0, finished.length - 7));
    final weekDose = week.reduce((a, b) => a + b) / week.length;
    final lifespan = death != null
        ? age
        : age + (base - age - yearsLost) / (1 + weekDose / 72);
    states.add(
      LungState(
        scarring: s,
        reversible: r,
        infection: a,
        infectionStarted: infected,
        immunity: i,
        lungAge: age,
        projectedLifespan: lifespan,
        projectedYearsLost: base - lifespan,
        mood: _mood(
          health: _health(s, r, a),
          before: day < 3 ? 100 : states[day - 3].health,
          infection: a,
          dose: d,
        ),
        death: death,
      ),
    );
    if (death != null) break;
  }
  return states;
}
