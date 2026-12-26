import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

void main() {
  late FakeAir air;
  late AppDatabase db;
  late DateTime now;
  late AppStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1);
    air = FakeAir()..levels = {delhi.cell: 0};
    store = AppStore(db: db, clock: () => now, air: air);
  });
  tearDown(() => db.close());

  Future<void> born({double baseline = 10}) => store.completeOnboarding(
    lungName: 'Puff',
    age: 30,
    baseline: baseline,
    place: delhi,
  );

  /// Enters the total of each March day from [first] on, late in the evening,
  /// or nothing where it is null. Ends in the morning after the last one.
  Future<void> days(int first, List<int?> totals) async {
    for (final (i, total) in totals.indexed) {
      now = DateTime(2026, 3, first + i, 22);
      await store.refreshAir();
      if (total != null) await store.setTodayTotal(total);
      await store.load(); // The app was open.
    }
    now = DateTime(2026, 3, first + totals.length, 8);
    await store.refreshAir();
  }

  List<int?> clean(int count) => List.filled(count, 0);

  /// What a milestone is and the March day it was reached on, oldest first.
  Future<List<(MilestoneKind, int, int)>> reached([MilestoneKind? kind]) async {
    final all = (await store.load()).milestones.reversed;
    return [
      for (final m in all)
        if (kind == null || m.kind == kind)
          (m.kind, m.amount, m.day - dayOf(DateTime(2026, 2, 28))),
    ];
  }

  const inARow = MilestoneKind.inARow, smokeFree = MilestoneKind.smokeFree;
  const wonBack = MilestoneKind.wonBack;

  group('smoke-free days', () {
    test('count once the day is over', () async {
      await born();
      now = DateTime(2026, 3, 1, 20);
      await store.confirmSmokeFree();
      expect(await reached(), isEmpty);
      now = DateTime(2026, 3, 2);
      expect(await reached(), [(smokeFree, 1, 1)]);
    });

    test('reach milestones in all, and in a row', () async {
      await born();
      // A slip on the 6th. The total goes on, and the row starts again.
      await days(1, [...clean(5), 2, ...clean(9)]);
      expect(await reached(inARow), [(inARow, 3, 3), (inARow, 7, 13)]);
      expect(await reached(smokeFree), [
        (smokeFree, 1, 1),
        (smokeFree, 7, 8),
        (smokeFree, 14, 15),
      ]);
    });

    test('without a slip, are told once and not twice', () async {
      await born();
      await days(1, clean(7));
      expect(await reached(inARow), [(inARow, 3, 3), (inARow, 7, 7)]);
      expect(await reached(smokeFree), [(smokeFree, 1, 1)]);
    });

    test('do not come from days without a log', () async {
      await born();
      await days(1, List.filled(8, null));
      expect(await reached(), isEmpty);
    });

    test('do not come from an evening without an answer after many', () async {
      await born();
      await days(1, [...clean(9), null, null]);
      final found = (await store.load()).smokeFreeDays!;
      expect((found.inAll, found.inARow), (9, 0));
    });

    test('are not news to someone who never smoked', () async {
      await born(baseline: 0);
      await days(1, List.filled(8, null));
      expect(await reached(), isEmpty);
      expect((await store.load()).smokeFreeDays, isNull);
    });

    test('go on by themselves for someone who has stopped', () async {
      await born();
      await days(1, clean(2));
      await store.updateHabits(baseline: 0);
      await days(3, [null, null]);
      expect(await reached(inARow), [(inARow, 3, 3)]);
    });

    test('of a time away count as they were answered', () async {
      await born();
      await days(1, clean(1));
      await store.load();
      now = DateTime(2026, 3, 12, 9);
      expect((await store.load()).phase, AppPhase.catchUp);
      expect((await store.load()).milestones, hasLength(1));
      await store.answerCatchUp(0);
      // The app was open on the 2nd and nothing was logged, so the time away
      // starts on the 3rd.
      expect(await reached(inARow), [(inARow, 3, 5), (inARow, 7, 9)]);
    });

    test('come at wider steps as time goes on', () async {
      await born();
      await days(1, clean(1));
      await store.updateHabits(baseline: 0);
      now = DateTime(2028, 3, 10, 9);
      expect((await reached(inARow)).map((m) => m.$2), [
        ...[3, 7, 14, 30, 60, 90, 180, 365, 730],
      ]);
    });

    test('are kept when the lung dies', () async {
      air.levels = {delhi.cell: 0};
      await born(baseline: 60);
      await days(1, clean(2));
      now = DateTime(2026, 5, 29, 9);
      await store.answerCatchUp(60);
      await store.refreshAir();
      expect((await store.load()).phase, AppPhase.dead);
      await store.startNewLung('Second Wind');
      await store.confirmSmokeFree();
      now = DateTime(2026, 5, 30, 9);
      final s = await store.load();
      expect(s.smokeFreeDays!.inAll, 3);
      expect(s.milestones.map((m) => m.amount), [3, 1]);
    });
  });

  group('years won back', () {
    test('are told as whole steps, after a full week', () async {
      await born();
      // At 10 a day it is 6.1 years. A week later, only the first day of the
      // last seven still counts, which makes 1.0.
      await days(1, [10, ...clean(5)]);
      expect(await reached(wonBack), isEmpty);
      await days(7, clean(1));
      expect(await reached(wonBack), [(wonBack, 5, 7)]);
    });

    test('come from smoking less, too', () async {
      await born();
      await days(1, [10, ...List.filled(7, 8)]);
      expect(await reached(), [(wonBack, 1, 8)]);
    });

    test('come from cleaner air for someone who does not smoke', () async {
      air.levels = {delhi.cell: 110}; // 5 cigarettes a day, 3.2 years.
      await born(baseline: 0);
      await days(1, clean(1));
      await store.updateHabits(purifier: true); // Then 3.1 a day.
      await days(2, clean(8));
      // The first full week has 3.3 a day, which makes 2.2 years.
      expect(await reached(), [(wonBack, 1, 7)]);
    });

    test('go up in larger steps', () async {
      await born(baseline: 40); // 17.9 years.
      await days(1, clean(9));
      expect(await reached(wonBack), [(wonBack, 15, 7)]);
    });

    test('do not come from a first day that was worse than usual', () async {
      await born();
      await days(1, [20, ...List.filled(9, 10)]);
      expect(await reached(), isEmpty);
    });

    test('do not come from a first day with worse air than usual', () async {
      final birthDay = dayOf(DateTime(2026, 3));
      air
        ..levels = {delhi.cell: 44}
        ..shape = (hour) => hour ~/ 24 <= birthDay ? 5 : 1;
      await born(baseline: 0);
      await days(1, clean(10));
      expect(await reached(), isEmpty);
    });

    test('are only told from a forecast when they are clear', () async {
      // Cutting down to 8 brings 1.1 years: too close for a forecast.
      await born();
      await days(1, [10, ...List.filled(6, 8)]);
      now = DateTime(2026, 3, 8, 7);
      await store.refreshAir(); // Most of the 8th is still a forecast.
      now = DateTime(2026, 3, 8, 22);
      await store.setTodayTotal(8);
      final notices = (await store.load()).notices;
      expect(notices.map((n) => n.type).toSet(), {NoticeType.eveningCheck});
      now = DateTime(2026, 3, 9, 8);
      expect(await reached(), isEmpty);
      await store.refreshAir();
      expect(await reached(), [(wonBack, 1, 8)]);
    });

    test('are kept when it gets worse, and not told again', () async {
      await born();
      await days(1, [10, ...List.filled(8, 8), ...List.filled(8, 10)]);
      await days(18, List.filled(8, 8));
      expect(await reached(), [(wonBack, 1, 8)]);
    });

    test('wait until the air of that week is known', () async {
      await born();
      air.offline = true;
      await days(1, [10, ...List.filled(8, 8)]);
      expect(await reached(), isEmpty);
      air.offline = false;
      await store.refreshAir();
      expect(await reached(), [(wonBack, 1, 8)]);
    });
  });

  group('news on the home screen', () {
    Future<List<(MilestoneKind, int)>> news() async => [
      for (final m in (await store.load()).news) (m.kind, m.amount),
    ];

    test('is there until it is closed', () async {
      await born();
      await days(1, clean(3));
      expect(await news(), [(inARow, 3)]);
      expect(await news(), [(inARow, 3)]);
      await store.closeNews();
      expect(await news(), isEmpty);
      expect(await reached(), hasLength(2));
    });

    test('tells everything that was reached on the same day', () async {
      await born();
      now = DateTime(2026, 3, 1, 9); // Born in the morning of a usual day.
      await days(1, [10, ...clean(7)]);
      expect(await news(), [(inARow, 7)]);
      await store.closeNews();
      await days(9, [4, ...clean(7)]);
      expect(await news(), [(smokeFree, 14)]);
    });

    test('is not there on a day with a cigarette', () async {
      await born();
      await days(1, clean(3));
      await store.logCigarette();
      expect(await news(), isEmpty);
      now = DateTime(2026, 3, 5, 8);
      expect(await news(), [(inARow, 3)]);
    });

    test('does not bring up the years of a lung that has died', () async {
      await born(baseline: 60);
      await days(1, [60, ...clean(7)]);
      expect(await news(), contains((inARow, 7)));
      now = DateTime(2026, 5, 29, 9);
      await store.answerCatchUp(60);
      await store.refreshAir();
      expect((await store.load()).phase, AppPhase.dead);
      await store.startNewLung('Second Wind');
      expect(await news(), isEmpty);
      final s = await store.load();
      expect(s.milestones.map((m) => m.lungName).toSet(), {'Puff'});
    });

    test('is not about long ago', () async {
      await born();
      await days(1, [...clean(3), ...List.filled(14, 10)]);
      expect(await news(), isEmpty);
    });
  });

  group('notifications', () {
    /// When each milestone notification is planned, and what it tells.
    Future<List<(DateTime, List<int>)>> planned() async => [
      for (final n in (await store.load()).notices)
        if (n.type == NoticeType.milestone)
          (n.at, [for (final m in n.milestones) m.amount]),
    ];

    /// The third smoke-free day, just answered. Compares lists by content.
    Future<void> thirdEvening() async {
      await born();
      await days(1, clean(2));
      now = DateTime(2026, 3, 3, 20, 30);
    }

    Future<void> expectPlanned(List<DateTime> times) async =>
        expect([for (final (at, _) in await planned()) at], times);

    final morning = DateTime(2026, 3, 4, 9);

    test('come the morning after, once the evening is answered', () async {
      await thirdEvening();
      await expectPlanned([]);
      await store.confirmSmokeFree();
      await expectPlanned([morning]);
      expect((await planned()).single.$2, [3]);
    });

    test('are not needed once the app itself has told it', () async {
      await thirdEvening();
      await store.confirmSmokeFree();
      now = DateTime(2026, 3, 4, 7);
      expect((await store.load()).news, hasLength(1));
      await expectPlanned([]);
    });

    test('come by themselves for someone who has stopped', () async {
      await born();
      await days(1, clean(1));
      await store.updateHabits(baseline: 0);
      expect(await planned(), hasLength(2));
      await expectPlanned([morning, DateTime(2026, 3, 8, 9)]);
      now = DateTime(2026, 3, 7, 21);
      await store.logCigarette();
      // The row is over. The seventh day in all comes one day later.
      await expectPlanned([DateTime(2026, 3, 9, 9)]);
      expect((await planned()).single.$2, [7]);
    });

    test('do not ask how a lung is that is about to die', () async {
      air.levels = {delhi.cell: 0};
      await born(baseline: 60);
      final lung = (await store.load()).lung!;
      expect(lung.name, 'Puff');
      // Lives on 60 a day until it dies, one clean day in between.
      for (var day = 2; day < 90; day++) {
        now = DateTime(2026, 3, day, 21);
        await store.setTodayTotal(60);
        await store.refreshAir();
        final s = await store.load();
        if (s.phase == AppPhase.dead) return;
        if (s.lung!.state.death != null) {
          await store.confirmSmokeFree();
          final still = (await store.load()).lung!.state.death != null;
          if (still) await expectPlanned([]);
        }
      }
      fail('It never died.');
    });

    test('are taken back when a cigarette is logged after all', () async {
      await thirdEvening();
      await store.confirmSmokeFree();
      now = DateTime(2026, 3, 3, 23);
      await store.logCigarette();
      await expectPlanned([]);
    });

    test('do not follow a cigarette in the morning', () async {
      await thirdEvening();
      await store.confirmSmokeFree();
      now = DateTime(2026, 3, 4, 7);
      await store.logCigarette();
      await expectPlanned([]);
    });

    test('have a switch of their own, and the news stays', () async {
      await thirdEvening();
      await store.confirmSmokeFree();
      await store.updatePrefs(notices: {NoticeType.milestone: false});
      final s = await store.load();
      expect(s.switchedOff, {NoticeType.milestone});
      expect(s.notices.map((n) => n.type).toSet(), {NoticeType.eveningCheck});
      await store.updatePrefs(
        notices: {NoticeType.milestone: true, NoticeType.eveningCheck: false},
      );
      expect((await store.load()).notices.map((n) => n.type), [
        NoticeType.milestone,
      ]);
      await store.updatePrefs(notices: {NoticeType.milestone: false});
      now = DateTime(2026, 3, 4, 8);
      expect((await store.load()).news, hasLength(1));
    });

    test('are never more than 2 a day, and the important ones win', () {
      final early = DateTime(2026, 3, 4, 7);
      DateTime at(int hour, [int day = 4]) => DateTime(2026, 3, day, hour);
      Notice notice(NoticeType type, DateTime at) =>
          Notice(type, at, lungName: 'Puff');
      expect(
        [
          for (final n in withinDailyLimit([
            notice(NoticeType.milestone, at(9)),
            notice(NoticeType.milestone, at(12)),
            notice(NoticeType.eveningCheck, at(20)),
            notice(NoticeType.milestone, at(9, 5)),
          ], now: early))
            n.at,
        ],
        [at(9), at(20), at(9, 5)],
      );
    });
  });

  test('are in the same order on every phone', () {
    Milestone years(int amount, {int day = 7}) => Milestone(
      kind: wonBack,
      amount: amount,
      day: day,
      lungId: 'a',
      lungName: 'Puff',
    );
    // Air that came late can add years to a day that has some already.
    final some = [years(2), years(5), years(1, day: 6)];
    for (final all in [some, some.reversed.toList()]) {
      expect([for (final m in latestFirst(all)) m.amount], [5, 2, 1]);
    }
  });

  test('the count of smoke-free days never falls back to nothing', () async {
    await born();
    await days(1, clean(11));
    var s = (await store.load()).smokeFreeDays!;
    expect((s.inAll, s.thisMonth, s.inARow), (11, 11, 11));
    await store.logCigarette();
    s = (await store.load()).smokeFreeDays!;
    expect((s.inAll, s.thisMonth, s.inARow), (11, 11, 0));
    now = DateTime(2026, 4, 1, 9);
    await store.answerCatchUp(5);
    s = (await store.load()).smokeFreeDays!;
    expect((s.inAll, s.thisMonth, s.inARow), (11, 0, 0));
  });
}
