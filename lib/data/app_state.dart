import 'package:lung_model/lung_model.dart';

import 'breathing.dart';
import 'craving.dart';
import 'milestones.dart';
import 'money.dart';
import 'notices.dart';
import 'plan.dart';
import 'purchases.dart';
import 'triggers.dart';
import 'week_summary.dart';

/// Days without the app after which it asks about them (ADR-0018).
const absenceDays = 3;

/// What the app has to show first.
enum AppPhase {
  onboarding,
  catchUp,
  alive,
  dead,

  /// The last one died, and the user wants no new one for now.
  noLung,
}

/// How the lung is drawn. It never changes how the lung lives (ADR-0031).
enum CharacterLook { fefu, sprout, duo, nova, frost, bumble }

/// What the lung stands in. The air decides its colours (ADR-0031).
enum Backdrop { sky, meadow, mountains, coast, city, aurora }

/// A lung that has died.
class Memorial {
  const Memorial({
    required this.name,
    required this.cause,
    required this.age,
    required this.bornDay,
    required this.diedDay,
    required this.averageDose,
  });
  final String name;
  final DeathCause cause;
  final double age;
  final int bornDay;
  final int diedDay;

  /// Cigarette-equivalents per day over its whole life.
  final double averageDose;

  int get daysLived => diedDay - bornDay + 1;
}

/// A coarse, city-level position.
class Place {
  const Place({
    required this.lat,
    required this.lon,
    required this.label,
    this.country,
    this.manual = false,
  });

  Place.fromJson(Map<String, dynamic> j)
    : lat = (j['lat'] as num).toDouble(),
      lon = (j['lon'] as num).toDouble(),
      label = j['label'] as String,
      country = j['country'] as String?,
      manual = j['manual'] as bool? ?? false;

  final double lat;
  final double lon;
  final String label;

  /// Two-letter code, when known.
  final String? country;

  /// Picked by hand, so the device's position must not replace it.
  final bool manual;

  Place asManual() =>
      Place(lat: lat, lon: lon, label: label, country: country, manual: true);

  Place inCountry(String? country) =>
      Place(lat: lat, lon: lon, label: label, country: country, manual: manual);

  /// What the place is called when it follows the device, which gives no city.
  /// The server looks for this name (supabase/functions/alerts).
  static const unnamed = 'Your area';

  /// The city without its region and country.
  String get shortLabel => label.split(',').first;

  /// Grid cell of about 11 km. Air quality is fetched and shared per cell.
  String get cell => '${lat.toStringAsFixed(1)},${lon.toStringAsFixed(1)}';

  Map<String, dynamic> toJson() => {
    'lat': lat,
    'lon': lon,
    'label': label,
    'country': country,
    'manual': manual,
  };

  @override
  bool operator ==(Object other) =>
      other is Place &&
      other.lat == lat &&
      other.lon == lon &&
      other.label == label &&
      other.country == country;

  @override
  int get hashCode => Object.hash(lat, lon, label, country);
}

class Habits {
  const Habits({
    this.baseline = 0,
    this.hoursOutside = 3,
    this.purifier = false,
  });
  final double baseline;
  final double hoursOutside;
  final bool purifier;

  bool get smokes => baseline > 0;
}

/// The living lung, with one state per day in [days].
class Lung {
  const Lung({
    required this.id,
    required this.name,
    required this.startAge,
    required this.usualAtBirth,
    required this.bornAt,
    required this.days,
    required this.places,
    required this.states,
  });
  final String id;
  final String name;
  final double startAge;

  /// How many cigarettes a day its user said they smoked when it was born.
  final double usualAtBirth;
  final DateTime bornAt;
  final List<ResolvedDay> days;

  /// The short name of where it mostly was, for each of [days].
  final List<String> places;
  final List<LungState> states;

  ResolvedDay get today => days.last;

  /// All but today.
  List<ResolvedDay> get finishedDays => days.sublist(0, days.length - 1);
  LungState get state => states.last;
}

/// Everything the screens need, worked out fresh from the records.
class AppSnapshot {
  const AppSnapshot({
    required this.at,
    required this.phase,
    this.lung,
    this.today,
    this.owned = const Ownership(),
    this.gifts = const [],
    this.plan,
    this.breathing,
    this.cravings = const CravingLog(),
    this.triggers = const TriggerLog(),
    this.ifThens = const {},
    this.place,
    this.habits = const Habits(),
    this.askSmokeFree = false,
    this.memorials = const [],
    this.aqiScale = AqiScale.us,
    this.aqiScaleIsAuto = true,
    this.switchedOff = const {},
    this.look = CharacterLook.fefu,
    this.autoBackdrop = Backdrop.sky,
    this.pickedBackdrop,
    this.notices = const [],
    this.milestones = const [],
    this.news = const [],
    this.newWeek,
    this.smokeFreeDays,
    this.money,
    this.oldAirAt,
    this.isPrimary = true,
  });

