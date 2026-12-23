import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:lung_model/lung_model.dart';
import 'package:uuid/uuid.dart';

import 'air_source.dart';
import 'app_state.dart';
import 'database.dart';
import 'plan.dart';
import 'record_cloud.dart';

export 'air_source.dart';
export 'app_state.dart';
export 'plan.dart';
export 'record_cloud.dart';

const _absenceDays = 3;

/// The provider keeps about three months of past data.
const _backfillDays = 90;
const _airMaxAge = Duration(hours: 3);

/// Hours of data a day needs before its mean counts as measured.
const _minHours = 16;

/// The only way the screens read or change anything. Every change adds a
/// record; [load] works everything out from the records (ADR-0010).
class AppStore {
  AppStore({required this._db, required this._clock, required this._air});

  final AppDatabase _db;
  final DateTime Function() _clock;
  final AirSource _air;

  Future<void> _add(String kind, Map<String, dynamic> payload, {String? id}) {
    final now = _clock();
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
    await _add('profile', {'age': age});
    await _add('habits', {'baseline': baseline});
    await _add('place', place.toJson());
    await _add('born', {
      'name': lungName,
      'startAge': age,
      'model': currentModelVersion,
    });
  });

  Future<void> logCigarette() => _add('smoke', {});

  /// Adds a lower total instead of deleting the tap.
  Future<void> undoCigarette() async {
    final logged = (await load()).lung?.today.logged ?? 0;
    if (logged > 0) {
      await _add('total', {'count': logged > 1 ? logged - 1 : null});
    }
  }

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

  /// Starts [PlanAction.quit] or [PlanAction.cutDown] from today, or drops the
  /// smoking goal with null.
  Future<void> planSmoking(PlanAction? goal) async {
    assert(goal == null || goal.isSmoking);
    final usual = (await load()).plan?.smoked ?? 0;
    await _add('plan', {
      'goal': goal?.name,
      if (goal != null) 'from': max(1, usual.round()),
    });
  }

  /// Adds or drops [PlanAction.mask] or [PlanAction.purifier].
  Future<void> planAlso(PlanAction action, bool chosen) =>
      _add('plan', {action.name: chosen});

  /// Fills the days since the app was last open.
  Future<void> answerCatchUp(double perDay) async {
    final today = dayOf(_clock());
    final last = int.parse(await _meta('lastOpen') ?? '$today');
    await _add('catchUp', {
      'from': last + 1,
      'to': today - 1,
      'perDay': perDay,
    });
    await _setMeta('lastOpen', '$today');
  }

  Future<void> startNewLung(String name) async {
    final profile = (await _rows()).lastWhere((r) => r.kind == 'profile');
    final age = (jsonDecode(profile.payload) as Map)['age'] as num;
    final years =
        (_clock().millisecondsSinceEpoch - profile.at) /
        Duration.millisecondsPerDay /
        365.25;
    await _add('born', {
      'name': name,
      'startAge': age + years,
      'model': currentModelVersion,
    });
    // Time spent without a lung is not an absence.
    await _setMeta('lastOpen', '${dayOf(_clock())}');
  }

  Future<void> updatePrefs({
    AqiScale? aqiScale,
    bool autoAqiScale = false,
    bool? eveningCheck,
    CharacterLook? look,
    Backdrop? backdrop,
  }) => _add('prefs', {
    if (aqiScale != null || autoAqiScale) 'aqiScale': aqiScale?.name,
    'eveningCheck': ?eveningCheck,
    'look': ?look?.name,
    'backdrop': ?backdrop?.name,
  });

  Future<void> setPlace(Place place) => _add('place', place.toJson());

  /// Downloads whatever air data the living lung is missing. Returns false if
  /// any of it could not be fetched; the next call tries again.
  Future<bool> refreshAir() async {
    final now = _clock();
    final rows = await _rows();
    final bornAt = rows.where((r) => r.kind == 'born').lastOrNull?.at;
    if (bornAt == null) return true;
    final today = dayOf(now);
    final birthDay = dayOf(DateTime.fromMillisecondsSinceEpoch(bornAt));
    final first = max(birthDay, today - _backfillDays);
    final needed = _hoursByCell(rows, first, today);

    var complete = true;
    for (final MapEntry(key: cell, value: hours) in needed.entries) {
      final fetchedAt = int.tryParse(await _meta('air:$cell') ?? '') ?? 0;
      if (now.millisecondsSinceEpoch - fetchedAt < _airMaxAge.inMilliseconds) {
        continue;
      }
      final known = (await _airHours(cell)).keys.toSet();
      final missing = hours.where((h) => !known.contains(h));
      final isCurrent = hours.last == _hourOf(dayStart(today + 1)) - 1;
      if (missing.isEmpty && !isCurrent) continue;
      // Refetch yesterday too, because it was partly a forecast last time.
      final from = [
        if (missing.isNotEmpty) missing.first ~/ 24,
        if (isCurrent) hours.last ~/ 24 - 2,
      ].reduce(min);
      try {
        final data = await _air.hourly(
          cell,
          fromDay: from,
          toDay: hours.last ~/ 24,
        );
        await _db.batch(
          (b) => b.insertAllOnConflictUpdate(_db.airHours, [
            for (final e in data.entries)
              AirHourRow(cell: cell, hour: e.key, pm25: e.value),
          ]),
        );
        await _setMeta('air:$cell', '${now.millisecondsSinceEpoch}');
      } on Exception {
        complete = false;
      }
    }
    return complete;
  }

  /// Sends new records and fetches ones made elsewhere. Returns false when the
  /// backend cannot be reached; nothing is lost.
  Future<bool> sync(RecordCloud cloud) async {
    try {
      final unsent = await (_db.select(
        _db.records,
      )..where((r) => r.synced.equals(false))).get();
      if (unsent.isNotEmpty) {
        await cloud.push(unsent);
        await (_db.update(_db.records)
              ..where((r) => r.id.isIn([for (final r in unsent) r.id])))
            .write(const RecordsCompanion(synced: Value(true)));
      }
      final remote = await cloud.pull();
      await _db.batch(
        (b) => b.insertAll(_db.records, [
          for (final r in remote) r.copyWith(synced: true),
        ], mode: InsertMode.insertOrIgnore),
      );
      return true;
    } on Exception {
      return false;
    }
  }

  static int _hourOf(DateTime t) =>
      t.millisecondsSinceEpoch ~/ Duration.millisecondsPerHour;

  /// Which hours the user spent in each grid cell. A place holds until the
  /// next one; the first also covers the time before it.
  Map<String, List<int>> _hoursByCell(List<RecordRow> rows, int from, int to) {
    final places = [
      for (final r in rows)
        if (r.kind == 'place')
          (
            hour: r.at ~/ Duration.millisecondsPerHour,
            cell: Place.fromJson(
              jsonDecode(r.payload) as Map<String, dynamic>,
            ).cell,
          ),
    ];
    final result = <String, List<int>>{};
    if (places.isEmpty) return result;
    var i = 0;
    final end = _hourOf(dayStart(to + 1));
    for (var h = _hourOf(dayStart(from)); h < end; h++) {
      while (i + 1 < places.length && places[i + 1].hour <= h) {
        i++;
      }
      (result[places[i].cell] ??= []).add(h);
    }
    return result;
  }

  Future<Map<int, double>> _airHours(String cell) async {
    final rows = await (_db.select(
      _db.airHours,
    )..where((a) => a.cell.equals(cell))).get();
    return {for (final r in rows) r.hour: r.pm25};
  }

  Future<Map<int, double>> _pm25ByDay(
    List<RecordRow> rows,
    int from,
    int to,
  ) async {
    final hours = _hoursByCell(rows, from, to);
    final known = <int, double>{};
    for (final e in hours.entries) {
      final air = await _airHours(e.key);
      for (final h in e.value) {
        if (air[h] case final pm?) known[h] = pm;
      }
    }
    final result = <int, double>{};
    for (var day = from; day <= to; day++) {
      final end = _hourOf(dayStart(day + 1));
      var sum = 0.0, count = 0;
      for (var h = _hourOf(dayStart(day)); h < end; h++) {
        if (known[h] case final pm?) {
          sum += pm;
          count++;
        }
      }
      if (count >= _minHours) result[day] = sum / count;
    }
    return result;
  }

  Future<String?> _meta(String key) async => (await (_db.select(
    _db.meta,
  )..where((m) => m.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _setMeta(String key, String value) => _db
      .into(_db.meta)
      .insertOnConflictUpdate(MetaRow(key: key, value: value));

  /// All records, oldest first. rowid keeps records from the same millisecond
  /// in the order they were written.
  Future<List<RecordRow>> _rows() =>
      (_db.select(_db.records)..orderBy([
            (r) => OrderingTerm.asc(r.at),
            (r) => OrderingTerm.asc(const CustomExpression<int>('rowid')),
          ]))
          .get();

  Future<AppSnapshot> load() async {
    final now = _clock();
    final rows = await _rows();

    Place? place;
    var habits = const Habits();
    RecordRow? born;
    final births = <String, RecordRow>{};
    final memorials = <Memorial>[];
    final dead = <String>{};
    AqiScale? pickedScale;
    var eveningCheck = true;
    var look = CharacterLook.mochi;
    var backdrop = Backdrop.sky;
    var choices = const PlanChoices();
    final events = <LungEvent>[];
    for (final r in rows) {
      final at = DateTime.fromMillisecondsSinceEpoch(r.at);
      final p = jsonDecode(r.payload) as Map<String, dynamic>;
      double? number(String key) => (p[key] as num?)?.toDouble();
      switch (r.kind) {
        case 'born':
          born = r;
          births[r.id] = r;
        case 'died':
          final birth = births[p['lungId']]!;
          dead.add(birth.id);
          memorials.insert(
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
          events.add(
            CatchUp(
              at,
              r.day,
              from: p['from'] as int,
              to: p['to'] as int,
              perDay: number('perDay')!,
            ),
          );
        case 'place':
          place = Place.fromJson(p);
        case 'habits':
          final h = HabitsChanged(
            at,
            r.day,
            baseline: number('baseline'),
            hoursOutside: number('hoursOutside'),
            purifier: p['purifier'] as bool?,
          );
          events.add(h);
          habits = Habits(
            baseline: h.baseline ?? habits.baseline,
            hoursOutside: h.hoursOutside ?? habits.hoursOutside,
            purifier: h.purifier ?? habits.purifier,
          );
        case 'prefs':
          if (p.containsKey('aqiScale')) {
            final name = p['aqiScale'] as String?;
            pickedScale = name == null ? null : AqiScale.values.byName(name);
          }
          eveningCheck = p['eveningCheck'] as bool? ?? eveningCheck;
          // A newer version, backed up from another phone, may know more looks.
          look = CharacterLook.values.asNameMap()[p['look']] ?? look;
          backdrop = Backdrop.values.asNameMap()[p['backdrop']] ?? backdrop;
        case 'plan':
          final newGoal = p.containsKey('goal');
          final goal = p['goal'] as String?;
          choices = PlanChoices(
            goal: !newGoal
                ? choices.goal
                : goal == null
                ? null
                : PlanAction.values.byName(goal),
            startDay: newGoal ? r.day : choices.startDay,
            from: p['from'] as int? ?? choices.from,
            also: {
              for (final a in [PlanAction.mask, PlanAction.purifier])
                if (p[a.name] as bool? ?? choices.also.contains(a)) a,
            },
          );
        case 'smoke':
          events.add(Smoked(at, r.day));
        case 'total':
          events.add(SmokeTotal(at, r.day, p['count'] as int?));
        case 'n95':
          events.add(N95Worn(at, r.day, p['worn'] as bool));
      }
    }
    if (born == null) return const AppSnapshot(phase: AppPhase.onboarding);

    if (dead.contains(born.id)) {
      return AppSnapshot(
        phase: AppPhase.dead,
        place: place,
        habits: habits,
        memorials: memorials,
      );
    }

    final p = jsonDecode(born.payload) as Map<String, dynamic>;
    final bornAt = DateTime.fromMillisecondsSinceEpoch(born.at);
    final startAge = (p['startAge'] as num).toDouble();
    final days = resolveDays(
      bornAt: bornAt,
      now: now,
      events: events,
      pm25ByDay: await _pm25ByDay(rows, dayOf(bornAt), dayOf(now)),
    );
    final states = simulate(
      lungId: born.id,
      startAge: startAge,
      days: [for (final d in days) d.input],
      modelVersion: p['model'] as int,
    );

    final today = dayOf(now);
    final lastOpen = int.tryParse(await _meta('lastOpen') ?? '') ?? today;
    final wasAway = habits.smokes && today - lastOpen >= _absenceDays;
    if (!wasAway) {
      await _setMeta('lastOpen', '$today');
      if (_isFinalDeath(days, states, today)) {
        final lived = days.take(states.length);
        await _add('died', {
          'lungId': born.id,
          'cause': states.last.death!.name,
          'age': states.last.lungAge,
          'day': lived.last.day,
          'averageDose':
              lived.fold(0.0, (sum, d) => sum + d.dose) / lived.length,
        }, id: 'died-${born.id}');
        return load();
      }
    }

    final answered = days.last.logged != null;
    final lung = Lung(
      id: born.id,
      name: p['name'] as String,
      startAge: startAge,
      bornAt: bornAt,
      days: days,
      states: states,
    );
    return AppSnapshot(
      phase: wasAway ? AppPhase.catchUp : AppPhase.alive,
      aqiScale: pickedScale ?? AqiScale.forCountry(place?.country),
      aqiScaleIsAuto: pickedScale == null,
      eveningCheck: eveningCheck,
      look: look,
      backdrop: backdrop,
      reminders: [
        if (habits.smokes && eveningCheck)
          for (var i = answered ? 1 : 0; i < 7; i++)
            if (DateTime(now.year, now.month, now.day + i, 20) case final at
                when at.isAfter(now))
              at,
      ],
      place: place,
      habits: habits,
      memorials: memorials,
      askSmokeFree: habits.smokes && now.hour >= 18 && !answered,
      lung: lung,
      plan: makePlan(
        lung: lung,
        habits: habits,
        choices: choices,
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
