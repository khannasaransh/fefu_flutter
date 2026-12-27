import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart' hide Trigger;
import 'package:lung_model/lung_model.dart';
import 'package:uuid/uuid.dart';

import 'air_source.dart';
import 'app_state.dart';
import 'breathing.dart';
import 'craving.dart';
import 'database.dart';
import 'land.dart';
import 'milestones.dart';
import 'money.dart';
import 'notice_plan.dart';
import 'notices.dart';
import 'plan.dart';
import 'purchases.dart';
import 'record_cloud.dart';
import 'sign_in.dart';
import 'steps.dart';
import 'triggers.dart';
import 'week_summary.dart';

export 'air_source.dart';
export 'app_state.dart';
export 'breathing.dart';
export 'craving.dart';
export 'milestones.dart';
export 'money.dart';
export 'notices.dart';
export 'plan.dart';
export 'purchases.dart';
export 'record_cloud.dart';
export 'sign_in.dart';
export 'steps.dart';
export 'triggers.dart';
export 'usual_day.dart' show planDays;

/// How long a milestone waits on the home screen for a user who was not there.
const _newsDays = 7;

/// How long the summary of a week waits there. It stays in Trends.
const _weekNewsDays = 3;

/// The provider keeps about three months of past data.
const _backfillDays = 90;
const _airMaxAge = Duration(hours: 3);

/// How often the server is asked whether a payment was given back.
const _purchasesMaxAge = Duration(hours: 24);

/// Hours of data a day needs before its mean counts as measured.
const _minHours = 16;

/// The lung is kept with a Google account that this phone is signed out of.
class SignedOut implements Exception {
  const SignedOut();
}

/// The only way the screens read or change anything. Every change adds a
/// record; [load] works everything out from the records (ADR-0010).
class AppStore {
  AppStore({
    required this._db,
    required this._clock,
    required this._air,
    this._loadLand,
    this._sells = false,
  });

  final AppDatabase _db;
  final DateTime Function() _clock;
  final AirSource _air;

  /// Whether this version sells lungs. Elsewhere a new one is free for life.
  final bool _sells;

  /// Without a map, the automatic backdrop is the open sky.
  final Future<LandMap?> Function()? _loadLand;
  late final _land = _loadLand?.call();

  /// Whether everything was deleted since the app started. Until the next
  /// lung, asking the server would only make a new hidden account.
  var _deleted = false;
  Future<void>? _lastTurn;

  /// The time that all records go by.
  DateTime get now {
    final at = _clock(), born = _born;
    return born != null && at.isBefore(born) ? born : at;
  }

  /// When the lung was born, as far as it is loaded. Nothing can be before that:
  /// the clock of the phone was ahead then, and is put right since.
  DateTime? _born;

  /// Waits for what is under way with the server. A deletion in the middle of a
  /// backup would let the backup write the records again.
  Future<T> _inTurn<T>(Future<T> Function() job) {
    final turn = _lastTurn?.then((_) => job()) ?? job();
    _lastTurn = turn.then<void>((_) {}, onError: (_) {});
    return turn;
  }

  /// For what can arrive late, when everything is deleted already.
  Future<void> _unlessDeleted(Future<void> Function() write) =>
      _db.transaction(() async {
        if (await _hasBegun()) await write();
      });

  /// Whether there ever was a lung since the start, or since a deletion.
  Future<bool> _hasBegun() async {
    final born = _db.select(_db.records)
      ..where((r) => r.kind.equals('born'))
      ..limit(1);
    return await born.getSingleOrNull() != null;
  }

