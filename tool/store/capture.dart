// Photographs the real app for the store pictures.
//
//   flutter test tool/store/capture.dart
//
// It runs as a test because that is how the app runs without a device. The
// lungs live through made-up weeks, but every number and face on the screens
// comes from the lung model. tool/store/build.py puts the results in frames.
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:airapp_flutter/app.dart';
import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/lung3d/lung_3d.dart';
import 'package:airapp_flutter/ui/lung_character.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../../test/fakes.dart';

const _out = 'build/store/raw';

typedef _Device = ({
  String name,
  TargetPlatform platform,
  Size size,
  double scale,
  double top,
  double bottom,
});

const _android = TargetPlatform.android, _ios = TargetPlatform.iOS;
const _devices = <_Device>[
  (
    name: 'phone',
    platform: _android,
    size: Size(390, 844),
    scale: 3,
    top: 40,
    bottom: 20,
  ),
  (
    name: 'iphone',
    platform: _ios,
    size: Size(390, 844),
    scale: 3,
    top: 50,
    bottom: 26,
  ),
  (
    name: 'tablet7',
    platform: _android,
    size: Size(960, 600),
    scale: 2,
    top: 28,
    bottom: 12,
  ),
  (
    name: 'tablet10',
    platform: _android,
    size: Size(1280, 800),
    scale: 2,
    top: 28,
    bottom: 12,
  ),
  (
    name: 'ipad',
    platform: _ios,
    size: Size(1032, 1376),
    scale: 2,
    top: 28,
    bottom: 20,
  ),
];

/// One lung's life up to the picture. [pm] and [smoked] are told how many days
/// are left until then; 0 is the day of the picture.
class _Life {
  const _Life({
    required this.place,
    required this.days,
    required this.pm,
    this.smoked,
    this.today,
    this.step,
    this.elsewhere = const {},
    this.backdrop = Backdrop.city,
  });
  final Place place;
  final int days;
  final double Function(int left) pm;
  final int Function(int left)? smoked;

  /// Cigarettes already logged on the day of the picture.
  final int? today;

  /// A weekly step, and how many days before the picture it began.
  final ({int left, WeekStep step})? step;

  /// The air of other places, as a share of that of [place].
  final Map<Place, double> elsewhere;
  final Backdrop backdrop;
}

const _delhi = delhi, _goa = goa;
const _mumbai = Place(lat: 19.08, lon: 72.88, label: 'Mumbai', country: 'IN');

/// The same small ups and downs every time.
double _wobble(int left, double size) =>
    sin(left * 2.1) * size * 0.6 + sin(left * 0.9 + 1) * size * 0.4;

final _healing = _Life(
  place: _goa,
  days: 38,
  pm: (left) => 10 + _wobble(left, 4),
  smoked: (left) => left > 12 ? 8 + _wobble(left, 2).round() : 0,
  today: 0,
  backdrop: Backdrop.coast,
);
final _smog = _Life(
  place: _delhi,
  days: 30,
  pm: (left) => left > 4 ? 48 + _wobble(left, 12) : 142 - left * 11,
);

/// In dirty air without smoking, to compare with a cleaner city.
final _moving = _Life(
  place: _delhi,
  days: 34,
  pm: (left) => 118 + _wobble(left, 20),
  elsewhere: {_goa: 0.13},
);
final _stepping = _Life(
  place: _mumbai,
  days: 32,
  pm: (left) => 38 + _wobble(left, 9),
  smoked: (left) => left > 4 ? 10 + _wobble(left, 2).round() : 8 - left % 2,
  today: 2,
  step: (left: 4, step: const WeekStep(StepKind.limit, days: 5, target: 8)),
);

final _recovery = _Life(
  place: _mumbai,
  days: 44,
  pm: (left) => 30 + _wobble(left, 10),
  smoked: (left) => switch (left) {
    > 26 => 11 + _wobble(left, 2).round(),
    > 21 => 8,
    > 16 => 5,
    > 11 => 2,
    _ => 0,
  },
  today: 0,
);

