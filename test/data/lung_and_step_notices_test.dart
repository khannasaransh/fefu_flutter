import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late AppStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1);
    store = AppStore(
      db: db,
      clock: () => now,
      air: FakeAir()..levels = {delhi.cell: 0},
    );
  });
  tearDown(() => db.close());

  /// The infections of a lung follow from its id, so it is always the same one.
  Future<void> born({required double baseline, String id = 'lung-2'}) async {
    await store.completeOnboarding(
      lungName: 'Puff',
      age: 30,
      baseline: baseline,
      place: delhi,
    );
    await (db.update(db.records)..where((r) => r.kind.equals('born'))).write(
      RecordsCompanion(id: Value(id)),
    );
    await store.refreshAir();
  }

  Future<List<DateTime>> planned(NoticeType type) async => [
    for (final n in (await store.load()).notices)
      if (n.type == type) n.at,
  ];

  /// Opens the app on every one of these March evenings.
  Future<void> evenings(int from, int to) async {
    for (var day = from; day <= to; day++) {
      now = DateTime(2026, 3, day, 22);
      await store.load();
    }
  }

  /// Opens the app every evening at 22:00 until this type is planned.
  Future<DateTime> until(NoticeType type) async {
    for (var day = 1; day < 90; day++) {
      now = DateTime(2026, 3, day, 22);
      if (await planned(type) case [final at]) return at;
    }
    fail('Never planned.');
  }

  group('the lung', () {
    bool critical(AppSnapshot s) => s.lung!.state.isCritical;
    int infections(AppSnapshot s) =>
        s.lung!.states.where((d) => d.infectionStarted).length;

    for (final (type, sign) in [
      (NoticeType.critical, (AppSnapshot s) => critical(s) ? 1 : 0),
      (NoticeType.infection, infections),
    ]) {
      test(
        'has its ${type.name} told when the app would first show it',
        () async {
          await born(baseline: 60);
          final at = await until(type);
          final before = sign(await store.load());
          expect(at.isAfter(now), isTrue);
          expect(at.hour, anyOf(9, 18));

          // Nobody opened the app in the meantime.
          now = at.hour == 18
              ? DateTime(at.year, at.month, at.day, 9)
              : DateTime(at.year, at.month, at.day - 1, 18);
          if (now.isAfter(DateTime(2026, 3, 1))) {
            expect(sign(await store.load()), before);
          }
          now = at;
          expect(sign(await store.load()), greaterThan(before));
          // The app shows it now, and needs no notification to say so.
          expect(await planned(type), isNot(contains(at)));
        },
      );

      test('has no ${type.name} told once it is switched off', () async {
        await born(baseline: 60);
        await until(type);
        await store.updatePrefs(notices: {type: false});
        expect(await planned(type), isEmpty);
        await store.updatePrefs(notices: {type: true});
        expect(await planned(type), hasLength(1));
      });
    }

    test('has a warning wait for the morning on a day that is full', () async {
      await born(baseline: 60);
      final at = await until(NoticeType.critical);
      expect(at.hour, 18);
      await evenings(now.day, at.day - 1);
      // Opened that morning, when two others had just arrived.
      final earlier = DateTime(at.year, at.month, at.day, 9);
      now = earlier.add(const Duration(minutes: 1));
      expect(await planned(NoticeType.critical), [at]);
      await store.noticesPlanned([
        for (final type in [NoticeType.milestone, NoticeType.step])
          Notice(type, earlier, lungName: 'Puff'),
      ]);
      expect(await planned(NoticeType.critical), [
        DateTime(at.year, at.month, at.day + 1, 9),
      ]);
    });

    test('is not said to be critical after a change for the better', () async {
      await born(baseline: 60);
      final at = await until(NoticeType.critical);
      await store.updateHabits(baseline: 0);
      await store.confirmSmokeFree();
      expect(await planned(NoticeType.critical), isEmpty);
      now = at;
      expect(critical(await store.load()), isFalse);
    });

    test('is not talked about before a long absence is explained', () async {
      await born(baseline: 60);
      await until(NoticeType.critical);
      now = now.add(const Duration(days: 4));
      final s = await store.load();
      expect(s.phase, AppPhase.catchUp);
      expect(s.notices.map((n) => n.type).toSet(), {NoticeType.eveningCheck});
    });

    test('has an infection wait behind what matters more that day', () async {
      await born(baseline: 60);
      await evenings(1, 9);
      expect(await planned(NoticeType.infection), [DateTime(2026, 3, 10, 18)]);
      // A milestone arrived, and the evening question is still to come.
      now = DateTime(2026, 3, 10, 9, 1);
      await store.noticesPlanned([
        Notice(
          NoticeType.milestone,
          DateTime(2026, 3, 10, 9),
          lungName: 'Puff',
        ),
      ]);
      expect((await planned(NoticeType.eveningCheck)).first.day, 10);
      expect(await planned(NoticeType.infection), [DateTime(2026, 3, 11, 9)]);
    });

    test('has nothing to tell while it is well', () async {
      await born(baseline: 0);
      for (var day = 1; day < 30; day += 5) {
        now = DateTime(2026, 3, day, 22);
        expect(await planned(NoticeType.critical), isEmpty);
        expect(await planned(NoticeType.infection), isEmpty);
      }
    });

    test('has one message when it is critical from an infection', () async {
      await born(baseline: 60);
      await store.updatePrefs(notices: {NoticeType.eveningCheck: false});
      await evenings(1, 11);
      final at = DateTime(2026, 3, 12, 18);
      expect(await planned(NoticeType.critical), [at]);
      expect(await planned(NoticeType.infection), isEmpty);
      // Without that message, the infection has its own.
      await store.updatePrefs(notices: {NoticeType.critical: false});
      expect(await planned(NoticeType.infection), [at]);
    });

    test('has no infection told that it will not survive that day', () async {
      await born(baseline: 60, id: 'lung-31');
      await store.updatePrefs(notices: {NoticeType.eveningCheck: false});
      await evenings(1, 10);
      expect((await store.load()).notices, isEmpty);
      now = DateTime(2026, 3, 11, 18);
      final states = (await store.load()).lung!.states;
      expect(states.last.infectionStarted, isTrue);
      expect(states.last.death, DeathCause.crisis);
    });

    test('is not talked about once it will have died', () async {
      await born(baseline: 60);
      await store.updatePrefs(notices: {NoticeType.eveningCheck: false});
      await evenings(1, 9);
      await store.acceptStep(
        const WeekStep(StepKind.limit, days: 1, target: 60),
      );
      await store.setTodayTotal(60);
      await evenings(10, 13);
      // It dies the next day, and the week of the step ends two days later.
      final s = await store.load();
      expect(s.plan!.week.running!.isMet, isTrue);
      expect(s.notices, isEmpty);
    });
  });

  group('no more than 2 a day', () {
    DateTime at(int hour, [int day = 4]) => DateTime(2026, 3, day, hour);
    Notice notice(NoticeType type, DateTime at) =>
        Notice(type, at, lungName: 'Puff');

    List<NoticeType> kept(
      List<(NoticeType, int)> wanted, {
      int hour = 7,
      List<NoticeType> arrived = const [],
    }) => [
      for (final n in withinDailyLimit(
        [for (final (type, hour) in wanted) notice(type, at(hour))],
        now: at(hour),
        arrivedToday: arrived,
      ))
        n.type,
    ];

    const all = [
      (NoticeType.step, 9),
      (NoticeType.milestone, 9),
      (NoticeType.infection, 9),
      (NoticeType.critical, 18),
      (NoticeType.eveningCheck, 20),
    ];

    test('a critical lung comes first, then the evening question', () {
      expect(kept(all), [NoticeType.critical, NoticeType.eveningCheck]);
      expect(kept(all.take(3).toList()), [
        NoticeType.infection,
        NoticeType.milestone,
      ]);
    });

    test('what has arrived today counts', () {
      const evening = [
        (NoticeType.critical, 18),
        (NoticeType.eveningCheck, 20),
      ];
      expect(kept(evening, hour: 10, arrived: [NoticeType.step]), [
        NoticeType.critical,
      ]);
      expect(
        kept(
          evening,
          hour: 10,
          arrived: [NoticeType.step, NoticeType.milestone],
        ),
        isEmpty,
      );
    });

    test('nothing is told twice on one day', () {
      expect(
        kept(
          [(NoticeType.critical, 18), (NoticeType.eveningCheck, 20)],
          hour: 10,
          arrived: [NoticeType.critical],
        ),
        [NoticeType.eveningCheck],
      );
    });

    test('is remembered through a change of plans', () async {
      await born(baseline: 5);
      now = at(8);
      await store.load();
      await store.noticesPlanned([
        notice(NoticeType.milestone, at(9)),
        notice(NoticeType.step, at(9)),
        notice(NoticeType.eveningCheck, at(20)),
      ]);
      now = at(8, 4).add(const Duration(minutes: 30));
      expect((await planned(NoticeType.eveningCheck)).first, at(20));

      // Both have arrived. Later plans must not make it forget them.
      now = at(10);
      expect((await planned(NoticeType.eveningCheck)).first, at(20, 5));
      await store.noticesPlanned((await store.load()).notices);
      now = at(11);
      await store.noticesPlanned((await store.load()).notices);
      expect((await planned(NoticeType.eveningCheck)).first, at(20, 5));

      // One that was taken back in time never arrived.
      now = at(8, 5);
      await store.noticesPlanned([notice(NoticeType.step, at(9, 5))]);
      await store.noticesPlanned([]);
      now = at(10, 5);
      expect((await planned(NoticeType.eveningCheck)).first, at(20, 5));
    });
  });

  group('the weekly step', () {
    const step = WeekStep(StepKind.limit, days: 5, target: 9);
    final weekOver = DateTime(2026, 3, 8, 9);

    /// Takes the step on March 1 and answers every evening up to [last].
    Future<void> answered(int last, {int smoked = 10}) async {
      for (var day = 1; day <= last; day++) {
        now = DateTime(2026, 3, day, 21);
        if (day == 1) await store.acceptStep(step);
        await store.setTodayTotal(smoked);
        await store.load();
      }
    }

    test('is told on the morning after its week', () async {
      await born(baseline: 10);
      await answered(6);
      expect(await planned(NoticeType.step), [weekOver]);
      now = weekOver;
      final week = (await store.load()).plan!.week;
      expect(week.ended, isNotNull);
      expect(week.next, isNotNull);
      // The app has told it now, and does not ask again.
      expect(await planned(NoticeType.step), isEmpty);
    });

    test('waits while days away could still start the week again', () async {
      await born(baseline: 10);
      await answered(5);
      expect(await planned(NoticeType.step), isEmpty);
    });

    test('is told from far away once it is met', () async {
      await born(baseline: 10);
      await answered(5, smoked: 9);
      expect(await planned(NoticeType.step), isEmpty);
      now = DateTime(2026, 3, 6, 8);
      expect(await planned(NoticeType.step), [weekOver]);
    });

    for (final (change, how) in <(Future<void> Function(AppStore), String)>[
      ((s) => s.dropStep(), 'dropped'),
      ((s) => s.acceptStep(step), 'swapped'),
      ((s) => s.planSmoking(PlanAction.quit), 'replaced by a stop'),
    ]) {
      test('is not told once it is $how', () async {
        await born(baseline: 10);
        await answered(6);
        expect(await planned(NoticeType.step), [weekOver]);
        await change(store);
        expect(await planned(NoticeType.step), isEmpty);
      });
    }

    test('is not told when no other step would help', () async {
      await born(baseline: 0);
      now = DateTime(2026, 3, 1, 9);
      await store.acceptStep(const WeekStep(StepKind.mask, days: 3));
      now = DateTime(2026, 3, 7, 9);
      await store.setN95(true);
      expect(await planned(NoticeType.step), isEmpty);
    });

    test('can be switched off', () async {
      await born(baseline: 10);
      await answered(6);
      await store.updatePrefs(notices: {NoticeType.step: false});
      expect(await planned(NoticeType.step), isEmpty);
    });
  });

  test('someone who once said "not now" is not told about new types', () async {
    await born(baseline: 10);
    // What the version before this one stored.
    await store.updatePrefs(
      notices: {NoticeType.eveningCheck: false, NoticeType.milestone: false},
    );
    expect((await store.load()).switchedOff, NoticeType.values.toSet());
    await store.updatePrefs(notices: {NoticeType.critical: true});
    expect(
      (await store.load()).switchedOff,
      NoticeType.values.toSet()..remove(NoticeType.critical),
    );
  });
}