  Future<void> _add(String kind, Map<String, dynamic> payload, {String? id}) {
    final now = this.now;
    return _db
        .into(_db.records)
        .insert(
          RecordsCompanion.insert(
            id: id ?? const Uuid().v4(),
            kind: kind,
            at: now.millisecondsSinceEpoch,
            day: dayOf(now),
            payload: jsonEncode(payload),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> completeOnboarding({
    required String lungName,
    required int age,
    required double baseline,
    required Place place,
  }) => _db.transaction(() async {
    // One may have come back while the questions were on the screen.
    if (await _hasBegun()) return;
    await _add('profile', {'age': age});
    await _add('habits', {'baseline': baseline});
    await _add('place', place.toJson());
    // Only for new users: without this, the backdrop is the one that everybody
    // had before there was a choice (ADR-0037).
    await updatePrefs(autoBackdrop: true);
    await _add('born', {
      'name': lungName,
      'startAge': age,
      'model': currentModelVersion,
      ..._terms((await _recorded()).rights),
    });
    // Another phone may be signed in already, waiting for a lung.
    if (await usesGoogle()) await _becomePrimary();
  });

  /// What a lung that is born now goes by (ADR-0052). Only someone who never
  /// had a lung gets the free days, as far as anyone knows.
  Map<String, dynamic> _terms(LungRights rights, {bool isFirst = true}) => {
    if (_sells) ...{
      'trial': isFirst && !rights.hasPaid,
      'purchase': ?rights.right,
    },
  };

  /// Gives its id, to say later what set it off.
  Future<String> logCigarette() async {
    final id = const Uuid().v4();
    await _add('smoke', {}, id: id);
    return id;
  }

  /// Says what set off this cigarette, or takes that back with null. Does
  /// nothing for one that was undone.
  Future<void> setTrigger(String cigarette, Trigger? trigger) =>
      _db.transaction(() async {
        final it = (await _recorded()).triggersOn(dayOf(now))[cigarette];
        if (it == null || it.trigger == trigger) return;
        await _add('trigger', {
          'cigarette': cigarette,
          'trigger': trigger?.name,
        });
      });

  /// Keeps what to do instead, in the words after "then I", or drops it with
  /// null.
  Future<void> setIfThen(Trigger trigger, String? then) =>
      _add('ifThen', {'trigger': trigger.name, 'then': then});

  /// Whether the user did without a cigarette today, once, where this
  /// [trigger] usually sets one off. For [StepKind.without].
  Future<void> tickWithout(Trigger trigger, bool done) =>
      _add('without', {'trigger': trigger.name, 'done': done});

  /// Adds a lower total instead of deleting the tap. Without the only one, the
  /// day has no answer again, unless it was a smoke-free one before.
  Future<void> undoCigarette() => _db.transaction(() async {
    final logged = (await load()).today?.logged ?? 0;
    if (logged < 1) return;
    final today = dayOf(now);
    // What the user said last, and not what an undo left.
    final said = [
      for (final r in await _rows())
        if (r.kind == 'total' && r.day == today)
          jsonDecode(r.payload) as Map<String, dynamic>,
    ].where((total) => total['undo'] != true).lastOrNull;
    final none = said != null && said['count'] == 0 ? 0 : null;
    await _add('total', {
      'count': logged > 1 ? logged - 1 : none,
      'undo': true,
    });
  });

  Future<void> setTodayTotal(int count) => _add('total', {'count': count});

  Future<void> confirmSmokeFree() => setTodayTotal(0);

  Future<void> setN95(bool worn) => _add('n95', {'worn': worn});

  Future<void> updateHabits({
    double? baseline,
    double? hoursOutside,
    bool? purifier,
  }) => _add('habits', {
    'baseline': ?baseline,
    'hoursOutside': ?hoursOutside,
    'purifier': ?purifier,
  });

  /// Counts from today on. Null forgets all prices so far, and then the next
  /// one also counts for the past (ADR-0049).
  Future<void> setPackPrice(PackPrice? price) =>
      _add('packPrice', price?.toJson() ?? {'price': null});

  /// Starts [PlanAction.quit] or [PlanAction.cutDown] from today, or from the
  /// day [on], or drops the smoking goal with null.
  Future<void> planSmoking(PlanAction? goal, {int? on}) async {
    assert(goal == null || goal.isSmoking);
    assert(on == null || goal == PlanAction.quit);
    final usual = (await load()).plan?.smoked ?? 0;
    await _add('plan', {
      'goal': goal?.name,
      if (goal != null) 'from': max(1, usual.round()),
      'on': ?on,
    });
  }

  /// Sets a final goal without a day for it, in place of any other, or drops
  /// the final goal with null. [planSmoking] sets one with a day.
  Future<void> aimFor(FinalGoal? goal) {
    assert(goal?.from == null);
    return _add('plan', {'goal': null, 'aim': goal?.toJson()});
  }

  /// "Not yet", when asked about a day to stop.
  Future<void> postponeStopDay() => _add('plan', {'postponed': true});

  /// Starts a week with this step, in place of any other.
  Future<void> acceptStep(WeekStep step) => _add('step', step.toJson());

  Future<void> dropStep() => _add('step', {'step': null});

  /// Adds the breathing exercise beside the weekly step, or drops it.
  Future<void> practiseBreathing(bool on) => _add('breathStep', {'on': on});

  /// Only for a session that went on to its end.
  Future<void> finishBreathing(BreathingExercise exercise) =>
      _add('breath', {'exercise': exercise.name, 'minutes': breathingMinutes});

  /// Starts help with a craving, or goes on with the one that is under way.
  /// Gives its id.
  Future<String> beginCraving() => _db.transaction(() async {
    final cravings = (await _recorded()).cravings;
    if (cravings.underWayAt(now) case final last?) return last.id;
    final id = const Uuid().v4();
    await _add('craving', {'help': cravings.firstHelp.name}, id: id);
    return id;
  });

  Future<void> tryHelp(String craving, CravingHelp help) =>
      _add('cravingHelp', {'craving': craving, 'help': help.name});

  /// Not a failure: it only brings another kind of help.
  Future<void> stillThere(String craving) => _db.transaction(() async {
    final it = (await _recorded()).cravings[craving];
    // A second tap would skip a kind of help.
    if (it == null || !it.asksAt(now)) return;
    await _add('cravingHelp', {
      'craving': craving,
      'help': it.nextHelp.name,
      'stillThere': true,
    });
  });

  /// Keeps the user's answer. [CravingEnd.smoked] logs the cigarette, too, but
  /// never a second one for the same craving, however the first was logged.
  Future<void> endCraving(String craving, CravingEnd end) =>
      _db.transaction(() async {
        final it = (await _recorded()).cravings[craving];
        if (it == null || it.end != null) return;
        final logs = end == CravingEnd.smoked && !it.smokedSince;
        if (logs) await logCigarette();
        await _add('cravingEnd', {
          'craving': craving,
          'end': end.name,
          if (logs) 'logged': true,
        });
      });

  /// Takes back the answer “I smoked”, and the cigarette if it logged one.
  Future<void> undoCravingSmoke(String craving) => _db.transaction(() async {
    final it = (await _recorded()).cravings[craving];
    if (it == null || !it.canUndoAt(now)) return;
    if (it.loggedOne) await undoCigarette();
    await _add('cravingEnd', {'craving': craving, 'end': null});
  });

  /// Adds or drops [PlanAction.mask] or [PlanAction.purifier].
  Future<void> planAlso(PlanAction action, bool chosen) =>
      _add('plan', {action.name: chosen});

  /// Fills the days since the app was last open.
  Future<void> answerCatchUp(double perDay) async {
    final today = dayOf(now);
    final last = await _lastUsed(await _rows(), today);
    await _add('catchUp', {
      'from': last + 1,
      'to': today - 1,
      'perDay': perDay,
    });
    await _setMeta('lastOpen', '$today');
  }

  /// The last day the app was used, here or on another phone.
  Future<int> _lastUsed(List<RecordRow> rows, int today) async {
    final here = int.tryParse(await _meta('lastOpen') ?? '') ?? today;
    // These are written without the user.
    const byItself = {
      'place', 'phone', 'away', 'died', 'milestone', 'purchase', 'gift', //
    };
    return [
      here,
      for (final r in rows)
        if (r.day <= today && !byItself.contains(r.kind)) r.day,
    ].reduce(max);
  }

  /// Starts one after the last has died. False, and nothing happened, when it
  /// has to be bought first.
  Future<bool> startNewLung(String name) => _db.transaction(() async {
    final rows = await _rows();
    final rights = _RecordState.of(rows).rights;
    if (_sells && rights.right == null) return false;
    final profile = rows.lastWhere((r) => r.kind == 'profile');
    final age = (jsonDecode(profile.payload) as Map)['age'] as num;
    final years =
        (now.millisecondsSinceEpoch - profile.at) /
        Duration.millisecondsPerDay /
        365.25;
    await _add('born', {
      'name': name,
      'startAge': age + years,
      'model': currentModelVersion,
      ..._terms(rights, isFirst: false),
    });
    // Time spent without a lung is not an absence.
    await _setMeta('lastOpen', '${dayOf(now)}');
    return true;
  });

  /// "Not now", when asked about a new lung.
  Future<void> waitWithNewLung() => _add('noLung', {});

  /// What the server was last told about payments, and when.
  (String, DateTime)? _purchasesTold;

  /// Has the server check what the stores on this phone say was paid, and keeps
  /// its answer, so that a paid lung also lives without a connection. Null when
  /// there was nothing to ask.
  ///
  /// Unless [anew], it only speaks to the server when there is something to
  /// say, or once a day. With [take], payments that count for another account
  /// of ours come here. With [payingAt], the store with that name is about to
  /// take money, so the server has to be able to ask it. [code] is one that the
  /// user typed in for a gift (ADR-0054). Throws when the server
  /// cannot be asked, and [SignedOut] when that is because of Google.
  Future<PurchaseAnswer?> settlePurchases(
    RecordCloud cloud,
    List<StoreClaim> claims, {
    bool take = false,
    bool anew = true,
    String? payingAt,
    String? code,
  }) => _inTurn(() async {
    // Asking would make a new account, right after everything was deleted.
    if (!take && !await _hasBegun()) return null;
    final held = (await _recorded()).held;
    // The store forgets a gift once our server knows it. When that answer was
    // lost, only asking again finds it.
    final wasLost = await _meta('settling') != null;
    if (claims.isEmpty && held.isEmpty && !wasLost && (take || !anew)) {
      return null;
    }
    String news(List<HeldPurchase> held) =>
        '${[for (final c in claims) c.token]..sort()} $held';
    final now = this.now;
    if (_purchasesTold case (final told, final at)
        when !anew &&
            told == news(held) &&
            now.difference(at) < _purchasesMaxAge) {
      return null;
    }
    await cloud.connect();
    if (await _isSignedOut(cloud)) throw const SignedOut();
    // If the answer gets lost, the server may know more than this phone.
    _purchasesTold = null;
    if (claims.isNotEmpty || code != null) await _setMeta('settling', 'yes');
    final answer = await cloud.settlePurchases(
      claims,
      held,
      take: take,
      payingAt: payingAt,
      code: code,
    );
    await _db.transaction(() async {
      for (final p in answer.purchases) {
        await _add('purchase', p.toJson(), id: p.recordId);
      }
      for (final g in answer.gifts) {
        await _add('gift', g.toJson(), id: g.recordId);
      }
      await _dropMeta('settling');
    });
    // One that the store still waits for has to be asked about again.
    if (!answer.waiting && !answer.giftWaiting && !answer.unfinished) {
      _purchasesTold = (news((await _recorded()).held), now);
    }
    return answer;
  });

  Future<void> updatePrefs({
    AqiScale? aqiScale,
    bool autoAqiScale = false,
    Map<NoticeType, bool> notices = const {},
    CharacterLook? look,
    Backdrop? backdrop,
    bool autoBackdrop = false,
  }) => _add('prefs', {
    if (aqiScale != null || autoAqiScale) 'aqiScale': aqiScale?.name,
    for (final MapEntry(key: type, value: on) in notices.entries)
      type.prefKey: on,
    'look': ?look?.name,
    if (backdrop != null || autoBackdrop) 'backdrop': backdrop?.name,
  });

  /// Puts away [AppSnapshot.news]. The milestones themselves are kept.
  Future<void> closeNews() => _add('milestonesSeen', {});

  /// Puts away [AppSnapshot.newWeek]. The week can still be looked at.
  Future<void> closeWeek(int number) => _add('weekSeen', {'week': number});

  /// Remembers what this device will tell, so that the daily limit can count
  /// what arrived while the app was closed. Not a record: other devices have
  /// notifications of their own.
  Future<void> noticesPlanned(List<Notice> notices) => _unlessDeleted(
    () async => _setMeta(
      'notices',
      jsonEncode([
        for (final (type, at) in [
          ...await _arrivedToday(),
          for (final n in notices) (n.type, n.at),
        ])
          {'type': type.name, 'at': at.millisecondsSinceEpoch},
      ]),
    ),
  );

  /// One that is replaced before its time never arrives, so whatever was
  /// planned last for a time that has passed did. Android can take up to an
  /// hour longer, but by then the app was open and told it itself.
  Future<List<(NoticeType, DateTime)>> _arrivedToday() async {
    final now = this.now;
    return [
      for (final n in jsonDecode(await _meta('notices') ?? '[]') as List)
        if ((
              NoticeType.values.asNameMap()[(n as Map)['type']],
              DateTime.fromMillisecondsSinceEpoch(n['at'] as int),
            )
            case (final type?, final at)
            when !at.isAfter(now) && dayOf(at) == dayOf(now))
          (type, at),
    ];
  }

  /// What the server was last told about alerts, to not repeat it.
  String? _alertsTold;

  /// Asks the server for bad-air alerts to the phone with this [address], but
  /// not on days that are full (ADR-0045). True if one came today that this
  /// phone had not counted yet, so that the day has to be planned again.
  /// Unless [anew], it only speaks to the server when there is something to say.
  Future<bool> keepAirAlerts(
    RecordCloud cloud,
    String address, {
    bool anew = true,
  }) => _inTurn(() async {
    if (!await _hasBegun()) return false;
    await _setMeta('alerts', address);
    if (cloud.accountId == null || await _isSignedOut(cloud)) return false;
    final perDay = <int, int>{};
    for (final n in jsonDecode(await _meta('notices') ?? '[]') as List) {
      final at = DateTime.fromMillisecondsSinceEpoch((n as Map)['at'] as int);
      // An alert fills its day, because one a day is enough. The server cannot
      // know that of a phone that got a new address in between.
      final room = n['type'] == NoticeType.air.name ? noticesPerDay : 1;
      perDay[dayOf(at)] = (perDay[dayOf(at)] ?? 0) + room;
    }
    final today = dayOf(now);
    final fullDays = [
      for (final MapEntry(key: day, value: count) in perDay.entries)
        if (day >= today && count >= noticesPerDay) day,
    ]..sort();
    final news = '$address ${cloud.accountId} $fullDays';
    if (!anew && news == _alertsTold) return false;
    try {
      final told = await cloud.keepAlerts(address, fullDays);
      _alertsTold = news;
      final arrived = await _arrivedToday();
      if (told != today || arrived.any((n) => n.$1 == NoticeType.air)) {
        return false;
      }
    } on Exception {
      return false;
    }
    await _unlessDeleted(() async {
      final notices = jsonDecode(await _meta('notices') ?? '[]') as List;
      await _setMeta(
        'notices',
        jsonEncode([
          ...notices,
          {'type': NoticeType.air.name, 'at': now.millisecondsSinceEpoch},
        ]),
      );
    });
    return true;
  });

  /// To be called before Firebase is asked for an address. False when there is
  /// no lung to warn. The answer can take long or get lost, but Firebase knows
  /// the phone from then on.
  Future<bool> wantAirAlerts() => _inTurn(() async {
    if (!await _hasBegun()) return false;
    if (await _meta('alerts') == null) await noteAirAlerts();
    return true;
  });

  /// Notes that Firebase knows this phone, and the server does not.
  Future<void> noteAirAlerts() => _setMeta('alerts', '');

  /// Firebase does not know this phone any more.
  Future<void> forgetAirAlerts() async {
    // Otherwise the server still has to hear of it.
    if (await _meta('alerts') == '') await _dropMeta('alerts');
  }

  /// Whether Firebase or the server may know this phone.
  Future<bool> hasAirAlerts() async => await _meta('alerts') != null;

  /// Makes the server forget this phone. When it cannot be reached, it is
  /// still to be done. Firebase is told after this ([forgetAirAlerts]).
  Future<void> dropAirAlerts(RecordCloud cloud) => _inTurn(() async {
    final address = await _meta('alerts');
    if (address == null || address.isEmpty) return;
    // Of an account that is signed out, the server drops the phone as soon as
    // Firebase says that the address is gone.
    if (cloud.accountId != null && !await _isSignedOut(cloud)) {
      try {
        await cloud.stopAlerts(address);
      } on Exception {
        return;
      }
    }
    _alertsTold = null;
    await noteAirAlerts();
  });

  Future<void> setPlace(Place place) => _unlessDeleted(() async {
    // Whoever follows the location of this phone means this phone.
    if (!place.manual && (await _recorded()).primary != null) {
      await _becomePrimary();
    }
    await _add('place', place.toJson());
  });

  /// Adds where this phone is now, unless the user picked a place by hand or
  /// follows another phone (ADR-0010).
  Future<void> follow(Place here) => _db.transaction(() async {
    final recorded = await _recorded();
    final place = recorded.place;
    if (recorded.born == null || place == null || place.manual) return;
    if (!await _isPrimary(recorded)) return;
    // Without a lookup, the last known country is the best guess. The next
    // time tries again.
    final now = here.inCountry(here.country ?? place.country);
    if (now.cell != place.cell || now.country != place.country) {
      await _add('place', now.toJson());
    }
  });

  Future<_RecordState> _recorded() async => _RecordState.of(await _rows());

  /// Until the user signs in on a second phone, there is only one.
  Future<bool> _isPrimary(_RecordState recorded) async =>
      recorded.primary == null || recorded.primary == await _meta('device');

  /// Makes this phone the one whose location the lung follows.
  Future<void> _becomePrimary() async {
    var device = await _meta('device');
    if (device == null) {
      await _setMeta('device', device = const Uuid().v4());
    }
    if ((await _recorded()).primary != device) {
      await _add('phone', {'device': device});
    }
  }

  /// Downloads whatever air data the living lung is missing. Returns false if
  /// any of it could not be fetched; the next call tries again.
  Future<bool> refreshAir() => _inTurn(_refreshAir);

  Future<bool> _refreshAir() async {
    final now = this.now;
    final rows = await _rows();
    final bornAt = rows.where((r) => r.kind == 'born').lastOrNull?.at;
    if (bornAt == null) return true;
    final today = dayOf(now);
    final birthDay = dayOf(DateTime.fromMillisecondsSinceEpoch(bornAt));
    final first = max(birthDay, today - _backfillDays);
    // First, because the lung is not itself without it, and what it reaches is
    // stored for good.
    if (await _meta('oldAir') != null) {
      try {
        await _fetchOldAir(_placeByHour(rows, birthDay, first - 1));
      } on Exception {
        return false;
      }
      await _dropMeta('oldAir');
    }
    final needed = _hoursByCell(_placeByHour(rows, first, today));

    var complete = true;
    for (final MapEntry(key: cell, value: hours) in needed.entries) {
      final fetchedAt = int.tryParse(await _meta('air:$cell') ?? '') ?? 0;
      if (now.millisecondsSinceEpoch - fetchedAt < _airMaxAge.inMilliseconds) {
        continue;
      }
      final known = (await _airHours(cell)).keys.toSet();
      final missing = hours.where((h) => !known.contains(h));
      final isCurrent = hours.last == _hourOf(dayStart(today + 1)) - 1;
      // From the last download on it was only a forecast, however long ago that
      // is, and also where the user has left since.
      final fetchedHour = fetchedAt ~/ Duration.millisecondsPerHour;
      final forecast = fetchedAt == 0
          ? const <int>[]
          : hours.where((h) => h >= fetchedHour);
      if (missing.isEmpty && forecast.isEmpty && !isCurrent) continue;
      final from = [
        if (missing.isNotEmpty) missing.first ~/ 24,
        if (forecast.isNotEmpty) forecast.first ~/ 24,
        if (isCurrent) hours.last ~/ 24 - 2,
      ].reduce(min);
      try {
        await _keepAir(
          cell,
          await _air.hourly(cell, fromDay: from, toDay: hours.last ~/ 24),
        );
        await _setMeta('air:$cell', '${now.millisecondsSinceEpoch}');
      } on Exception {
        complete = false;
      }
    }
    return complete;
  }

  /// Gets what another phone downloaded for days that the provider no longer
  /// has. The server still has them (ADR-0044).
  Future<void> _fetchOldAir(Map<int, Place> placeByHour) async {
    for (final MapEntry(key: cell, value: hours) in _hoursByCell(
      placeByHour,
    ).entries) {
      final known = await _airHours(cell);
      final days = {
        for (final h in hours)
          if (!known.containsKey(h)) h ~/ 24,
      }.toList();
      while (days.isNotEmpty) {
        final from = days.first;
        final to = days.lastWhere((d) => d < from + _backfillDays);
        await _keepAir(cell, await _air.hourly(cell, fromDay: from, toDay: to));
        days.removeWhere((d) => d <= to);
      }
    }
  }

  /// The daily mean PM2.5 of any [place], for the living lung's days that are
  /// over, or for today while there are none. Goes back as far as the provider does, and leaves out days without
  /// data. Only a question about the place, so it adds no records (ADR-0032).
  /// Throws when it needs a download that fails.
  Future<Map<int, double>> pm25In(Place place) async {
    final today = dayOf(now);
    final born = (await _rows()).lastWhere((r) => r.kind == 'born');
    final birthDay = dayOf(DateTime.fromMillisecondsSinceEpoch(born.at));
    final first = max(birthDay, today - _backfillDays);
    // As for the lung itself, today goes by the hours still to come, too.
    final last = birthDay == today ? today : today - 1;
    final end = _hourOf(dayStart(last + 1));
    final known = await _airHours(place.cell);
    final missing = [
      for (var h = _hourOf(dayStart(first)); h < end; h++)
        if (!known.containsKey(h)) h,
    ];
    if (missing.isNotEmpty) {
      final data = await _air.hourly(
        place.cell,
        fromDay: missing.first ~/ 24,
        toDay: missing.last ~/ 24,
      );
      data.removeWhere((hour, _) => hour >= end);
      final measured =
          now.millisecondsSinceEpoch ~/ Duration.millisecondsPerHour;
      // Later hours are only a forecast, which would pass for measured later.
      await _keepAir(place.cell, {
        for (final MapEntry(key: hour, value: pm25) in data.entries)
          if (hour < measured) hour: pm25,
      });
      known.addAll(data);
    }
    return _dailyMeans(known, first, last);
  }

  Future<void> _keepAir(String cell, Map<int, double> pm25ByHour) =>
      _unlessDeleted(
        () => _db.batch(
          (b) => b.insertAllOnConflictUpdate(_db.airHours, [
            for (final e in pm25ByHour.entries)
              AirHourRow(cell: cell, hour: e.key, pm25: e.value),
          ]),
        ),
      );

  /// Sends new records and fetches ones made elsewhere. Returns false when the
  /// backend cannot be reached, or the user is signed out; nothing is lost.
  Future<bool> sync(RecordCloud cloud) => _inTurn(
    () async => (!_deleted || await _hasBegun()) && await _sync(cloud),
  );

  Future<List<RecordRow>> _unsent() =>
      (_db.select(_db.records)..where((r) => r.synced.equals(false))).get();

  /// Whether there is anything that [sync] would send.
  Future<bool> hasUnsent() async => (await _unsent()).isNotEmpty;

  Future<bool> _sync(RecordCloud cloud) async {
    try {
      final account = await cloud.connect();
      if (await _isSignedOut(cloud)) return false;
      final remote = await cloud.pull(account);
      final here = LungSummary.of(await _rows()),
          there = LungSummary.of(remote);
      if (cloud.google != null && LungSummary.differ(here, there)) {
        // Two phones without a connection each started a lung. Only the user
        // can say which one stays, and is asked when signing in.
        await _setMeta('google', 'yes');
        await _setMeta('account', account);
        await cloud.leave();
        return false;
      }
      await _belongTo(account, google: cloud.google != null);
      await _adopt(remote);
      final unsent = await _unsent();
      if (unsent.isNotEmpty) {
        await cloud.push(account, unsent);
        await (_db.update(_db.records)
              ..where((r) => r.id.isIn([for (final r in unsent) r.id])))
            .write(const RecordsCompanion(synced: Value(true)));
      }
      return true;
    } on Exception {
      return false;
    }
  }

  /// Adds the records of the server that are not here yet. Two phones can both
  /// have noted the same payment or death, each at its own time. Then the one
  /// that the server keeps counts, or their lungs would differ for ever.
  Future<void> _adopt(List<RecordRow> remote) async {
    final known = {for (final r in await _rows()) r.id: r.at};
    final oldest = dayOf(now) - _backfillDays;
    if (remote.any((r) => r.day < oldest && !known.containsKey(r.id))) {
      await _setMeta('oldAir', 'missing');
    }
    // Onboarding writes several in the same millisecond, and the server does
    // not know their order. A lung is born last, into the habits before it.
    int order(RecordRow a, RecordRow b) => a.at != b.at
        ? a.at.compareTo(b.at)
        : (a.kind == 'born' ? 1 : 0) - (b.kind == 'born' ? 1 : 0);
    await _db.batch(
      (b) => b.insertAllOnConflictUpdate(_db.records, [
        for (final r in remote.toList()..sort(order))
          if (known[r.id] != r.at) r.copyWith(synced: true),
      ]),
    );
  }

  /// Remembers which account the records are sent to. One that is new has none
  /// of them, so everything is sent again.
  Future<void> _belongTo(String account, {required bool google}) =>
      _db.transaction(() async {
        if (await _meta('account') != account) {
          await _db
              .update(_db.records)
              .write(const RecordsCompanion(synced: Value(false)));
          await _setMeta('account', account);
        }
        if (google) await _setMeta('google', 'yes');
      });

  /// Whether the records belong to a Google account that is not the one open
  /// on this phone. A hidden account that is gone is simply replaced, but this
  /// one can still hold the lung.
  Future<bool> _isSignedOut(RecordCloud cloud) async =>
      (await usesGoogle() || cloud.google != null) &&
      await _meta('account') != cloud.accountId;

  /// Whether the user signed in on this phone, even if it is signed out again.
  Future<bool> usesGoogle() async => await _meta('google') != null;

  Future<Account> account(RecordCloud cloud) async {
    final signedOut = await _isSignedOut(cloud);
    return (google: signedOut ? null : cloud.google, signedOut: signedOut);
  }

  /// Signs in with a Google account (ADR-0044). The lung here is linked to it,
  /// or the lung of that account comes here. [choose] is asked only when there
  /// are two different ones. Throws when it could not be finished; then no lung
  /// is lost, and signing in again goes on from there.
  Future<SignInOutcome> signIn(
    RecordCloud cloud,
    GoogleProof proof, {
    required ChooseLung choose,
  }) => _inTurn(() async {
    await _leaveOthers(cloud);
    final outcome = await _signIn(cloud, proof, choose);
    if (outcome == SignInOutcome.cancelled || !await _hasBegun()) {
      return outcome;
    }
    // The phone in the user's hand is the one they carry.
    await _db.transaction(_becomePrimary);
    final sent = await _sync(cloud);
    return outcome == SignInOutcome.kept && !sent
        ? SignInOutcome.linkedOnly
        : outcome;
  });

  /// Has the server remember which payments belong to dead lungs, before the
  /// records that say so are gone. It must not keep anyone from deleting.
  Future<void> _tellDeaths(RecordCloud cloud) async {
    final held = (await _recorded()).held;
    if (held.isEmpty || cloud.accountId == null) return;
    try {
      await cloud.settlePurchases(const [], held, take: false);
    } on Exception {
      return;
    }
  }

  /// Lets go of a Google account that is open here but does not hold the
  /// records of this phone. It can hold the lung of another one.
  Future<void> _leaveOthers(RecordCloud cloud) async {
    if (cloud.google != null && await _isSignedOut(cloud)) await cloud.leave();
  }

  Future<SignInOutcome> _signIn(
    RecordCloud cloud,
    GoogleProof proof,
    ChooseLung choose,
  ) async {
    if (await cloud.linkGoogle(proof)) {
      await _belongTo(cloud.accountId!, google: true);
      return await _hasBegun() ? SignInOutcome.kept : SignInOutcome.noLung;
    }
    await _tellDeaths(cloud);
    final other = await cloud.open(proof);
    try {
      final account = other.accountId!;
      final theirs = await other.pull(account);
      final mine = await _rows();
      final here = LungSummary.of(mine), there = LungSummary.of(theirs);
      var replace = here == null;
      if (LungSummary.differ(here, there)) {
        switch (await choose(here!, there!)) {
          case null:
            return SignInOutcome.cancelled;
          case Keep.here:
            await (cloud.accountId == account ? cloud : other).deleteAccount();
            if (!await cloud.linkGoogle(proof)) {
              throw Exception('Another phone was faster');
            }
            await _belongTo(cloud.accountId!, google: true);
            await _keepGifts(theirs);
            return SignInOutcome.kept;
          case Keep.there:
            replace = true;
        }
      }
      if (!replace) await other.push(account, mine);
      // By now the hidden account has nothing that is still wanted. It goes
      // first: if that fails, the phone is as it was.
      if (cloud.accountId != account) await cloud.deleteAccount();
      await _db.transaction(() async {
        if (here == null && await _hasBegun()) {
          throw Exception('A lung was started in the meantime');
        }
        if (replace) {
          await _db.delete(_db.records).go();
          // As if the app had been closed since, so that days without a word
          // are asked about.
          if (theirs.lastOrNull case final last?) {
            await _setMeta('lastOpen', '${last.day}');
          }
        }
        await _belongTo(account, google: true);
        await _adopt(theirs);
        if (replace) await _keepGifts(mine);
        // Other places or days are needed now than when it was last fetched.
        await (_db.delete(_db.meta)..where((m) => m.key.like('air:%'))).go();
      });
      if (replace) await _wipeTraces();
      await cloud.become(other);
      return replace
          ? there == null
                ? SignInOutcome.noLung
                : SignInOutcome.restored
          : SignInOutcome.kept;
    } finally {
      await other.close();
    }
  }

  /// Gifts outlive the lung that the user gave up in [lost]: only these records
  /// tell the server whose they are, and no store can bring them back.
  Future<void> _keepGifts(List<RecordRow> lost) => _db.batch(
    (b) => b.insertAll(_db.records, [
      for (final r in lost)
        if (r.kind == 'gift' ||
            r.kind == 'purchase' &&
                (jsonDecode(r.payload) as Map)['gift'] == true)
          r.copyWith(synced: false),
    ], mode: InsertMode.insertOrIgnore),
  );

  /// Records stay for ever, but for this (ADR-0042) and a lung that the user
  /// gave up for another one when signing in (ADR-0044). Deletes all
  /// there is about the user, on the server and then here. When the server
  /// cannot be asked it throws, and everything is still here.
  Future<void> deleteEverything(RecordCloud? cloud) => _inTurn(() async {
    // One that was cut short goes on until it is done: the user said yes twice,
    // and the server may have done its part already.
    final goesOn = await deletionWasCutShort();
    await _setMeta('deleting', 'yes');
    try {
      if (cloud != null) {
        await _leaveOthers(cloud);
        await _tellDeaths(cloud);
        await cloud.deleteAccount();
      }
    } catch (_) {
      if (!goesOn) await _dropMeta('deleting');
      rethrow;
    }
    _deleted = true;
    await _db.transaction(() async {
      for (final table in _db.allTables) {
        await _db.delete(table).go();
      }
    });
    await _wipeTraces();
  });

  /// Deleted rows stay readable in the file until it is written anew. That
  /// needs some free space, and all else is done by then, so it may fail.
  Future<void> _wipeTraces() async {
    try {
      await _db.customStatement('VACUUM');
    } catch (_) {}
  }

  /// Whether the app was closed in the middle of [deleteEverything]. The user
  /// has said yes twice by then, and the server may have done its part.
  Future<bool> deletionWasCutShort() async => await _meta('deleting') != null;

  static int _hourOf(DateTime t) =>
      t.millisecondsSinceEpoch ~/ Duration.millisecondsPerHour;

  /// Where the user was in each hour of these days. A place holds until the
  /// next one; the first also covers the time before it.
  Map<int, Place> _placeByHour(List<RecordRow> rows, int from, int to) {
    final places = [
      for (final r in rows)
        if (r.kind == 'place')
          (
            hour: r.at ~/ Duration.millisecondsPerHour,
            place: Place.fromJson(
              jsonDecode(r.payload) as Map<String, dynamic>,
            ),
          ),
    ];
    final result = <int, Place>{};
    if (places.isEmpty) return result;
    var i = 0;
    final end = _hourOf(dayStart(to + 1));
    for (var h = _hourOf(dayStart(from)); h < end; h++) {
      while (i + 1 < places.length && places[i + 1].hour <= h) {
        i++;
      }
      result[h] = places[i].place;
    }
    return result;
  }

  Map<String, List<int>> _hoursByCell(Map<int, Place> placeByHour) {
    final result = <String, List<int>>{};
    for (final MapEntry(key: hour, value: place) in placeByHour.entries) {
      (result[place.cell] ??= []).add(hour);
    }
    return result;
  }

  /// The short name of the place with the most hours of [day].
  String _mainPlace(Map<int, Place> placeByHour, int day) {
    final hours = <String, int>{};
    final end = _hourOf(dayStart(day + 1));
    for (var h = _hourOf(dayStart(day)); h < end; h++) {
      if (placeByHour[h]?.shortLabel case final name?) {
        hours[name] = (hours[name] ?? 0) + 1;
      }
    }
    if (hours.isEmpty) return '';
    return hours.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  Future<Map<int, double>> _airHours(String cell) async {
    final rows = await (_db.select(
      _db.airHours,
    )..where((a) => a.cell.equals(cell))).get();
    return {for (final r in rows) r.hour: r.pm25};
  }

  Future<Map<int, double>> _pm25ByDay(
    Map<int, Place> placeByHour,
    int from,
    int to,
  ) async {
    final known = <int, double>{};
    for (final e in _hoursByCell(placeByHour).entries) {
      final air = await _airHours(e.key);
      for (final h in e.value) {
        if (air[h] case final pm?) known[h] = pm;
      }
    }
    return _dailyMeans(known, from, to);
  }

  /// Leaves out days with too few hours of data.
  static Map<int, double> _dailyMeans(Map<int, double> air, int from, int to) {
    final result = <int, double>{};
    for (var day = from; day <= to; day++) {
      final end = _hourOf(dayStart(day + 1));
      var sum = 0.0, count = 0;
      for (var h = _hourOf(dayStart(day)); h < end; h++) {
        if (air[h] case final pm?) {
          sum += pm;
          count++;
        }
      }
      if (count >= _minHours) result[day] = sum / count;
    }
    return result;
  }

  /// When air was last fetched, for any place.
  Future<DateTime?> _lastAirAt() async {
    final rows = await (_db.select(
      _db.meta,
    )..where((m) => m.key.like('air:%'))).get();
    if (rows.isEmpty) return null;
    return DateTime.fromMillisecondsSinceEpoch(
      rows.map((r) => int.parse(r.value)).reduce(max),
    );
  }

  Future<String?> _meta(String key) async => (await (_db.select(
    _db.meta,
  )..where((m) => m.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _setMeta(String key, String value) => _db
      .into(_db.meta)
      .insertOnConflictUpdate(MetaRow(key: key, value: value));

  Future<void> _dropMeta(String key) =>
      (_db.delete(_db.meta)..where((m) => m.key.equals(key))).go();

  /// All records, oldest first. rowid keeps records from the same millisecond
  /// in the order they were written.
  Future<List<RecordRow>> _rows() =>
      (_db.select(_db.records)..orderBy([
            (r) => OrderingTerm.asc(r.at),
            (r) => OrderingTerm.asc(const CustomExpression<int>('rowid')),
          ]))
          .get();

  /// Everything about the user as it is stored, oldest first.
  Future<List<RecordRow>> records() => _rows();

  /// Reads and adds in one step, so that a deletion cannot come in between.
  Future<AppSnapshot> load() => _db.transaction(_load);

  Future<AppSnapshot> _load() async {
    final rows = await _rows();
    final recorded = _RecordState.of(rows);
    final _RecordState(:place, :habits, :steps, :choices, :memorials) =
        recorded;
    final born = recorded.born;
    _born = born == null ? null : DateTime.fromMillisecondsSinceEpoch(born.at);
    final now = this.now;
    if (born == null) {
      return AppSnapshot(
        at: now,
        phase: AppPhase.onboarding,
        owned: recorded.rights.at(now, sells: _sells),
      );
    }

    final today = dayOf(now);
    if (recorded.dead.contains(born.id)) {
      return _withoutLung(rows, recorded, now: now, today: today);
    }

    final birthDay = dayOf(DateTime.fromMillisecondsSinceEpoch(born.at));
    final placeByHour = _placeByHour(rows, birthDay, today);
    final pm25ByDay = await _pm25ByDay(placeByHour, birthDay, today);
    Lung lungAt(DateTime now, _RecordState recorded) => _lungAt(
      now,
      born: born,
      usualAtBirth: recorded.usualAtBirth,
      events: recorded.events,
      pauses: recorded.rights.pausesUntil(now),
      pm25ByDay: pm25ByDay,
      placeByHour: placeByHour,
    );
    final lung = lungAt(now, recorded);
    final owned = recorded.rights.at(now, sells: _sells);
    final isPaused = owned.paused != null;
    final triggers = recorded.triggersOn(today);
    final Lung(:days, :states) = lung;
    // What is stored for good has to wait for it.
    final knowsOldAir = await _meta('oldAir') == null;

    // Days on which the lung stood still need no answer.
    final lastUsed = await _lastUsed(rows, today);
    final wasAway =
        habits.smokes &&
        // Today makes one more.
        lung.finishedDays
                .where((d) => d.day > lastUsed && d.steps > 0)
                .length >=
            absenceDays - 1;
    if (!wasAway) {
      final lastOpen = int.tryParse(await _meta('lastOpen') ?? '') ?? today;
      await _setMeta('lastOpen', '$today');
      // Nothing to ask someone who does not smoke, but days without the app
      // must not count against a step. A record from those days means that it
      // was used on another phone.
      final wasUsed = rows.any((r) => r.day > lastOpen && r.day < today);
      if (!habits.smokes &&
          today - lastOpen >= absenceDays &&
          steps.hasStep &&
          !wasUsed) {
        await _add('away', {
          'from': lastOpen + 1,
          'to': today - 1,
        }, id: 'away-${born.id}-$today');
        return _load();
      }
      if (knowsOldAir && _isFinalDeath(days, states, today)) {
        final lived = days.take(states.length);
        await _add('died', {
          'lungId': born.id,
          'cause': states.last.death!.name,
          'age': states.last.lungAge,
          'day': lived.last.day,
          'averageDose':
              lived.fold(0.0, (sum, d) => sum + d.dose) / lived.length,
        }, id: 'died-${born.id}');
        return _load();
      }
    }

    final answered = days.last.logged != null;

    // Looks a week ahead, as if nothing more were logged, to know what can be
    // told by a notification. Someone who smokes has no smoke-free days there,
    // because days without an answer count as usual. Days away say nothing
    // until the user has answered for them.
    final ahead = dayStart(today + daysAhead);
    final smokeFree = wasAway
        ? const <int>[]
        : _smokeFree(recorded, until: ahead);
    final toCome = <Milestone>[];
    Lung? lungAhead;
    final fetchedAt = switch (int.tryParse(
      await _meta('air:${place?.cell}') ?? '',
    )) {
      final at? => DateTime.fromMillisecondsSinceEpoch(at),
      null => null,
    };
    if (!wasAway) {
      lungAhead = lungAt(ahead, recorded);
      for (final m in newMilestones(
        smokeFree: smokeFree,
        lung: lungAhead,
        airKnownBefore: fetchedAt == null || !knowsOldAir
            ? birthDay
            : dayOf(fetchedAt),
        known: recorded.milestones,
      )) {
        if (m.day < today) {
          // Stored for good, like a death, so that air data or records that
          // arrive later never take it away.
          await _add('milestone', m.toJson(), id: m.id);
          recorded.milestones.add(m);
          recorded.unseen.add(m);
        } else if (m.day - birthDay < lungAhead.states.length &&
            lungAhead.states[m.day - birthDay].death == null) {
          toCome.add(m);
        }
      }
    }
    final smokedToday = (days.last.logged ?? 0) > 0;
    final unseen = latestFirst(recorded.unseen);
    final news = [
      if (!smokedToday)
        for (final m in unseen)
          if (m.day == unseen.first.day && m.day >= today - _newsDays) m,
    ];

    /// What the plan led to on an earlier day, by the end of it.
    ({int day, double yearsLost})? outlookOn(int day) {
      final then = dayStart(day + 1).subtract(const Duration(milliseconds: 1));
      final past = _RecordState.of([
        for (final r in rows)
          if (r.at <= then.millisecondsSinceEpoch) r,
      ]);
      final years = makePlan(
        lung: lungAt(then, past),
        habits: past.habits,
        choices: past.choices,
        steps: past.steps,
        triggers: past.triggersOn(day),
      ).withPlan?.yearsLost.last;
      return years == null ? null : (day: day, yearsLost: years);
    }

    LungPlan planOf(
      Lung lung, {
      ({int day, double yearsLost})? before,
      Map<int, double> airToCome = const {},
    }) => makePlan(
      lung: lung,
      habits: habits,
      choices: choices,
      steps: steps,
      triggers: triggers,
      before: before,
      airToCome: airToCome,
    );
    final plan = planOf(
      lung,
      before: birthDay < today ? outlookOn(max(birthDay, today - 7)) : null,
      airToCome: {
        if (place != null)
          for (final MapEntry(key: hour, value: pm) in (await _airHours(
            place.cell,
          )).entries)
            if (hour >= _hourOf(now) && hour < _hourOf(dayStart(today + 1)))
              DateTime.fromMillisecondsSinceEpoch(
                hour * Duration.millisecondsPerHour,
              ).hour: pm,
      },
    );

    final arrived = await _arrivedToday();
    // After a move without a connection, today still has the last place's air.
    final airAt = fetchedAt ?? await _lastAirAt();

    return AppSnapshot(
      at: now,
      oldAirAt: airAt != null && now.difference(airAt) > _airMaxAge
          ? airAt
          : null,
      phase: wasAway ? AppPhase.catchUp : AppPhase.alive,
      aqiScale: recorded.pickedScale ?? AqiScale.forCountry(place?.country),
      aqiScaleIsAuto: recorded.pickedScale == null,
      switchedOff: recorded.switchedOff,
      look: recorded.look,
      autoBackdrop: backdropFor(place, now, await _land),
      pickedBackdrop: recorded.pickedBackdrop,
      notices: NoticePlan(
        now: now,
        lung: lung,
        isPausedAt: (at) => recorded.rights.at(at, sells: _sells).isPaused,
        lungAhead: lungAhead,
        lungAt: (at) => lungAt(at, recorded),
        week: plan.week,
        weekOf: (lung) => planOf(lung).week,
        milestones: toCome,
        askTonight: !answered,
        smokes: habits.smokes,
        switchedOff: recorded.switchedOff,
        arrivedToday: [for (final (type, _) in arrived) type],
      ).notices(),
      place: place,
      isPrimary: await _isPrimary(recorded),
      habits: habits,
      memorials: memorials,
      milestones: latestFirst(recorded.milestones),
      news: news,
      newWeek: switch (weekSummaries(lung).lastOrNull) {
        final week?
            when week.isKnown &&
                week.number > recorded.weekSeen &&
                today - week.to <= _weekNewsDays =>
          week,
        _ => null,
      },
      smokeFreeDays: recorded.smokedSince == null
          ? null
          : SmokeFreeDays.of(
              [
                for (final day in smokeFree)
                  if (day < today) day,
              ],
              today: today,
              smokedToday: smokedToday,
            ),
      cravings: recorded.cravings,
      triggers: triggers,
      ifThens: recorded.ifThens,
      // Without an answer the lung would count a usual day, but not while it
      // stands still.
      askSmokeFree: habits.smokes && now.hour >= 18 && !answered && !isPaused,
      lung: lung,
      today: lung.today,
      owned: owned,
      gifts: [...recorded.gifts.values],
      money: _moneySaved(recorded, today: today),
      breathing: _breathing(recorded, today),
      plan: plan,
    );
  }

  static BreathingWeek? _breathing(_RecordState recorded, int today) =>
      switch (recorded.breathingSince) {
        null => null,
        final since => BreathingWeek.of(
          since: since,
          done: recorded.breathed,
          today: today,
        ),
      };

  /// After a death there is no lung, but the user, the air and the help stay.
  Future<AppSnapshot> _withoutLung(
    List<RecordRow> rows,
    _RecordState recorded, {
    required DateTime now,
    required int today,
  }) async {
    final _RecordState(:place, :habits) = recorded;
    final day = resolveDays(
      bornAt: dayStart(today),
      now: now,
      events: recorded.events,
      pm25ByDay: await _pm25ByDay(
        _placeByHour(rows, today - 1, today),
        today - 1,
        today,
      ),
    ).last;
    final airAt = await _lastAirAt();
    return AppSnapshot(
      at: now,
      phase: recorded.waits ? AppPhase.noLung : AppPhase.dead,
      oldAirAt: airAt != null && now.difference(airAt) > _airMaxAge
          ? airAt
          : null,
      today: day,
      owned: recorded.rights.at(now, sells: _sells),
      gifts: [...recorded.gifts.values],
      aqiScale: recorded.pickedScale ?? AqiScale.forCountry(place?.country),
      aqiScaleIsAuto: recorded.pickedScale == null,
      switchedOff: recorded.switchedOff,
      look: recorded.look,
      autoBackdrop: backdropFor(place, now, await _land),
      pickedBackdrop: recorded.pickedBackdrop,
      place: place,
      isPrimary: await _isPrimary(recorded),
      habits: habits,
      memorials: recorded.memorials,
      milestones: latestFirst(recorded.milestones),
      smokeFreeDays: recorded.smokedSince == null
          ? null
          : SmokeFreeDays.of(
              _smokeFree(recorded, until: dayStart(today)),
              today: today,
              smokedToday: (day.logged ?? 0) > 0,
            ),
      cravings: recorded.cravings,
      triggers: recorded.triggersOn(today),
      ifThens: recorded.ifThens,
      money: _moneySaved(recorded, today: today),
      breathing: _breathing(recorded, today),
    );
  }

  /// The user's days without a cigarette that are over by the midnight [until].
  /// They go back to when the user first smoked here, through any lungs before
  /// this one.
  static List<int> _smokeFree(
    _RecordState recorded, {
    required DateTime until,
  }) {
    final since = recorded.smokedSince;
    if (since == null) return const [];
    return [
      for (final d in _daysOver(recorded, until: until))
        if (d.day >= since && d.smokeFree) d.day,
    ];
  }

  /// Null for someone who never smoked, and without a price.
  static MoneySaved? _moneySaved(_RecordState recorded, {required int today}) {
    final _RecordState(:smokedSince, :packPrices) = recorded;
    if (smokedSince == null || packPrices.isEmpty) return null;
    return MoneySaved.of(
      _daysOver(recorded, until: dayStart(today)),
      usual: recorded.usualAtStart,
      start: smokedSince,
      prices: packPrices,
    );
  }

  /// Every day of the user, through all their lungs, that is over by the
  /// midnight [until]. Without the air.
  static Iterable<ResolvedDay> _daysOver(
    _RecordState recorded, {
    required DateTime until,
  }) => resolveDays(
    bornAt: DateTime.fromMillisecondsSinceEpoch(
      recorded.births.values.first.at,
    ),
    now: until,
    events: recorded.events,
    pm25ByDay: const {},
  ).where((d) => d.day < dayOf(until));

  Lung _lungAt(
    DateTime now, {
    required RecordRow born,
    required double usualAtBirth,
    required List<LungEvent> events,
    required List<Pause> pauses,
    required Map<int, double> pm25ByDay,
    required Map<int, Place> placeByHour,
  }) {
    final p = jsonDecode(born.payload) as Map<String, dynamic>;
    final bornAt = DateTime.fromMillisecondsSinceEpoch(born.at);
    final startAge = (p['startAge'] as num).toDouble();
    final days = resolveDays(
      bornAt: bornAt,
      now: now,
      events: events,
      pm25ByDay: pm25ByDay,
      pauses: pauses,
    );
    return Lung(
      id: born.id,
      name: p['name'] as String,
      startAge: startAge,
      usualAtBirth: usualAtBirth,
      bornAt: bornAt,
      days: days,
      places: [for (final d in days) _mainPlace(placeByHour, d.day)],
      states: simulate(
        lungId: born.id,
        startAge: startAge,
        days: [for (final d in days) d.input],
        modelVersion: p['model'] as int,
      ),
    );
  }

  /// A death counts once its day is over and no air data that could still
  /// arrive is missing.
  static bool _isFinalDeath(
    List<ResolvedDay> days,
    List<LungState> states,
    int today,
  ) {
    if (states.last.death == null) return false;
    final lived = days.take(states.length);
    return lived.last.day < today &&
        !lived.any((d) => d.airEstimated && d.day >= today - _backfillDays);
  }
}

/// What the records add up to, oldest first, before any day is worked out.
class _RecordState {
  _RecordState._();

  factory _RecordState.of(List<RecordRow> rows) {
    final recorded = _RecordState._();
    for (final r in rows) {
      final at = DateTime.fromMillisecondsSinceEpoch(r.at);
      final p = jsonDecode(r.payload) as Map<String, dynamic>;
      double? number(String key) => (p[key] as num?)?.toDouble();
      switch (r.kind) {
        case 'born':
          recorded.born = r;
          recorded.steps = StepLog();
          recorded.weekSeen = 0;
          recorded.births[r.id] = r;
          recorded.usualAtBirth = recorded.habits.baseline;
          recorded.unseen.removeWhere((m) => m.kind == MilestoneKind.wonBack);
          recorded.waits = false;
          recorded.rights.born(
            at,
            trial: p['trial'] as bool?,
            purchase: p['purchase'] as String?,
          );
        case 'purchase':
          if (Purchase.fromJson(p) case final purchase?) {
            recorded.rights.told(purchase, at);
          }
        case 'gift':
          if (GivenGift.fromJson(p) case final gift?) {
            recorded.gifts[gift.id] = gift;
          }
        case 'noLung':
          recorded.waits = true;
        case 'died':
          final birth = recorded.births[p['lungId']]!;
          recorded.dead.add(birth.id);
          recorded.rights.died(
            DeathCause.values.byName(p['cause'] as String),
            day: p['day'] as int,
          );
          recorded.memorials.insert(
            0,
            Memorial(
              name: (jsonDecode(birth.payload) as Map)['name'] as String,
              cause: DeathCause.values.byName(p['cause'] as String),
              age: number('age')!,
              bornDay: birth.day,
              diedDay: p['day'] as int,
              averageDose: number('averageDose')!,
            ),
          );
        case 'catchUp':
          recorded.steps.away(p['from'] as int, p['to'] as int);
          recorded.events.add(
            CatchUp(
              at,
              r.day,
              from: p['from'] as int,
              to: p['to'] as int,
              perDay: number('perDay')!,
            ),
          );
        case 'place':
          recorded.place = Place.fromJson(p);
        case 'phone':
          recorded.primary = p['device'] as String;
        case 'habits':
          final h = HabitsChanged(
            at,
            r.day,
            baseline: number('baseline'),
            hoursOutside: number('hoursOutside'),
            purifier: p['purifier'] as bool?,
          );
          recorded.events.add(h);
          if (h.baseline case final usual? when usual > 0) {
            recorded.smokedSince ??= r.day;
            // Another number on the same day corrects the first one.
            if (recorded.smokedSince == r.day) recorded.usualAtStart = usual;
          }
          recorded.habits = Habits(
            baseline: h.baseline ?? recorded.habits.baseline,
            hoursOutside: h.hoursOutside ?? recorded.habits.hoursOutside,
            purifier: h.purifier ?? recorded.habits.purifier,
          );
        case 'packPrice':
          // Taken out first, to keep the order when a day comes again after a
          // flight west.
          recorded.packPrices.remove(r.day);
          if (PackPrice.fromJson(p) case final price?) {
            recorded.packPrices[r.day] = price;
          } else {
            recorded.packPrices.clear();
          }
        case 'prefs':
          if (p.containsKey('aqiScale')) {
            final name = p['aqiScale'] as String?;
            recorded.pickedScale = name == null
                ? null
                : AqiScale.values.byName(name);
          }
          // "Not now" during onboarding, which is the only one to switch off
          // both at once. It was meant for the types that came later, too.
          if (p[NoticeType.eveningCheck.prefKey] == false &&
              p[NoticeType.milestone.prefKey] == false) {
            recorded.switchedOff.addAll(NoticeType.values);
          }
          for (final type in NoticeType.values) {
            switch (p[type.prefKey]) {
              case true:
                recorded.switchedOff.remove(type);
              case false:
                recorded.switchedOff.add(type);
            }
          }
          // A newer version, backed up from another phone, may know more looks.
          // FeFu was saved as Mochi at first (ADR-0029).
          recorded.look = p['look'] == 'mochi'
              ? CharacterLook.fefu
              : CharacterLook.values.asNameMap()[p['look']] ?? recorded.look;
          if (p.containsKey('backdrop')) {
            final name = p['backdrop'] as String?;
            recorded.pickedBackdrop = name == null
                ? null
                : Backdrop.values.asNameMap()[name] ?? recorded.pickedBackdrop;
          }
        case 'plan':
          final newGoal = p.containsKey('goal');
          final goal = p['goal'] as String?;
          final hasGoal = recorded.choices.goal != null;
          final startDay = p['on'] as int? ?? r.day;
          if (newGoal && (goal != null || hasGoal)) {
            recorded.steps.goalChanged(
              r.day,
              replacesStep:
                  recorded.choices.hasBegun(r.day) ||
                  goal != null && startDay <= r.day,
            );
          }
          if (p['postponed'] == true) recorded.steps.postpone(r.day);
          recorded.choices = PlanChoices(
            goal: !newGoal
                ? recorded.choices.goal
                : goal == null
                ? null
                : PlanAction.values.byName(goal),
            startDay: newGoal ? startDay : recorded.choices.startDay,
            from: p['from'] as int? ?? recorded.choices.from,
            also: {
              for (final a in [PlanAction.mask, PlanAction.purifier])
                if (p[a.name] as bool? ?? recorded.choices.also.contains(a)) a,
            },
            aim: newGoal
                ? FinalGoal.fromJson(p['aim'] as Map<String, dynamic>?)
                : recorded.choices.aim,
          );
        case 'step':
          recorded.steps.choose(WeekStep.fromJson(p), r.day);
        case 'away':
          recorded.steps.away(p['from'] as int, p['to'] as int);
        case 'milestone':
          final name =
              (jsonDecode(recorded.births[p['lungId']]!.payload)
                  as Map)['name'];
          if (Milestone.fromJson(p, name: name as String) case final m?) {
            recorded.milestones.add(m);
            recorded.unseen.add(m);
          }
        case 'milestonesSeen':
          recorded.unseen.clear();
        case 'weekSeen':
          recorded.weekSeen = p['week'] as int;
        case 'breathStep':
          recorded.breathingSince = p['on'] == true ? r.day : null;
        case 'breath':
          recorded.breathed.add(r.day);
        case 'craving':
          recorded._cravings[r.id] = Craving(
            id: r.id,
            startedAt: at,
            help: CravingHelp.values.asNameMap()[p['help']] ?? CravingHelp.move,
          );
          recorded._loggedBefore[r.id] = (
            day: r.day,
            count: recorded._loggedFrom(r.day),
          );
        case 'cravingHelp':
          if (recorded._cravings[p['craving']] case final it?) {
            recorded._cravings[it.id] = it.tried(
              CravingHelp.values.asNameMap()[p['help']] ?? it.help,
              at,
              stillThere: p['stillThere'] == true,
            );
          }
        case 'cravingEnd':
          if (recorded._cravings[p['craving']] case final it?) {
            recorded._cravings[it.id] = it.ended(
              CravingEnd.values.asNameMap()[p['end']],
              at,
              loggedOne: p['logged'] == true,
            );
          }
        case 'smoke':
          recorded.events.add(Smoked(at, r.day));
          (recorded._cigarettes[r.day] ??= []).add((id: r.id, at: at));
          recorded._logged.update(r.day, (n) => n + 1, ifAbsent: () => 1);
        case 'total':
          recorded.events.add(SmokeTotal(at, r.day, p['count'] as int?));
          final count = p['count'] as int? ?? 0;
          recorded._logged[r.day] = count;
          final known = recorded._cigarettes[r.day] ?? const [];
          recorded._cigarettes[r.day] = [
            ...known.take(count),
            // Nobody saw when these were smoked.
            for (var i = known.length; i < count; i++) null,
          ];
        case 'trigger':
          recorded._triggers[p['cigarette'] as String] = _trigger(p);
        case 'ifThen':
          if (Trigger.values.asNameMap()[p['trigger']] case final trigger?
              when trigger != Trigger.other) {
            if (p['then'] case final String then) {
              recorded.ifThens[trigger] = then;
            } else {
              recorded.ifThens.remove(trigger);
            }
          }
        case 'without':
          if (_trigger(p) case final trigger?) {
            recorded.steps.tick(trigger, r.day, done: p['done'] == true);
          }
        case 'n95':
          recorded.events.add(N95Worn(at, r.day, p['worn'] as bool));
      }
    }
    return recorded;
  }

  /// Null when there is none. One that only a newer version knows is
  /// [Trigger.other] here.
  static Trigger? _trigger(Map<String, dynamic> p) => switch (p['trigger']) {
    null => null,
    final name => Trigger.values.asNameMap()[name] ?? Trigger.other,
  };

  Place? place;

  /// The phone whose location counts, or null while there is only one.
  String? primary;
  var habits = const Habits();
  RecordRow? born;

  /// Cigarettes on a typical day, as they were when [born] was.
  var usualAtBirth = 0.0;
  final births = <String, RecordRow>{};
  final memorials = <Memorial>[];

  final milestones = <Milestone>[];

  /// Those of [milestones] that the user has not put away.
  final unseen = <Milestone>[];

  /// The number of the last week that the user has looked at or put away.
  var weekSeen = 0;

  /// The first day with a number of cigarettes on a typical day.
  int? smokedSince;

  /// Cigarettes on a typical day, as the user said on that day.
  var usualAtStart = 0.0;

  /// The last one of each day that has any, in the order they were entered.
  final packPrices = <int, PackPrice>{};
  final dead = <String>{};
  final rights = LungRights();

  /// Those that the user paid for, by their ids, in the order they came.
  final gifts = <String, GivenGift>{};

  /// What the server may not know yet, or not whose it is.
  List<HeldPurchase> get held => [
    ...rights.held,
    for (final g in gifts.values)
      (id: g.id, rev: g.rev, replaced: false, spent: false),
  ];

  /// Whether the user wants no new lung for now.
  var waits = false;
  AqiScale? pickedScale;
  final switchedOff = <NoticeType>{};
  var look = CharacterLook.fefu;

  /// Null while the place decides.
  Backdrop? pickedBackdrop = Backdrop.sky;
  var choices = const PlanChoices();
  var steps = StepLog();
  int? breathingSince;
  final breathed = <int>{};

  /// By their ids, oldest first.
  final _cravings = <String, Craving>{};
  CravingLog get cravings => CravingLog([
    for (final c in _cravings.values)
      c.withSmokedSince(switch (_loggedBefore[c.id]!) {
        (:final day, :final count) => _loggedFrom(day) > count,
      }),
  ]);

  /// Cigarettes logged on each day, and how many there were from its day on when
  /// a craving began.
  final _logged = <int, int>{};
  final _loggedBefore = <String, ({int day, int count})>{};
  int _loggedFrom(int day) =>
      _logged.entries.fold(0, (sum, e) => e.key >= day ? sum + e.value : sum);
  final events = <LungEvent>[];

  /// The cigarettes of each day in the order they were logged, with null for
  /// those that only came with a total.
  final _cigarettes = <int, List<({String id, DateTime at})?>>{};

  /// By the ids of the cigarettes.
  final _triggers = <String, Trigger?>{};
  final ifThens = <Trigger, String>{};

  TriggerLog triggersOn(int today) => TriggerLog(
    today: today,
    all: [
      for (final MapEntry(key: day, value: cigarettes) in _cigarettes.entries)
        for (final c in cigarettes.nonNulls)
          Cigarette(id: c.id, at: c.at, day: day, trigger: _triggers[c.id]),
    ],
  );
}
