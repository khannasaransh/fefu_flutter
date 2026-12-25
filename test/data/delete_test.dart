import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

void main() {
  late AppDatabase db;
  late FakeCloud cloud;
  late FakeAir air;
  late AppStore store;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    cloud = FakeCloud();
    air = FakeAir();
    store = AppStore(db: db, clock: () => DateTime(2026, 3, 1, 12), air: air);
    await store.completeOnboarding(
      lungName: 'Puff',
      age: 30,
      baseline: 5,
      place: delhi,
    );
  });
  tearDown(() => db.close());

  Future<int> rowsOnThePhone() async => [
    for (final table in db.allTables) await db.select(table).get(),
  ].expand((rows) => rows).length;

  test('deleting leaves nothing on the phone or the server', () async {
    await store.logCigarette();
    await store.acceptStep(const WeekStep(StepKind.limit, days: 5, target: 4));
    await store.practiseBreathing(true);
    await store.finishBreathing(BreathingExercise.belly);
    await store.endCraving(await store.beginCraving(), CravingEnd.passed);
    await store.refreshAir();
    await store.sync(cloud);
    await store.load();

    await store.deleteEverything(cloud);
    expect((await store.load()).phase, AppPhase.onboarding);
    expect(await rowsOnThePhone(), 0);
    expect(cloud.rows, isEmpty);
    expect(cloud.accountId, isNull);
  });

  test('the file on the phone keeps no traces either', () async {
    final folder = Directory.systemTemp.createTempSync('fefu');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/lung.sqlite');
    final onDisk = AppDatabase(NativeDatabase(file));
    final store = AppStore(
      db: onDisk,
      clock: () => DateTime(2026, 3, 1, 12),
      air: air,
    );
    await store.completeOnboarding(
      lungName: 'Puffington',
      age: 30,
      baseline: 5,
      place: delhi,
    );
    bool traces() =>
        latin1.decode(file.readAsBytesSync()).contains('Puffington');
    expect(traces(), isTrue);
    await store.deleteEverything(null);
    await onDisk.close();
    expect(traces(), isFalse);
  });

  test('without a connection nothing is deleted at all', () async {
    await store.sync(cloud);
    final before = await rowsOnThePhone();
    final sent = cloud.rows.length;
    cloud.offline = true;
    await expectLater(store.deleteEverything(cloud), throwsException);
    expect(await rowsOnThePhone(), before);
    expect(cloud.rows, hasLength(sent));
    expect((await store.load()).lung!.name, 'Puff');
    expect(await store.deletionWasCutShort(), isFalse, reason: 'it was told');

    cloud.offline = false;
    await store.deleteEverything(cloud);
    expect(await rowsOnThePhone(), 0);
  });

  test('one that was cut short goes on, even if a try fails', () async {
    await store.sync(cloud);
    // As if the app was closed in the middle of it.
    await db
        .into(db.meta)
        .insertOnConflictUpdate(
          MetaCompanion.insert(key: 'deleting', value: 'yes'),
        );
    cloud.offline = true;
    await expectLater(store.deleteEverything(cloud), throwsException);
    expect(await store.deletionWasCutShort(), isTrue);
    cloud.offline = false;
    await store.deleteEverything(cloud);
    expect(await store.deletionWasCutShort(), isFalse);
    expect(await rowsOnThePhone(), 0);
  });

  test('a backup under way cannot bring anything back', () async {
    final answer = Completer<void>();
    cloud.slow = answer.future;
    final running = store.sync(cloud);
    final deleting = store.deleteEverything(cloud);
    // Asked for while everything is being deleted.
    final next = store.sync(cloud);
    answer.complete();
    await deleting;
    await (running, next).wait;
    expect(await rowsOnThePhone(), 0);
    expect(cloud.rows, isEmpty);
    expect(cloud.accountId, isNull, reason: 'no new account either');
  });

  test('air or a position that comes too late is not kept', () async {
    final answer = Completer<void>();
    air.slow = answer.future;
    final looking = store.pm25In(goa);
    await store.deleteEverything(cloud);
    answer.complete();
    await looking.then((_) {}, onError: (_) {});
    await store.setPlace(goa);
    expect(await rowsOnThePhone(), 0);
  });
}