void main() {
  final frame = GlobalKey();

  setUpAll(() async {
    final fonts =
        '${Platform.environment['FLUTTER_ROOT']}'
        '/bin/cache/artifacts/material_fonts';
    // Apple's font cannot be shipped with this tool, so its names get Roboto.
    for (final family in [
      'Roboto',
      'CupertinoSystemDisplay',
      'CupertinoSystemText',
    ]) {
      final loader = FontLoader(family);
      for (final weight in ['regular', 'medium', 'bold']) {
        final file = File('$fonts/roboto-$weight.ttf').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(file)));
      }
      await loader.load();
    }
    final icons = File('$fonts/materialicons-regular.otf').readAsBytesSync();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(Future.value(ByteData.sublistView(icons)))).load();
  });

  Future<void> snap(WidgetTester tester, String name, double scale) =>
      tester.runAsync(() async {
        final box =
            frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await box.toImage(pixelRatio: scale);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        File('$_out/$name.png')
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });

  /// A lung alone, without a background.
  Future<void> alone(
    WidgetTester tester, {
    CharacterLook look = CharacterLook.fefu,
    double health = 100,
    Mood mood = Mood.happy,
  }) async {
    tester.view.physicalSize = const Size(700, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              key: frame,
              child: SizedBox.square(
                dimension: 610,
                child: LungCharacter(look: look, health: health, mood: mood),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final (name, health, mood) in const [
    ('happy', 100.0, Mood.happy),
    ('content', 96.0, Mood.content),
    ('uneasy', 66.0, Mood.uneasy),
    ('sad', 50.0, Mood.sad),
    ('sick', 28.0, Mood.sick),
  ]) {
    testWidgets('fefu $name', (tester) async {
      await alone(tester, health: health, mood: mood);
      await snap(tester, 'fefu-$name', 6);
    });
  }

  for (final look in CharacterLook.values) {
    testWidgets('fefu as ${look.name}', (tester) async {
      await alone(tester, look: look);
      await snap(tester, 'fefu-as-${look.name}', 6);
    });
  }

  /// Brings a lung up to 9:41 on 12 March 2026 and opens the app.
  Future<void> live(WidgetTester tester, _Device device, _Life life) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final end = DateTime(2026, 3, 12, 9, 41);
    var now = DateTime(end.year, end.month, end.day - life.days, 9);
    final lastDay = dayOf(end);
    final air = FakeAir()
      ..levels = {
        life.place.cell: 1,
        for (final MapEntry(key: place, value: share) in life.elsewhere.entries)
          place.cell: share,
      }
      ..shape = (hour) {
        // Hours count from the epoch; a little cleaner in the afternoon.
        final left = lastDay - hour ~/ 24;
        final dip = 1 - 0.3 * exp(-pow((hour % 24 - 9.5) / 3, 2));
        return life.pm(left) * dip * 1.07;
      };
    final store = AppStore(db: db, clock: () => now, air: air);
    await store.completeOnboarding(
      lungName: 'Puff',
      age: 31,
      baseline: life.smoked?.call(life.days).toDouble() ?? 0,
      place: life.place,
    );
    for (var left = life.days; left > 0; left--) {
      now = DateTime(end.year, end.month, end.day - left, 9, 5);
      await store.refreshAir();
      await store.load();
      if (life.step case (left: final began, :final step) when began == left) {
        await store.acceptStep(step);
      }
      now = DateTime(end.year, end.month, end.day - left, 21);
      if (life.smoked case final smoked?) {
        await store.setTodayTotal(smoked(left));
      }
    }
    now = end;
    await store.updatePrefs(backdrop: life.backdrop);
    if (life.today case final count?) await store.setTodayTotal(count);
    await store.refreshAir();
    // The pictures show the lung, not what is new this week.
    await store.closeWeek(life.days ~/ 7);

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view.physicalSize = device.size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = FakeViewPadding(
      top: device.top,
      bottom: device.bottom,
    );
    tester.view.viewPadding = tester.view.padding;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: LungApp(
          key: UniqueKey(),
          services: Services(
            store: store,
            places: FakePlaces()..here = life.place,
            reminders: FakeReminders(),
            airAlerts: FakeAirAlerts(),
            homeWidget: FakeHomeWidget(),
            files: FakeFileSaver(),
            pictures: FakePictureSharer(),
            googleAccounts: FakeGoogle()..available = false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// To another screen, by the rail or from the lung's own buttons.
  Future<void> go(WidgetTester tester, String path) async {
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    (app.routerConfig! as GoRouter).go(path);
    await tester.pumpAndSettle();
  }

  for (final device in _devices) {
    void picture(
      String name,
      _Life life, [
      Future<void> Function(WidgetTester tester)? then,
    ]) => testWidgets('${device.name} $name', (tester) async {
      debugDefaultTargetPlatformOverride = device.platform;
      // Tests draw shadows as black shapes unless told otherwise.
      debugDisableShadows = false;
      try {
        await live(tester, device, life);
        await then?.call(tester);
        await snap(tester, '${device.name}-$name', device.scale);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        debugDisableShadows = true;
      }
    });

    picture('healing', _healing, (tester) async {
      // On its side, a tablet needs the room for the lung.
      if (device.size.height < 1000 && device.size.width > 600) {
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
      }
    });
    picture('smog', _smog);
    picture('city', _moving, (tester) async {
      await go(tester, '/compare');
      await tester.tap(find.byTooltip('Pick another city'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Goa');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Goa'));
      await tester.pumpAndSettle();
      // The picture shows only the upper part of a phone, and a tablet on its
      // side is not high enough for all of it.
      if (device.size.width < 600 || device.size.height < 1000) {
        await Scrollable.ensureVisible(
          tester.element(find.textContaining('In Goa, Puff would')),
          alignment: device.size.width < 600 ? 0.74 : 1,
        );
        await tester.pumpAndSettle();
      }
    });
    picture('craving', _stepping, (tester) => go(tester, '/craving'));
    picture('week', _stepping, (tester) => go(tester, '/plan'));
    picture('trends', _recovery, (tester) => go(tester, '/trends'));
    picture('looks', _healing, (tester) async {
      await go(tester, '/looks');
      while (find.text('Nova').evaluate().isEmpty) {
        await tester.tap(find.byTooltip('Next lung'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip('Aurora'));
      await tester.pumpAndSettle();
    });
    picture('inside', _healing, (tester) async {
      await go(tester, '/explore');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 800)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('See-through'));
      await tester.pumpAndSettle();
      final view = tester.widget<Lung3D>(find.byType(Lung3D));
      view.onPick!(LungPart.mainBronchi);
      await tester.pumpAndSettle();
      view.camera!.reset();
      await tester.pumpAndSettle();
    });
  }
}
