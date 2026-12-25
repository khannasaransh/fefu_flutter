import 'package:lung_model/lung_model.dart';

/// What to do during a craving. Each is another kind of help, in the order in
/// which “Something else” goes through them (docs/research/craving-support.md).
enum CravingHelp { move, leave, breathe, letPass }

/// What the user said about how a craving ended.
enum CravingEnd {
  passed,
  smoked,

  /// Asked again later, and put away without an answer.
  noAnswer,
}

/// How long after the start, or after “Still there”, to ask how it is.
const _askAfter = Duration(minutes: 3);

/// Coming back within this time goes on with the same craving.
const _oneCraving = Duration(minutes: 30);

/// Tries that a kind of help needs before it can come first.
const _enoughTries = 5;

/// One time that the user wanted to smoke and opened the help (ADR-0046).
class Craving {
  const Craving({
    required this.id,
    required this.startedAt,
    required this.help,
    DateTime? lastAt,
    this.stillThereAt,
    this.end,
    this.endedAt,
    this.loggedOne = false,
    this.smokedSince = false,
  }) : lastAt = lastAt ?? startedAt;
  final String id;
  final DateTime startedAt;

  /// The one on the screen, which is the last one tried.
  final CravingHelp help;

  /// The last sign of it: the start, or some other help.
  final DateTime lastAt;

  /// When the user last said that it is still there.
  final DateTime? stillThereAt;

  /// Null while nobody has answered.
  final CravingEnd? end;
  final DateTime? endedAt;

  /// Whether the answer logged a cigarette, and not the user by themselves.
  final bool loggedOne;

  /// Whether a cigarette was logged after the start, in any way.
  final bool smokedSince;

  /// Whether the first help was not enough, which is normal.
  bool get isStubborn => stillThereAt != null;

  /// Always another kind of help.
  CravingHelp get nextHelp =>
      CravingHelp.values[(help.index + 1) % CravingHelp.values.length];

  bool asksAt(DateTime now) =>
      end == null && now.difference(stillThereAt ?? startedAt) >= _askAfter;

  bool goesOnAt(DateTime now) =>
      end == null && now.difference(lastAt) < _oneCraving;

  /// Only on the same day, because what gets lower is the total of today.
  bool canUndoAt(DateTime now) =>
      end == CravingEnd.smoked && dayOf(endedAt!) == dayOf(now);

  Craving tried(CravingHelp help, DateTime at, {required bool stillThere}) =>
      Craving(
        id: id,
        startedAt: startedAt,
        help: help,
        lastAt: at,
        stillThereAt: stillThere ? at : stillThereAt,
        end: end,
        endedAt: endedAt,
        loggedOne: loggedOne,
      );

  /// Null takes the answer back.
  Craving ended(CravingEnd? end, DateTime at, {bool loggedOne = false}) =>
      Craving(
        id: id,
        startedAt: startedAt,
        help: help,
        lastAt: lastAt,
        stillThereAt: stillThereAt,
        end: end,
        endedAt: end == null ? null : at,
        loggedOne: loggedOne,
      );

  Craving withSmokedSince(bool smokedSince) => Craving(
    id: id,
    startedAt: startedAt,
    help: help,
    lastAt: lastAt,
    stillThereAt: stillThereAt,
    end: end,
    endedAt: endedAt,
    loggedOne: loggedOne,
    smokedSince: smokedSince,
  );
}

/// Every craving so far. They belong to the user, not to one lung.
class CravingLog {
  const CravingLog([this.all = const []]);

  /// Oldest first.
  final List<Craving> all;

  Craving? operator [](String? id) => all.where((c) => c.id == id).firstOrNull;

  /// The one to go on with, if there is one.
  Craving? underWayAt(DateTime now) =>
      all.lastOrNull?.goesOnAt(now) == true ? all.last : null;

  /// Only those of which the user said so.
  int get passed => all.where((c) => c.end == CravingEnd.passed).length;

  /// What to begin with, always the same after the same past: what most often
  /// ended well for this user, if that is more often than not. Otherwise
  /// moving, which has the best evidence.
  CravingHelp get firstHelp {
    var best = CravingHelp.move, bestShare = 0.5;
    for (final help in CravingHelp.values) {
      final ends = [
        for (final c in all)
          if (c.help == help &&
              (c.end == CravingEnd.passed || c.end == CravingEnd.smoked))
            c.end,
      ];
      if (ends.length < _enoughTries) continue;
      final share =
          ends.where((e) => e == CravingEnd.passed).length / ends.length;
      if (share > bestShare) (best, bestShare) = (help, share);
    }
    return best;
  }
}
