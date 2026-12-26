import 'dart:convert';

import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/ui/my_data.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

/// Reads a CSV file the way a spreadsheet does.
List<List<String>> parse(String csv) {
  final rows = <List<String>>[[]];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < csv.length; i++) {
    final c = csv[i];
    if (quoted) {
      if (c == '"' && i + 1 < csv.length && csv[i + 1] == '"') {
        cell.write(c);
        i++;
      } else if (c == '"') {
        quoted = false;
      } else {
        cell.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',' || c == '\n') {
      rows.last.add('$cell');
      cell.clear();
      if (c == '\n') rows.add([]);
    } else if (c != '\r') {
      cell.write(c);
    }
  }
  expect(rows.removeLast(), isEmpty, reason: 'ends with a whole line');
  return rows;
}

void main() {
  late AppDatabase db;
  late DateTime now;
  late AppStore store;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1, 9, 5);
    store = AppStore(db: db, clock: () => now, air: FakeAir());
    await store.completeOnboarding(
      lungName: 'Puff',
      age: 30,
      baseline: 5,
      place: delhi,
    );
  });
  tearDown(() => db.close());

  Future<List<List<String>>> exported() async {
    final file = myDataFile(await store.records(), account: 'abc', now: now);
    // Without this mark Excel shows “µ” and “’” as nonsense.
    expect(file.bytes.take(3), [0xEF, 0xBB, 0xBF]);
    return parse(utf8.decode(file.bytes));
  }

  test(
    'there is a line in plain words for each record, oldest first',
    () async {
      await store.logCigarette();
      expect(
        myDataFile(const [], account: null, now: now).name,
        'fefu-data-2026-03-01.csv',
      );
      final [head, note, account, ...lines] = await exported();
      expect(head.take(4), ['Date', 'Time', 'What', 'Details']);
      expect(note[3], contains('estimates, not medical advice'));
      expect(account[2], 'Hidden account');
      expect(account[3], 'abc');
      expect(
        [for (final l in lines) l.take(4).join(' | ')],
        [
          '2026-03-01 | 9:05 | About you | Age 30',
          '2026-03-01 | 9:05 | Habits | Cigarettes on a typical day: 5',
          '2026-03-01 | 9:05 | Location | Delhi (28.65, 77.23)',
          '2026-03-01 | 9:05 | Settings | Background: automatic',
          '2026-03-01 | 9:05 | New lung | “Puff”, starting at age 30',
          '2026-03-01 | 9:05 | Cigarette | 1 logged',
        ],
      );
    },
  );

  test('every record is there exactly as it is stored', () async {
    await store.setTodayTotal(3);
    final head = (await exported()).first;
    final lines = (await exported()).skip(3).toList();
    final rows = await db.select(db.records).get();
    expect(lines, hasLength(rows.length));
    for (final r in rows) {
      final line = lines.singleWhere(
        (l) => l[head.indexOf('Record id')] == r.id,
      );
      expect(line[head.indexOf('Kind')], r.kind);
      expect(line[head.indexOf('Stored data')], r.payload);
      expect(
        DateTime.parse(line[head.indexOf('Time (UTC)')]).millisecondsSinceEpoch,
        r.at,
      );
    }
  });

  test('everything the user can do has words of its own', () async {
    await store.undoCigarette();
    await store.logCigarette();
    await store.undoCigarette();
    await store.confirmSmokeFree();
    await store.setN95(true);
    await store.setN95(false);
    await store.updateHabits(hoursOutside: 4, purifier: true);
    await store.planSmoking(PlanAction.quit, on: dayOf(DateTime(2026, 3, 8)));
    await store.planSmoking(PlanAction.cutDown);
    await store.aimFor(const FinalGoal(GoalKind.fewer, most: 3));
    await store.aimFor(null);
    await store.planAlso(PlanAction.mask, true);
    await store.postponeStopDay();
    await store.acceptStep(const WeekStep(StepKind.limit, days: 5, target: 4));
    await store.dropStep();
    await store.practiseBreathing(true);
    await store.finishBreathing(BreathingExercise.belly);
    final craving = await store.beginCraving();
    await store.tryHelp(craving, CravingHelp.leave);
    now = now.add(const Duration(minutes: 3));
    await store.stillThere(craving);
    await store.endCraving(craving, CravingEnd.smoked);
    await store.undoCravingSmoke(craving);
    await store.tryHelp(craving, CravingHelp.letPass);
    await store.endCraving(craving, CravingEnd.passed);
    await store.updatePrefs(
      aqiScale: AqiScale.india,
      notices: {NoticeType.milestone: false},
      look: CharacterLook.nova,
      backdrop: Backdrop.coast,
    );
    await store.setPlace(goa.asManual());
    await store.closeNews();
    await store.closeWeek(3);
    await store.setPackPrice(
      const PackPrice(price: 9.5, cigarettes: 20, currency: 'EUR'),
    );
    await store.setPackPrice(null);
    final cigarette = await store.logCigarette();
    await store.setTrigger(cigarette, Trigger.meal);
    await store.setTrigger(cigarette, null);
    await store.setIfThen(Trigger.meal, 'brush my teeth');
    await store.setIfThen(Trigger.meal, null);
    await store.tickWithout(Trigger.meal, true);
    now = DateTime(2026, 3, 5, 10);
    await store.answerCatchUp(2);

    final said = [
      for (final l in (await exported()).skip(3)) '${l[2]}: ${l[3]}',
    ];
    expect(said.skip(5), [
      'Cigarette: 1 logged',
      'Cigarettes that day: Back to none logged',
      'Cigarettes that day: 0, smoke-free',
      'N95: Worn outside that day',
      'N95: Not worn that day',
      'Habits: Hours outside a day: 4. Air purifier at home: yes',
      'Plan: Stop smoking from 8 Mar 2026, coming from 5 a day',
      'Plan: Cut down week by week from 1 Mar 2026, coming from 5 a day',
      'Plan: No smoking goal with a day. Final goal: No more than 3 a day',
      'Plan: No smoking goal with a day. No final goal',
      'Plan: Wear an N95 on bad-air days: yes',
      'Plan: Not ready for a stop day yet',
      'Weekly step: 4 or fewer cigarettes on 5 of 7 days',
      'Weekly step: Stopped',
      'Slow breathing: Added as a habit',
      'Breathing session: Belly breathing, 5 minutes',
      'Craving: Began. Help: walk or take the stairs',
      'Craving: Next help: go somewhere else',
      'Craving: Still there. Next help: breathe slowly',
      'Cigarette: 1 logged',
      'Craving: Smoked',
      'Cigarettes that day: 0, smoke-free',
      'Craving: Smoking taken back',
      'Craving: Next help: let it pass',
      'Craving: It passed',
      'Settings: AQI scale: India. Milestones: off. Look: Nova. '
          'Background: Coast',
      'Location: Goa (15.3, 74.1), picked by hand',
      'Milestones: Closed on the home screen',
      'Weekly summary: Week 3, seen or closed',
      'Price of a pack: €9.50 for 20 cigarettes',
      'Price of a pack: Removed',
      'Cigarette: 1 logged',
      'What set it off: After a meal, for the cigarette of 1 Mar 2026, 9:08',
      'What set it off: Removed, for the cigarette of 1 Mar 2026, 9:08',
      'If-then plan: After a meal: then I brush my teeth',
      'If-then plan: After a meal: removed',
      'Once without a cigarette: After a meal: yes, that day',
      'Days away: 2 Mar 2026 to 4 Mar 2026, 2 cigarettes a day',
    ]);
  });

  test('says what was paid, and never the store’s number for it', () async {
    final server = FakeServer(), cloud = FakeCloud(server);
    final claim = server.pay(LungItem.first, now);
    await store.settlePurchases(cloud, [claim]);
    server.refund(claim);
    now = now.add(const Duration(days: 2));
    await store.settlePurchases(cloud, [claim]);
    await store.waitWithNewLung();
    final lines = await exported();
    expect(
      [for (final l in lines) '${l[2]}: ${l[3]}'],
      containsAllInOrder([
        'Purchase: First lung. Paid on 1 Mar 2026',
        'Purchase: First lung. Paid on 1 Mar 2026. Given back by the store',
        'No new lung for now: ',
      ]),
    );
    expect('$lines', isNot(contains(claim.token)));
  });

  test('says what was given and what was a gift', () async {
    final server = FakeServer();
    FakeCloud phone() => FakeCloud(server, () => now);
    final cloud = phone(), giver = phone();
    await giver.connect();
    final paid = [server.pay(LungItem.gift, now)];
    final gift = (await giver.settlePurchases(paid, [], take: false)).gifts;
    await store.settlePurchases(cloud, [server.pay(LungItem.gift, now)]);
    await store.settlePurchases(cloud, [], code: gift.single.code);
    expect(
      [for (final l in await exported()) '${l[2]}: ${l[3]}'],
      containsAll([
        'A gift from you: Paid on 1 Mar 2026. Code: GAVE-AWAY-0001. '
            'Not used yet',
        'Purchase: A lung as a gift. Used on 1 Mar 2026. '
            'Your own code, which brings it back: 0WNC-0DE0-0000',
      ]),
    );
  });

  test('so do the things that happen to the lung', () async {
    final day = dayOf(DateTime(2026, 3, 2));
    RecordRow row(String id, String kind, Map<String, Object?> payload) =>
        RecordRow(
          id: id,
          kind: kind,
          at: now.millisecondsSinceEpoch,
          day: day,
          payload: jsonEncode(payload),
          synced: true,
        );
    final file = myDataFile(
      [
        row('l1', 'born', {
          'name': '=1+1, "Puff"',
          'startAge': 30.4,
          'model': 1,
        }),
        row('m', 'milestone', {
          'kind': 'inARow',
          'amount': 7,
          'day': day,
          'lungId': 'l1',
        }),
        row('a', 'away', {'from': day, 'to': day + 2}),
        row('d', 'died', {
          'lungId': 'l1',
          'cause': 'crisis',
          'age': 41.6,
          'day': day,
          'averageDose': 9.26,
        }),
        row('old', 'prefs', {
          'look': 'mochi',
          NoticeType.eveningCheck.prefKey: false,
          NoticeType.milestone.prefKey: false,
        }),
        row('x', 'fromTheFuture', {'thing': 'new'}),
      ],
      account: null,
      now: now,
    );
    final lines = parse(utf8.decode(file.bytes)).skip(2).toList();
    expect(
      [for (final l in lines) '${l[2]}: ${l[3]}'],
      [
        'New lung: “=1+1, "Puff"”, starting at age 30',
        'Milestone: 7 smoke-free days in a row, on 2 Mar 2026',
        'Days away: 2 Mar 2026 to 4 Mar 2026',
        'A lung died: “=1+1, "Puff"”, at age 42, on 2 Mar 2026. A crisis, '
            'after heavy exposure and infections. On average ≈ 9.3 cigarettes '
            'a day',
        'Settings: Notifications: all off. Look: FeFu',
        'fromTheFuture: ',
      ],
      reason: 'and without a hidden account there is no line for it',
    );
    expect(lines.last.last, '{"thing":"new"}');
  });

  test('it has all that came with the Google account', () {
    final file = myDataFile(
      const [],
      account: 'abc',
      google: const GoogleAccount(
        email: 'ann@example.com',
        name: 'Ann',
        stored: {'full_name': 'Ann', 'picture': 'https://x/ann.jpg'},
      ),
      now: now,
    );
    final rows = parse(utf8.decode(file.bytes));
    expect(rows.any((r) => r[2] == 'Account' && r[3] == 'abc'), isTrue);
    final google = rows.singleWhere((r) => r[2] == 'Google account');
    expect(google[3], 'Ann, ann@example.com');
    expect(jsonDecode(google[7]), {
      'full_name': 'Ann',
      'picture': 'https://x/ann.jpg',
    });
  });
}
