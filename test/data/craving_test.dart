import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late AppStore store;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1, 14);
    store = AppStore(db: db, clock: () => now, air: FakeAir());
    await store.completeOnboarding(
      lungName: 'Puff',
      age: 30,
      baseline: 5,
      place: delhi,
    );
  });
  tearDown(() => db.close());

  void later(int minutes) => now = now.add(Duration(minutes: minutes));
  Future<CravingLog> log() async => (await store.load()).cravings;

  /// One from start to end, half an hour after the last one.
  Future<void> craving(CravingHelp help, CravingEnd? end) async {
    later(31);
    final id = await store.beginCraving();
    await store.tryHelp(id, help);
    if (end != null) await store.endCraving(id, end);
  }

  test('starts with something to do', () async {
    final id = await store.beginCraving();
    final it = (await log())[id]!;
    expect(it.startedAt, now);
    expect(it.help, CravingHelp.move);
    expect(it.end, isNull);
  });

  test('goes on after coming back, and is a new one after a while', () async {
    final id = await store.beginCraving();
    await store.tryHelp(id, CravingHelp.breathe);
    later(29);
    expect(await store.beginCraving(), id);
    expect((await log())[id]!.help, CravingHelp.breathe);
    later(1);
    expect(await store.beginCraving(), isNot(id));
  });

  test('goes on for as long as there is a sign of it', () async {
    final id = await store.beginCraving();
    later(25);
    await store.stillThere(id);
    later(25);
    expect(await store.beginCraving(), id);
    expect((await log())[id]!.isStubborn, isTrue);
  });

  test('is a new one after an answer', () async {
    final id = await store.beginCraving();
    await store.endCraving(id, CravingEnd.passed);
    expect(await store.beginCraving(), isNot(id));
  });

  test('asks how it is after three minutes, also after another try', () async {
    final id = await store.beginCraving();
    Future<bool> asks() async => (await log())[id]!.asksAt(now);
    later(2);
    expect(await asks(), isFalse);
    // Changing the help does not put off the question.
    await store.tryHelp(id, CravingHelp.leave);
    later(1);
    expect(await asks(), isTrue);

    await store.stillThere(id);
    final it = (await log())[id]!;
    expect(it.isStubborn, isTrue);
    expect(it.help, isNot(CravingHelp.leave));
    expect(await asks(), isFalse);
    later(3);
    expect(await asks(), isTrue);
  });

  test('something else is always another kind, and all of them come', () async {
    final id = await store.beginCraving();
    final seen = [(await log())[id]!.help];
    for (var i = 0; i < 4; i++) {
      await store.tryHelp(id, (await log())[id]!.nextHelp);
      seen.add((await log())[id]!.help);
    }
    expect(seen.take(4).toSet(), CravingHelp.values.toSet());
    expect(seen.last, seen.first);
  });

  test('counts only the ones that the user said have passed', () async {
    await craving(CravingHelp.move, CravingEnd.passed);
    await craving(CravingHelp.move, CravingEnd.smoked);
    await craving(CravingHelp.move, CravingEnd.noAnswer);
    await craving(CravingHelp.move, null);
    expect((await log()).passed, 1);
  });

  test('a cigarette is logged once, and can be taken back', () async {
    final id = await store.beginCraving();
    await store.endCraving(id, CravingEnd.smoked);
    await store.endCraving(id, CravingEnd.smoked);
    expect((await store.load()).lung!.today.logged, 1);

    await store.undoCravingSmoke(id);
    await store.undoCravingSmoke(id);
    expect((await store.load()).lung!.today.logged, isNull);
    // Back to the question.
    expect((await log())[id]!.end, isNull);
    await store.endCraving(id, CravingEnd.passed);
    expect((await log()).passed, 1);
  });

  test('is never two cigarettes, also when one was logged on Home', () async {
    await store.logCigarette();
    final id = await store.beginCraving();
    later(10);
    await store.logCigarette();
    expect((await store.load()).unansweredCraving, isNull);

    await store.endCraving(id, CravingEnd.smoked);
    expect((await store.load()).lung!.today.logged, 2);
    // Taking back the answer keeps what was logged by itself.
    await store.undoCravingSmoke(id);
    expect((await store.load()).lung!.today.logged, 2);
  });

  test('asks after all when the cigarette on Home was a mistake', () async {
    final id = await store.beginCraving();
    later(10);
    await store.logCigarette();
    await store.undoCigarette();
    expect((await store.load()).unansweredCraving!.id, id);
  });

  test('is not taken back after midnight, when today is another day', () async {
    now = DateTime(2026, 3, 1, 23, 58);
    final id = await store.beginCraving();
    await store.endCraving(id, CravingEnd.smoked);
    expect((await log())[id]!.canUndoAt(now), isTrue);
    later(4);
    await store.logCigarette();
    expect((await log())[id]!.canUndoAt(now), isFalse);
    await store.undoCravingSmoke(id);
    expect((await store.load()).lung!.today.logged, 1);
    expect((await log())[id]!.end, CravingEnd.smoked);
  });

  test('two taps on "Still there" skip no kind of help', () async {
    final id = await store.beginCraving();
    later(3);
    await Future.wait([store.stillThere(id), store.stillThere(id)]);
    expect((await log())[id]!.help, CravingHelp.leave);
  });

  test('taking it back keeps the other cigarettes of the day', () async {
    await store.logCigarette();
    await store.logCigarette();
    final id = await store.beginCraving();
    await store.endCraving(id, CravingEnd.smoked);
    expect((await store.load()).lung!.today.logged, 3);
    await store.undoCravingSmoke(id);
    expect((await store.load()).lung!.today.logged, 2);
  });

  test('asks later on the same day about one without an answer', () async {
    Future<Craving?> asked() async => (await store.load()).unansweredCraving;
    final id = await store.beginCraving();
    expect(await asked(), isNull, reason: 'it has only begun');
    later(3);
    expect((await asked())!.id, id);
    now = DateTime(2026, 3, 1, 23, 50);
    expect((await asked())!.id, id);
    now = DateTime(2026, 3, 2, 9);
    expect(await asked(), isNull, reason: 'a cigarette would count for today');

    final next = await store.beginCraving();
    later(5);
    await store.endCraving(next, CravingEnd.noAnswer);
    expect(await asked(), isNull);
  });

  test('does nothing for the lung', () async {
    final before = (await store.load()).lung!;
    final id = await store.beginCraving();
    await store.endCraving(id, CravingEnd.passed);
    final after = (await store.load()).lung!;
    expect(after.today.logged, before.today.logged);
    expect(after.state.health, before.state.health);
  });

  group('the first help', () {
    Future<CravingHelp> first() async => (await log()).firstHelp;

    test('is what most often ended well, after enough tries', () async {
      for (var i = 0; i < 4; i++) {
        await craving(CravingHelp.breathe, CravingEnd.passed);
      }
      expect(await first(), CravingHelp.move);
      await craving(CravingHelp.breathe, CravingEnd.passed);
      expect(await first(), CravingHelp.breathe);

      // Five of six is less than five of five.
      await craving(CravingHelp.breathe, CravingEnd.smoked);
      for (var i = 0; i < 5; i++) {
        await craving(CravingHelp.leave, CravingEnd.passed);
      }
      expect(await first(), CravingHelp.leave);
    });

    test(
      'is moving, unless something else works more often than not',
      () async {
        for (var i = 0; i < 5; i++) {
          await craving(
            CravingHelp.breathe,
            i < 2 ? CravingEnd.passed : CravingEnd.smoked,
          );
        }
        expect(await first(), CravingHelp.move);
      },
    );

    test('goes by moving when nothing ended well', () async {
      for (var i = 0; i < 5; i++) {
        await craving(CravingHelp.letPass, CravingEnd.smoked);
      }
      expect(await first(), CravingHelp.move);
    });

    test('does not learn from silence', () async {
      for (var i = 0; i < 6; i++) {
        await craving(CravingHelp.leave, CravingEnd.noAnswer);
        await craving(CravingHelp.leave, null);
      }
      expect(await first(), CravingHelp.move);
    });
  });

  test('is offered to whoever smokes or used to', () async {
    Future<bool> offered() async => (await store.load()).offersCravingHelp;
    expect(await offered(), isTrue);
    await store.updateHabits(baseline: 0);
    expect(await offered(), isTrue, reason: 'cravings go on after stopping');
  });

  test('is offered to a non-smoker only once they log a cigarette', () async {
    await db.close();
    db = AppDatabase(NativeDatabase.memory());
    final other = AppStore(db: db, clock: () => now, air: FakeAir());
    await other.completeOnboarding(
      lungName: 'Puff',
      age: 30,
      baseline: 0,
      place: delhi,
    );
    expect((await other.load()).offersCravingHelp, isFalse);
    await other.logCigarette();
    expect((await other.load()).offersCravingHelp, isTrue);
  });

  test('goes on through a death, because it belongs to the user', () async {
    await craving(CravingHelp.move, CravingEnd.passed);
    await store.startNewLung('Next');
    expect((await log()).passed, 1);
  });
}
