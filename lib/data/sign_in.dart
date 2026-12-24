import 'dart:convert';

import 'app_state.dart';
import 'database.dart';
import 'record_cloud.dart';

/// How signing in with Google ended (ADR-0044).
enum SignInOutcome {
  /// The user changed their mind, and so nothing changed.
  cancelled,

  /// The lung on this phone is now kept with the Google account.
  kept,

  /// Linked, but the records could not be sent yet.
  linkedOnly,

  /// The lung of the Google account is now on this phone.
  restored,

  /// Signed in, but there is no lung yet, here or there.
  noLung,

  /// Google gave no proof, for example without a connection.
  googleFailed,

  /// Our server could not do it. No lung is lost.
  serverFailed,
}

/// Which of two lungs stays when they are different ones.
enum Keep { here, there }

/// Asks the user which lung to keep. Null means neither: they do not sign in.
typedef ChooseLung =
    Future<Keep?> Function(LungSummary here, LungSummary there);

/// Whether the user is signed in on this phone.
typedef Account = ({
  /// Null while the account is hidden, and when [signedOut].
  GoogleAccount? google,

  /// The records belong to a Google account that this phone cannot open any
  /// more. Nothing is backed up until the user signs in again.
  bool signedOut,
});

/// What tells two lungs apart for the user. Many have the same name.
class LungSummary {
  const LungSummary._({
    required this.name,
    required this.startAge,
    required this.city,
    required this.bornDay,
    required this.lastDay,
    required this.isDead,
    required this._id,
    required this._all,
  });

  /// Null when there never was a lung in [rows], which are oldest first.
  static LungSummary? of(List<RecordRow> rows) {
    final births = [
      for (final r in rows)
        if (r.kind == 'born') r,
    ];
    final born = births.lastOrNull;
    if (born == null) return null;
    final birth = jsonDecode(born.payload) as Map<String, dynamic>;
    final place = rows.lastWhere((r) => r.kind == 'place');
    return LungSummary._(
      name: birth['name'] as String,
      startAge: (birth['startAge'] as num).toInt(),
      city: Place.fromJson(
        jsonDecode(place.payload) as Map<String, dynamic>,
      ).shortLabel,
      bornDay: born.day,
      lastDay: rows.last.day,
      isDead: rows.any(
        (r) =>
            r.kind == 'died' &&
            (jsonDecode(r.payload) as Map)['lungId'] == born.id,
      ),
      id: born.id,
      all: {for (final b in births) b.id},
    );
  }

  final String name;
  final int startAge;

  /// Where it was last.
  final String city;

  /// When it started, and the last day with anything recorded.
  final int bornDay, lastDay;
  final bool isDead;

  final String _id;

  /// Every lung of this user so far, by the id of its first record.
  final Set<String> _all;

  /// Whether these are two lungs that must not be mixed. They are the same one
  /// if either is a copy of the other, or was one.
  static bool differ(LungSummary? a, LungSummary? b) =>
      a != null &&
      b != null &&
      !a._all.contains(b._id) &&
      !b._all.contains(a._id);
}