  /// The moment for which it was worked out.
  final DateTime at;
  final AppPhase phase;

  final AqiScale aqiScale;
  final bool aqiScaleIsAuto;

  final CharacterLook look;

  /// The one that suits the place now, also while another is picked.
  final Backdrop autoBackdrop;

  /// Null while the place decides.
  final Backdrop? pickedBackdrop;

  Backdrop get backdrop => pickedBackdrop ?? autoBackdrop;

  /// The types of notification that the user does not want.
  final Set<NoticeType> switchedOff;

  /// The types of notification that this user can get, if switched on. Without
  /// a lung, only the air has something to tell.
  List<NoticeType> get noticeTypes => [
    for (final type in NoticeType.values)
      if (lung == null
          ? type == NoticeType.air
          : type != NoticeType.eveningCheck || habits.smokes)
        type,
  ];

  /// Whether any of [noticeTypes] is switched on.
  bool get wantsNotices => noticeTypes.any((t) => !switchedOff.contains(t));

  /// What the device should tell in the coming days, as far as it is known now.
  final List<Notice> notices;

  /// Dead lungs, latest first.
  final List<Memorial> memorials;

  /// Every one ever reached, latest first.
  final List<Milestone> milestones;

  /// The latest ones that the user has not put away yet. None while a cigarette
  /// is logged today, because logging one is never celebrated.
  final List<Milestone> news;

  /// The week that ended in the last days, until the user has seen its summary.
  /// Null when too little is known about it.
  final WeekSummary? newWeek;

  /// Null for someone who has never said that they smoke.
  final SmokeFreeDays? smokeFreeDays;

  /// What smoking less has saved. Null until the user enters the price of a
  /// pack, and for someone who has never said that they smoke.
  final MoneySaved? money;

  /// Show the evening "Smoke-free today?" question.
  final bool askSmokeFree;
  final Lung? lung;

  /// What was logged and breathed today, with or without a lung.
  final ResolvedDay? today;

  /// Cigarette-equivalents so far today. A day without an answer counts as
  /// usual only once it is over.
  double get breathedToday => switch (today) {
    null => 0,
    final today => (today.logged ?? 0) + today.airSoFar,
  };

  final Ownership owned;

  /// Lungs that the user paid for, for others, oldest first.
  final List<GivenGift> gifts;

  /// Whether the lung stands still until it is bought.
  bool get isPaused => owned.isPaused;

  /// How the lung feels, as it is shown. A paused one never looks unwell:
  /// nobody may be made to pay by a sad lung (ADR-0035).
  Mood get mood => isPaused ? Mood.content : lung?.state.mood ?? Mood.content;

  /// How to help the living lung.
  final LungPlan? plan;

  /// Null unless the user added the breathing exercise.
  final BreathingWeek? breathing;

  final CravingLog cravings;

  final TriggerLog triggers;

  /// What the user wants to do instead of smoking, in the words after "then I".
  final Map<Trigger, String> ifThens;

  /// The most common trigger that has no if-then plan yet.
  Trigger? get missingIfThen =>
      triggers.common.where((t) => !ifThens.containsKey(t)).firstOrNull;

  /// Whether this is someone who may want help with a craving. They go on after
  /// stopping, so also for whoever once said that they smoke.
  bool get offersCravingHelp =>
      smokeFreeDays != null ||
      (plan?.smoked ?? 0) > 0 ||
      (today?.logged ?? 0) > 0;

  /// The last one, to ask about it later. Not once a cigarette was logged since,
  /// which answers it, and only on its own day: a cigarette would be logged for
  /// today.
  Craving? get unansweredCraving => switch (cravings.all.lastOrNull) {
    final last?
        when last.asksAt(at) &&
            !last.smokedSince &&
            dayOf(last.startedAt) == dayOf(at) =>
      last,
    _ => null,
  };

  final Place? place;

  /// Whether [place] follows this phone, and not another one of the user's.
  final bool isPrimary;

  /// When the air was last fetched, if newer data is overdue: for [place], or
  /// for the one before it if there is none for [place] yet.
  final DateTime? oldAirAt;
  final Habits habits;
}
