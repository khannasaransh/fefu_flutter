import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/ui/words.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late FakeAir air;
  late AppStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1, 9, 5);
    air = FakeAir();
    store = AppStore(db: db, clock: () => now, air: air);
  });
  tearDown(() => db.close());

  Future<void> born({double baseline = 10}) => store.completeOnboarding(
    lungName: 'Puff',
    age: 30,
    baseline: baseline,
    place: delhi,
  );

  Future<HomeWidgetWords> words({bool clock24 = true}) async =>
      homeWidgetWords(await store.load(), clock24: clock24)!;

  test('has today’s dose, as Home shows it, and when that was', () async {
    await born();
    await store.refreshAir();
    await store.logCigarette();
    await store.logCigarette();
    now = DateTime(2026, 3, 1, 14, 20);
    await store.refreshAir();
    final w = await words();
    expect(w.now.title, 'Puff today');
    // 2 smoked, and 1 more from the air of a whole day at 22 µg/m³. By now,
    // 0.6 of that.
    expect(w.now.text, '≈ 2.6 cigarettes');
    expect(w.now.oneRow, '≈ 2.6 cigarettes');
    expect(w.now.note, 'Updated 14:20');
    expect((await words(clock24: false)).now.note, 'Updated 2:20 PM');
  });

  test('writes midnight and noon as clocks do', () async {
    await born();
    await store.refreshAir();
    now = DateTime(2026, 3, 2, 0, 5);
    expect((await words()).now.note, endsWith('Updated 0:05'));
    expect(
      (await words(clock24: false)).now.note,
      endsWith('Updated 12:05 AM'),
    );
    now = DateTime(2026, 3, 2, 12, 5);
    expect(
      (await words(clock24: false)).now.note,
      endsWith('Updated 12:05 PM'),
    );
  });

  test('says when there is no air data, or only an older value', () async {
    air.offline = true;
    await born();
    await store.refreshAir();
    await store.logCigarette();
    var w = await words();
    expect(w.now.text, '≈ 1 cigarette');
    expect(w.now.note, 'No air data yet · Updated 9:05');

    air.offline = false;
    await store.refreshAir();
    expect((await words()).now.note, 'Updated 9:05');
    air.offline = true;
    now = DateTime(2026, 3, 3, 9, 5);
    w = await words();
    expect(w.now.note, 'Latest known air · Updated 9:05');
  });

  test('says from when the air is, if it could not be updated', () async {
    await born();
    await store.refreshAir();
    air.offline = true;
    now = DateTime(2026, 3, 1, 12);
    await store.refreshAir();
    expect((await words()).now.note, 'Updated 12:00');
    now = DateTime(2026, 3, 1, 21);
    await store.refreshAir();
    await store.logCigarette();
    expect((await words()).now.note, 'Air from 9:05 · Updated 21:00');
    air.offline = false;
    await store.refreshAir();
    expect((await words()).now.note, 'Updated 21:00');
  });

  test('says from when the air is after a move without a connection', () async {
    await born();
    await store.refreshAir();
    air.offline = true;
    // So late that the first place counts for the whole day.
    now = DateTime(2026, 3, 1, 21);
    await store.setPlace(goa);
    await store.refreshAir();
    expect((await words()).now.note, 'Air from 9:05 · Updated 21:00');
  });

  test('never calls the air of an earlier day today’s', () async {
    await born();
    now = DateTime(2026, 3, 1, 23);
    await store.refreshAir();
    air.offline = true;
    // As if that download had already forecast the whole next day.
    final hour = DateTime(2026, 3, 2).millisecondsSinceEpoch ~/ 3600000;
    await db.batch(
      (b) => b.insertAllOnConflictUpdate(db.airHours, [
        for (var h = hour; h < hour + 24; h++)
          AirHourRow(cell: delhi.cell, hour: h, pm25: 22),
      ]),
    );
    now = DateTime(2026, 3, 2, 21);
    await store.refreshAir();
    expect((await words()).now.note, 'Latest known air · Updated 21:00');
  });

  test('has no dose any more once the day is over', () async {
    await born();
    await store.refreshAir();
    final w = await words();
    expect(w.after!.day, dayOf(DateTime(2026, 3, 1)));
    expect(w.after!.page.title, 'A new day');
    expect(w.after!.page.text, 'How is Puff today?');
    expect(w.after!.page.note, 'Updated 1 Mar, 9:05');
  });

  test('describes the lung for people who cannot see it', () async {
    await born(baseline: 0);
    final w = await words();
    expect(w.now.picture, 'Puff: content, health 100 of 100');
    expect(w.after!.page.picture, 'Puff on 1 Mar');
  });

  test('says it in words when the lung is critical', () async {
    await born(baseline: 60);
    air.levels = {delhi.cell: 100};
    for (
      var day = 1;
      !(await store.load()).lung!.state.isCritical && day < 90;
      day++
    ) {
      now = DateTime(2026, 3, day, 22);
      await store.refreshAir();
    }
    final w = await words();
    expect(w.now.title, 'Puff is critical');
    expect(w.now.text, startsWith('≈ '));
    // One row has no title, and no room for a long name.
    expect(w.now.oneRow, 'Lung is critical\n${w.now.text}');
    // By tomorrow that may have changed.
    expect(w.after!.page.title, 'A new day');
  });

  test('only tells of a death, without a lung or a dose', () async {
    await born(baseline: 60);
    air.levels = {delhi.cell: 400};
    for (
      var day = 1;
      (await store.load()).phase != AppPhase.dead && day < 200;
      day++
    ) {
      now = DateTime(2026, 3, day, 22);
      await store.refreshAir();
    }
    final w = await words();
    expect(w.now.title, 'FeFu');
    expect(w.now.text, 'Puff has died');
    expect(w.now.note, 'Open to see its life');
    expect(w.now.picture, isNull);
    expect(w.after, isNull);
  });

  test('a paused lung looks calm, and the dose is the user’s', () async {
    store = AppStore(db: db, clock: () => now, air: air, sells: true);
    await born(baseline: 60);
    now = now.add(const Duration(days: 9));
    await store.answerCatchUp(60);
    final app = await store.load();
    expect(app.isPaused, isTrue);
    final w = homeWidgetWords(app, clock24: true)!;
    expect(w.now.title, 'Puff is paused');
    expect(w.now.text, startsWith('≈ '));
    expect(w.now.picture, startsWith('Puff: paused, health '));
  });

  test('without a lung it still tells of the day', () async {
    await born();
    await letDie(
      db,
      (await store.load()).lung!,
      DeathCause.crisis,
      at: now,
      daysAgo: 0,
    );
    await store.waitWithNewLung();
    await store.logCigarette();
    final w = await words();
    expect(w.now.title, 'FeFu today');
    expect(w.now.text, startsWith('≈ '));
    expect(w.now.picture, isNull);
    expect(w.after!.page.text, 'How is the air today?');
  });

  test('has nothing to say before a lung or after days away', () async {
    expect(homeWidgetWords(await store.load(), clock24: true), isNull);
    await born();
    await store.load();
    now = DateTime(2026, 3, 9, 9);
    final away = await store.load();
    expect(away.phase, AppPhase.catchUp);
    expect(homeWidgetWords(away, clock24: true), isNull);
  });
}
