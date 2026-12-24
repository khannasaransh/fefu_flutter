import 'steps.dart';

/// Both from the American Lung Association.
enum BreathingExercise {
  /// Its video counts to two on the way in, and to four on the way out.
  pursedLips(secondsIn: 2, secondsOut: 4),

  /// It asks for a breath out two to three times as long, and gives no counts.
  belly(secondsIn: 3, secondsOut: 6);

  const BreathingExercise({required this.secondsIn, required this.secondsOut});
  final int secondsIn;
  final int secondsOut;

  Duration get breath => Duration(seconds: secondsIn + secondsOut);

  /// Whole breaths, so that it never ends in the middle of one.
  int get breaths => (breathingMinutes * 60 / breath.inSeconds).ceil();

  /// Where in a breath someone is after this many of them: on the way in or
  /// out, how far along (0 to 1), and which second to count.
  ({bool isIn, double share, int second}) phaseAt(double breaths) {
    final at = (breaths - breaths.floor()) * (secondsIn + secondsOut);
    final isIn = at < secondsIn;
    final since = isIn ? at : at - secondsIn;
    return (
      isIn: isIn,
      share: (since / (isIn ? secondsIn : secondsOut)).clamp(0, 1),
      second: since.floor() + 1,
    );
  }
}

const breathingMinutes = 5;
const breathingDays = 5;
const _week = 7;

/// The current week of slow breathing. It is a habit for the user's own sake,
/// so it goes on when the lung dies, and never counts for the lung (ADR-0034).
class BreathingWeek {
  const BreathingWeek({required this.startDay, required this.marks});

  /// Weeks follow each other from the day it was added, [since]. [done] are the
  /// days with a finished session.
  factory BreathingWeek.of({
    required int since,
    required Set<int> done,
    required int today,
  }) {
    final startDay = today - (today - since) % _week;
    return BreathingWeek(
      startDay: startDay,
      marks: [
        for (var day = startDay; day < startDay + _week; day++)
          if (done.contains(day))
            StepMark.kept
          else if (day < today)
            StepMark.missed
          else
            day == today ? StepMark.today : StepMark.toCome,
      ],
    );
  }

  final int startDay;

  /// One for each day of the week.
  final List<StepMark> marks;

  int get kept => marks.where((m) => m == StepMark.kept).length;
}
