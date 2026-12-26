import 'dart:ui' as ui;

import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/services/device_home_widget.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

/// What Android is told. The other side is in LungWidget.kt.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('fefu/home_widget');
  late AppDatabase db;
  late DateTime now;
  late AppStore store;
  late DeviceHomeWidget widget;
  late List<MethodCall> calls;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1, 14, 20);
    store = AppStore(db: db, clock: () => now, air: FakeAir());
    widget = DeviceHomeWidget();
    calls = [];
    binding.platformDispatcher.alwaysUse24HourFormatTestValue = true;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c);
      return null;
    });
  });
  tearDown(() async {
    binding.platformDispatcher.clearAllTestValues();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    await db.close();
  });

  Future<void> born() async {
    await store.completeOnboarding(
      lungName: 'Puff',
      age: 30,
      baseline: 10,
      place: delhi,
    );
    await store.refreshAir();
  }

  Future<Map<Object?, Object?>> shown() async {
    await widget.show(await store.load());
    expect(calls.last.method, 'show');
    return calls.last.arguments as Map;
  }

  test('sends both pages, with the day that the first one is for', () async {
    await born();
    final sent = await shown();
    // Days since 1970, as Android counts them too.
    expect(sent['day'], 20513);
    expect(sent['now'], {
      'title': 'Puff today',
      'text': '≈ 0.6 cigarettes',
      'oneRow': '≈ 0.6 cigarettes',
      'note': 'Updated 14:20',
      'picture': 'Puff: uneasy, health 100 of 100',
    });
    expect((sent['after'] as Map)['title'], 'A new day');
  });

  test('sends the lung as a picture with nothing around it', () async {
    await born();
    final png = (await shown())['image'] as Uint8List;
    final codec = await ui.instantiateImageCodec(png);
    final image = (await codec.getNextFrame()).image;
    expect(image.width, greaterThan(400));
    final dots = (await image.toByteData())!.buffer.asUint8List();
    int alpha(double x, double y) =>
        dots[((image.height * y).floor() * image.width +
                    (image.width * x).floor()) *
                4 +
            3];
    expect(alpha(0.01, 0.01), 0);
    expect(alpha(0.3, 0.55), 255);
    expect(alpha(0.7, 0.55), 255);
  });

  test('sends another picture for another look', () async {
    await born();
    final fefu = (await shown())['image'] as Uint8List;
    expect((await shown())['image'], fefu);
    await store.updatePrefs(look: CharacterLook.nova);
    expect((await shown())['image'], isNot(fefu));
  });

  test('sends no picture after a death', () async {
    await born();
    final app = await store.load();
    await widget.show(
      AppSnapshot(
        at: now,
        phase: AppPhase.dead,
        memorials: [
          Memorial(
            name: 'Puff',
            cause: DeathCause.crisis,
            age: 31,
            bornDay: app.lung!.today.day,
            diedDay: app.lung!.today.day,
            averageDose: 20,
          ),
        ],
      ),
    );
    final sent = calls.last.arguments as Map;
    expect(sent['image'], isNull);
    expect(sent['day'], isNull);
    expect(sent['after'], isNull);
  });

  test('forgets everything when there is no lung yet', () async {
    await widget.show(await store.load());
    expect(calls.single.method, 'clear');
  });

  test('leaves what is there while days away are asked about', () async {
    await born();
    await store.load();
    now = DateTime(2026, 3, 9, 9);
    await widget.show(await store.load());
    expect(calls, isEmpty);
  });
}
