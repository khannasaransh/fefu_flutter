import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:airapp_flutter/app.dart';
import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/data/land.dart';
import 'package:airapp_flutter/data/lung_facts.dart';
import 'package:airapp_flutter/lung3d/lung_3d.dart';
import 'package:airapp_flutter/services/file_saver.dart';
import 'package:airapp_flutter/services/lung_shop.dart';
import 'package:airapp_flutter/ui/craving_screen.dart';
import 'package:airapp_flutter/ui/health_chart.dart';
import 'package:airapp_flutter/ui/lung_character.dart';
import 'package:airapp_flutter/ui/motion.dart';
import 'package:airapp_flutter/ui/open_sky.dart';
import 'package:airapp_flutter/ui/plan_screen.dart';
import 'package:airapp_flutter/ui/share_card.dart';
import 'package:airapp_flutter/ui/trigger_words.dart';
import 'package:airapp_flutter/ui/words.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late FakeAir air;
  late FakePlaces places;
  late FakeReminders reminders;
  late FakeAirAlerts alerts;
  late FakeHomeWidget homeWidget;
  late FakeFileSaver files;
  late FakePictureSharer pictures;
  late FakeCloud cloud;
  late FakeGoogle google;
  late LungShop shop;
  late AppStore store;
  late String webAddress;

  // The map that comes with the app.
  final land = LandMap(
    ByteData.sublistView(File('assets/land.bin').readAsBytesSync()),
  );

  // The test font is far wider than the one on phones, so layouts would be
  // checked against text nobody sees.
  setUpAll(() async {
    final fonts =
        '${Platform.environment['FLUTTER_ROOT']}'
        '/bin/cache/artifacts/material_fonts';
    final roboto = FontLoader('Roboto');
    for (final weight in ['regular', 'medium', 'bold']) {
      final file = File('$fonts/roboto-$weight.ttf').readAsBytesSync();
      roboto.addFont(Future.value(ByteData.sublistView(file)));
    }
    await roboto.load();
  });

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1, 9);
    air = FakeAir();
    places = FakePlaces();
    reminders = FakeReminders();
    alerts = FakeAirAlerts();
    homeWidget = FakeHomeWidget();
    files = FakeFileSaver();
    pictures = FakePictureSharer();
    cloud = FakeCloud(null, () => now);
    google = FakeGoogle();
    webAddress = '';
    shop = const NoLungShop();
    store = AppStore(
      db: db,
      clock: () => now,
      air: air,
      loadLand: () async => land,
    );
  });
  tearDown(() {
    // It keeps texts for the next test, which would wait for them for ever.
    rootBundle.clear();
    return db.close();
  });

  Future<void> open(WidgetTester tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LungApp(
        key: UniqueKey(),
        services: Services(
          store: store,
          places: places,
          reminders: reminders,
          airAlerts: alerts,
          homeWidget: homeWidget,
          files: files,
          pictures: pictures,
          googleAccounts: google,
          shop: shop,
          cloud: cloud,
          webAddress: webAddress,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// Goes to a screen: from the lung's own buttons, or by the tabs elsewhere.
  Future<void> go(WidgetTester tester, String screen) async {
    var target = find.text(screen).last;
    if (find.byType(NavigationBar).evaluate().isEmpty) {
      if (screen == 'Plan') {
        target = find.byIcon(Icons.checklist);
      } else {
        await tester.tap(find.byTooltip(RegExp('More about')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text(screen),
          60,
          scrollable: find.descendant(
            of: find.byType(DraggableScrollableSheet),
            matching: find.byType(Scrollable),
          ),
        );
      }
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// Opens the chart of the next 30 days on Plan.
  Future<void> openForecast(WidgetTester tester) async {
    final tile = find.textContaining('lost with');
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
  }

  Future<void> tapTip(WidgetTester tester, String tip) async {
    await tester.ensureVisible(find.byTooltip(tip));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(tip));
    await tester.pumpAndSettle();
  }

  /// Presses the log button for [time].
  Future<void> hold(
    WidgetTester tester, [
    Duration time = const Duration(seconds: 1),
  ]) async {
    final finger = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Log one cigarette')),
    );
    await tester.pump();
    await tester.pump(time);
    await finger.up();
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
  }

  /// The keyboard's own confirm button.
  Future<void> done(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  Future<void> toAge(WidgetTester tester) async {
    await open(tester);
    expect(find.textContaining('not medical advice'), findsOneWidget);
    await tap(tester, 'I understand');
  }

  group('onboarding', () {
    testWidgets('opens with the name of the app', (tester) async {
      await open(tester);
      expect(find.text('FeFu'), findsOneWidget);
      expect(find.text('Look after a digital lung'), findsOneWidget);
    });

    testWidgets('takes a smoker from the disclaimer to a living lung', (
      tester,
    ) async {
      await toAge(tester);
      await type(tester, '30');
      await tap(tester, 'Continue');
      await tap(tester, 'Yes');
      await type(tester, '5');
      await tap(tester, 'Continue');
      await tap(tester, 'Use my location');
      await tap(tester, 'Turn on reminders');
      expect(find.text('Today FeFu has breathed'), findsOneWidget);
      expect(reminders.asked, 1);
      expect(reminders.planned, isNotEmpty);
      final s = await store.load();
      expect(s.lung!.name, 'FeFu');
      expect(s.habits.baseline, 5);
      expect(s.lung!.state.lungAge, closeTo(30, 0.01));
      expect(s.place, delhi);
    });

    testWidgets('the system’s back button goes one question back', (
      tester,
    ) async {
      await toAge(tester);
      await type(tester, '30');
      await tap(tester, 'Continue');
      expect(find.text('Yes'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Yes'), findsNothing);
      expect(find.text('Continue'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('I understand'), findsOneWidget);
    });

    testWidgets('Enter on a wrong age leaves the field ready to type', (
      tester,
    ) async {
      await toAge(tester);
      await type(tester, '120');
      await done(tester);
      final field = tester.state<EditableTextState>(find.byType(EditableText));
      expect(field.widget.focusNode.hasFocus, isTrue);
      tester.testTextInput.enterText('30');
      await done(tester);
      expect(find.text('Yes'), findsOneWidget);
    });

    testWidgets('says why an age is too high', (tester) async {
      await toAge(tester);
      await type(tester, '130');
      expect(find.text('Enter an age up to 110.'), findsOneWidget);
    });

    testWidgets('lets someone say they do not smoke after all', (tester) async {
      await toAge(tester);
      await type(tester, '30');
      await tap(tester, 'Continue');
      await tap(tester, 'Yes');
      await tap(tester, 'I don’t smoke');
      await tap(tester, 'Use my location');
      expect((await store.load()).habits.smokes, isFalse);
    });

    testWidgets('offers no reminders where the device cannot send them', (
      tester,
    ) async {
      reminders.available = false;
      await toAge(tester);
      await type(tester, '30');
      await tap(tester, 'Continue');
      await tap(tester, 'Yes');
      await type(tester, '5');
      await tap(tester, 'Continue');
      final bar = find.byType(LinearProgressIndicator);
      final done = tester.widget<LinearProgressIndicator>(bar).value;
      expect(done, 1, reason: 'the last question here');
      await tap(tester, 'Use my location');
      expect(find.text('Hold to log one'), findsOneWidget);
      await go(tester, 'Settings');
      expect(find.text('Evening check-in'), findsNothing);
      expect(find.text('Milestones'), findsNothing);
    });

    testWidgets('finishes even when notifications are broken', (tester) async {
      reminders.broken = true;
      await toAge(tester);
      await type(tester, '30');
      await tap(tester, 'Continue');
      await tap(tester, 'Yes');
      await type(tester, '5');
      await tap(tester, 'Continue');
      await tap(tester, 'Use my location');
      await tap(tester, 'Turn on reminders');
      expect(find.text('Hold to log one'), findsOneWidget);
    });

    testWidgets('lets the privacy policy be read first', (tester) async {
      await open(tester);
      await tap(tester, 'Privacy policy');
      expect(find.text('Privacy policy for FeFu'), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.text('Look after a digital lung'), findsOneWidget);
    });

    testWidgets('stops anyone under 18', (tester) async {
      await toAge(tester);
      await type(tester, '17');
      expect(find.textContaining('18 and over'), findsOneWidget);
      await tap(tester, 'Continue');
      expect(find.text('Do you smoke?'), findsNothing);
    });

    testWidgets('lets non-smokers pick a city when location is refused', (
      tester,
    ) async {
      places.here = null;
      await toAge(tester);
      await type(tester, '40');
      await tap(tester, 'Continue');
      await tap(tester, 'No');
      await tap(tester, 'Use my location');
      expect(find.textContaining('Pick your city'), findsOneWidget);
      await type(tester, 'Goa');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tap(tester, 'Goa');
      // Nobody who does not smoke is asked about smoke-free evenings.
      expect(find.textContaining('smoke-free'), findsNothing);
      expect(find.textContaining('much worse'), findsOneWidget);
      await tap(tester, 'Turn on alerts');
      expect(find.text('Today FeFu has breathed'), findsOneWidget);
      expect(reminders.asked, 1);
      expect((await store.load()).place!.label, 'Goa');
    });

    testWidgets('can be typed through with the keyboard alone', (tester) async {
      await toAge(tester);
      await type(tester, '17');
      await done(tester);
      expect(find.text('Do you smoke?'), findsNothing);
      await type(tester, '30');
      await done(tester);
      await tap(tester, 'Yes');
      await type(tester, '5');
      await done(tester);
      expect(find.text('Where do you breathe?'), findsOneWidget);
    });

    testWidgets('Enter right after the last key answers each question', (
      tester,
    ) async {
      /// Types into whatever has the keyboard, as someone at a computer does,
      /// and presses Enter before the screen is drawn again.
      Future<void> answer(String text) async {
        tester.testTextInput.enterText(text);
        await done(tester);
      }

      await open(tester);
      await tap(tester, 'I understand');
      expect(find.text('How old are you?'), findsOneWidget);
      await answer('30');
      expect(find.text('Do you smoke?'), findsOneWidget);
      await tap(tester, 'Yes');
      await answer('5');
      expect(find.text('Where do you breathe?'), findsOneWidget);
    });

    testWidgets('says why location failed, and lets it be tried again', (
      tester,
    ) async {
      places.here = null;
      await toAge(tester);
      await type(tester, '40');
      await tap(tester, 'Continue');
      await tap(tester, 'No');
      await tap(tester, 'Use my location');
      expect(find.textContaining('could not be found'), findsOneWidget);
      await tap(tester, 'Open location settings');
      expect(places.settingsOpened, 1);
      places.here = delhi;
      await tap(tester, 'Use my location');
      await tap(tester, 'Not now');
      expect(find.text('Today FeFu has breathed'), findsOneWidget);
    });
  });

  Future<void> live({double baseline = 5}) => store.completeOnboarding(
    lungName: 'Puff',
    age: 30,
    baseline: baseline,
    place: delhi,
  );

  testWidgets('a browser has no settings to open', (tester) async {
    places
      ..here = null
      ..isBrowser = true
      ..hasSettings = false;
    await live();
    await open(tester);
    await tap(tester, 'Delhi');
    await tap(tester, 'Follow my location');
    expect(find.textContaining('could not be found'), findsOneWidget);
    expect(find.text('Open location settings'), findsNothing);
    expect(find.textContaining('beside the address'), findsOneWidget);
  });

  testWidgets('a browser that comes back to a craving does not start one', (
    tester,
  ) async {
    await live();
    tester.platformDispatcher.defaultRouteNameTestValue = '/craving';
    await open(tester);
    expect(find.text('Today Puff has breathed'), findsOneWidget);
    expect((await store.load()).cravings.underWayAt(now), isNull);

    await store.beginCraving();
    now = now.add(const Duration(minutes: 1));
    tester.platformDispatcher.defaultRouteNameTestValue = '/craving';
    await open(tester);
    expect(find.text('I smoked'), findsOneWidget);
  });

  testWidgets('a page opened on another one has an address of its own', (
    tester,
  ) async {
    await live();
    await open(tester);
    await go(tester, 'Trends');
    final said = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      (call) async {
        if (call.arguments case {'uri': final uri}) said.add(uri);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.navigation,
        null,
      ),
    );
    await tap(tester, 'What if?');
    expect(said.last, '/compare');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(said.last, '/trends');
  });

  group('home', () {
    testWidgets('shows today in cigarettes, with the local AQI', (
      tester,
    ) async {
      await live();
      await open(tester);
      expect(find.text('Today Puff has breathed'), findsOneWidget);
      expect(find.text('≈ 0.4 cigarettes'), findsOneWidget);
      expect(find.text('0.4 from the air'), findsOneWidget);
      expect(find.text('0 smoked'), findsOneWidget);
      expect(find.textContaining('AQI 37'), findsOneWidget); // NAQI at 22 µg/m³
      expect(find.textContaining('Delhi'), findsOneWidget);
      expect(
        find.textContaining('Estimate, not medical advice'),
        findsOneWidget,
      );
    });

    for (final (pm25, dose) in const [
      (15.4, '0.7'),
      (0.5, '0'),
      (22.4, '1'),
      (57.2, '2.6'),
      (125.4, '5.7'),
      (264.0, '12'),
    ]) {
      testWidgets('with only air at $pm25 µg/m³, both numbers say $dose', (
        tester,
      ) async {
        air.levels = {delhi.cell: pm25};
        await live(baseline: 0);
        now = DateTime(2026, 3, 1, 23, 59);
        await open(tester);
        final word = dose == '1' ? 'cigarette' : 'cigarettes';
        expect(find.text('≈ $dose $word'), findsOneWidget);
        expect(find.text('$dose from the air'), findsOneWidget);
      });
    }

    testWidgets('the air of today adds up by the hour', (tester) async {
      air.levels = {delhi.cell: 88};
      await live(baseline: 0);
      for (final (hour, minute, dose) in const [
        (0, 1, '0'),
        (6, 0, '1'),
        (18, 0, '3'),
      ]) {
        now = DateTime(2026, 3, 2, hour, minute);
        await open(tester);
        expect(find.text('$dose from the air'), findsOneWidget);
        expect(homeWidget.shown!.breathedToday, closeTo(int.parse(dose), 0.01));
      }
    });

    testWidgets('shows FeFu, and the 3D lung behind the 3D button', (
      tester,
    ) async {
      await live();
      await open(tester);
      expect(find.byType(LungCharacter), findsOneWidget);
      expect(find.byType(Lung3D), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp('Puff: .*health 100')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Explore in 3D'));
      await tester.pumpAndSettle();
      expect(find.byType(Lung3D), findsOneWidget);
    });

    testWidgets('shortens long place names', (tester) async {
      await live();
      await store.setPlace(
        const Place(lat: 28.65, lon: 77.23, label: 'Delhi, NCT, India'),
      );
      await open(tester);
      expect(find.text('Delhi'), findsOneWidget);
    });

    testWidgets('holding the button logs a cigarette, and undo removes it', (
      tester,
    ) async {
      await live();
      await open(tester);
      final undo = find.byTooltip('Undo the last one');
      expect(undo, findsNothing);
      await hold(tester);
      expect(find.text('≈ 1.4 cigarettes'), findsOneWidget);
      await tester.tap(undo);
      await tester.pumpAndSettle();
      expect(find.text('≈ 0.4 cigarettes'), findsOneWidget);
    });

    testWidgets('a short tap logs nothing', (tester) async {
      await live();
      await open(tester);
      await hold(tester, const Duration(milliseconds: 200));
      expect(find.text('≈ 0.4 cigarettes'), findsOneWidget);
      // So quick that no frame is drawn between down and up.
      await tester.tap(find.bySemanticsLabel('Log one cigarette'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Keep holding'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('≈ 0.4 cigarettes'), findsOneWidget);
    });

    testWidgets('scrolling from the button logs nothing, a wobble does', (
      tester,
    ) async {
      await live();
      await open(tester);
      Future<void> holdAndMove(double up) async {
        final finger = await tester.startGesture(
          tester.getCenter(find.byIcon(Icons.smoking_rooms)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await finger.moveBy(Offset(0, -up));
        await tester.pump(const Duration(milliseconds: 600));
        await finger.up();
        await tester.pumpAndSettle();
      }

      await holdAndMove(25);
      expect(find.text('0 smoked'), findsOneWidget);
      expect(find.textContaining('Keep holding'), findsNothing);
      await holdAndMove(12);
      expect(find.text('1 smoked'), findsOneWidget);
    });

    testWidgets('a full hold is not told to hold longer', (tester) async {
      await live();
      await open(tester);
      await hold(tester);
      expect(find.textContaining('Keep holding'), findsNothing);
    });

    testWidgets('a whole day can be entered at once', (tester) async {
      await live();
      await open(tester);
      await tester.tap(find.byTooltip('Set today’s total'));
      await tester.pumpAndSettle();
      await type(tester, '9');
      await tap(tester, 'Save');
      expect(find.text('≈ 9.4 cigarettes'), findsOneWidget);
    });

    testWidgets('the total starts from what is logged, and steps by one', (
      tester,
    ) async {
      await live();
      await store.setTodayTotal(3);
      await open(tester);
      await tester.tap(find.byTooltip('Set today’s total'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, '3'), findsOneWidget);
      await tester.tap(find.byTooltip('One more'));
      await tester.tap(find.byTooltip('One more'));
      await tester.tap(find.byTooltip('One less'));
      await tester.pumpAndSettle();
      await tap(tester, 'Save');
      expect((await store.load()).lung!.today.logged, 4);
    });

    testWidgets('the keyboard can save a whole day', (tester) async {
      await live();
      await open(tester);
      await tester.tap(find.byTooltip('Set today’s total'));
      await tester.pumpAndSettle();
      await type(tester, '7');
      await done(tester);
      expect(find.textContaining('7 smoked'), findsOneWidget);
    });

    testWidgets('Enter without a number leaves the field ready to type', (
      tester,
    ) async {
      await live();
      await open(tester);
      await tester.tap(find.byTooltip('Set today’s total'));
      await tester.pumpAndSettle();
      await type(tester, '');
      await done(tester);
      final field = tester.state<EditableTextState>(find.byType(EditableText));
      expect(field.widget.focusNode.hasFocus, isTrue);
      tester.testTextInput.enterText('6');
      await done(tester);
      expect((await store.load()).lung!.today.logged, 6);
    });

    for (final text in const [1.0, 1.3, 2.0]) {
      testWidgets(
        'a number can be seen and saved above the keyboard of a phone '
        'on its side, at text size $text',
        (tester) async {
          await live();
          await open(tester);
          await tester.tap(find.byTooltip('Set today’s total'));
          await tester.pumpAndSettle();
          tester.view.physicalSize = const Size(851, 393);
          tester.platformDispatcher.textScaleFactorTestValue = text;
          const keyboard = FakeViewPadding(bottom: 211);
          tester.view.viewInsets = keyboard;
          await tester.pumpAndSettle();
          await type(tester, '7');
          final number = tester.getRect(find.byType(EditableText));
          final save = tester.getRect(
            find.widgetWithText(FilledButton, 'Save'),
          );
          expect(number.top, greaterThanOrEqualTo(0));
          expect(number.bottom, lessThanOrEqualTo(save.top));
          expect(save.bottom, lessThanOrEqualTo(393 - keyboard.bottom));
          expect(find.byType(EditableText).hitTestable(), findsOneWidget);
          await tester.tap(find.widgetWithText(FilledButton, 'Save'));
          await tester.pumpAndSettle();
          expect((await store.load()).lung!.today.logged, 7);
        },
      );
    }

    testWidgets('Enter right after the last key saves what was typed', (
      tester,
    ) async {
      await live();
      await store.setTodayTotal(3);
      await open(tester);
      await tester.tap(find.byTooltip('Set today’s total'));
      await tester.pumpAndSettle();
      tester.testTextInput.enterText('12');
      await done(tester);
      expect((await store.load()).lung!.today.logged, 12);
    });

    testWidgets('wearing an N95 lowers the air dose', (tester) async {
      await live();
      await open(tester);
      await tester.tap(find.byIcon(Icons.masks));
      await tester.pumpAndSettle();
      expect(find.text('N95 on'), findsOneWidget);
      expect(find.textContaining('0.3 from the air'), findsOneWidget);
    });

    testWidgets('shows only the years lost, and the rest on a tap', (
      tester,
    ) async {
      air.levels = {delhi.cell: 0};
      await live(baseline: 10);
      now = DateTime(2026, 3, 2, 9);
      await store.setTodayTotal(10);
      await open(tester);
      // 10 a day at 30 costs 6.1 of the 80 years.
      expect(find.text('6.1 years lost'), findsOneWidget);
      expect(find.text('at this rate'), findsOneWidget);
      expect(find.textContaining('Health'), findsNothing);
      await tester.tap(find.byTooltip('What this number means'));
      await tester.pumpAndSettle();
      expect(find.textContaining('a full life of 80 years'), findsOneWidget);
      expect(find.textContaining('would then reach 73.9'), findsOneWidget);
      expect(find.textContaining('Health: '), findsOneWidget);
      expect(find.textContaining('Immunity: '), findsOneWidget);
      expect(find.textContaining('ages ten days'), findsOneWidget);
    });

    testWidgets('the years lost hold still all day, then count it', (
      tester,
    ) async {
      air.levels = {delhi.cell: 0};
      await live(baseline: 10);
      now = DateTime(2026, 3, 2, 0, 5);
      await open(tester);
      expect(find.text('6.1 years lost'), findsOneWidget);
      now = DateTime(2026, 3, 2, 22);
      await store.setTodayTotal(30);
      await open(tester);
      expect(find.text('6.1 years lost'), findsOneWidget);
      await tester.tap(find.byTooltip('What this number means'));
      await tester.pumpAndSettle();
      expect(find.textContaining('counts once it is over'), findsOneWidget);
      now = DateTime(2026, 3, 3, 0, 5);
      await open(tester);
      // The mean of 10 and 30: 20 a day costs 10.9.
      expect(find.text('11 years lost'), findsOneWidget);
    });

    testWidgets('a new lung starts from the usual day', (tester) async {
      air.levels = {delhi.cell: 0};
      now = DateTime(2026, 3, 1, 8);
      await live(baseline: 10);
      await open(tester);
      expect(find.text('6.1 years lost'), findsOneWidget);
      await tester.tap(find.byTooltip('What this number means'));
      await tester.pumpAndSettle();
      expect(find.textContaining('goes by your usual day'), findsOneWidget);
      // Few are logged on what is left of the day, and the rest is not known.
      now = DateTime(2026, 3, 1, 23);
      await store.setTodayTotal(3);
      now = DateTime(2026, 3, 2, 8);
      await open(tester);
      expect(find.text('6.1 years lost'), findsOneWidget);
    });

    testWidgets('no half-cut link shows under the figures', (tester) async {
      const bar = FakeViewPadding(top: 50, bottom: 34);
      tester.view.padding = bar;
      tester.view.viewPadding = bar;
      await live();
      await open(tester);
      expect(find.text('at this rate').hitTestable(), findsOneWidget);
      final link = find.text('Trends', skipOffstage: false);
      expect(tester.getTopLeft(link).dy, greaterThanOrEqualTo(900));
    });

    testWidgets('a city is found while its name is typed', (tester) async {
      await live();
      await open(tester);
      await tap(tester, 'Delhi');
      await type(tester, 'Goa');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Goa'));
      await tester.pumpAndSettle();
      expect((await store.load()).place!.label, 'Goa');
    });

    for (final (size, text) in const [
      (Size(320, 568), 1.0),
      (Size(360, 640), 1.0),
      (Size(390, 844), 1.6),
      (Size(400, 900), 2.0),
    ]) {
      testWidgets('the log button is in reach at once on ${size.width.round()} '
          'by ${size.height.round()} at text size $text', (tester) async {
        await live();
        tester.platformDispatcher.textScaleFactorTestValue = text;
        await open(tester);
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.text('Hold to log one')).bottom,
          lessThanOrEqualTo(
            tester.getRect(find.byTooltip('More about Puff')).top,
          ),
        );
        // No scrolling first.
        await hold(tester);
        expect(find.text('1 smoked'), findsOneWidget);
      });
    }

    testWidgets('the city can be changed from the top', (tester) async {
      await live();
      await open(tester);
      await tap(tester, 'Delhi');
      await type(tester, 'Goa');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tap(tester, 'Goa');
      expect((await store.load()).place!.label, 'Goa');
    });

    testWidgets('the system’s back button returns to the lung', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('Today Puff has breathed'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Today Puff has breathed'), findsOneWidget);
    });

    testWidgets('holding Enter logs one cigarette, however long it is held', (
      tester,
    ) async {
      await live();
      await open(tester);
      Focus.of(tester.element(find.byIcon(Icons.smoking_rooms))).requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('≈ 1.4 cigarettes'), findsOneWidget);
    });

    for (final (size, text) in const [
      (Size(320, 568), 1.0),
      (Size(360, 640), 2.0),
      (Size(400, 900), 2.0),
      (Size(851, 393), 1.0),
      (Size(851, 393), 2.0),
      (Size(1280, 491), 1.0),
      (Size(1200, 900), 1.0),
    ]) {
      testWidgets('the evening of a dirty day fits ${size.width.round()} by '
          '${size.height.round()} at text size $text', (tester) async {
        air.levels = {delhi.cell: 180};
        await live();
        await store.refreshAir();
        now = DateTime(2026, 3, 1, 19);
        tester.platformDispatcher.textScaleFactorTestValue = text;
        await open(tester);
        // Anything that does not fit throws, and fails the test.
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        final lung = tester.getSize(find.byType(LungCharacter));
        expect(lung.height, greaterThanOrEqualTo(150));
        expect(lung.width, greaterThanOrEqualTo(150));
        await tester.ensureVisible(find.text('Hold to log one'));
        await tester.pumpAndSettle();
        await hold(tester);
        expect(find.textContaining('1 smoked'), findsOneWidget);
      });
    }

    testWidgets('a phone on its side shows the log button without scrolling', (
      tester,
    ) async {
      await live();
      await open(tester);
      await hold(tester);
      // A 393 high phone, less its status and gesture bars.
      tester.view.physicalSize = const Size(801, 348);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('Hold to log one')).bottom,
        lessThanOrEqualTo(348),
      );
      expect(
        tester.getSize(find.byType(LungCharacter)).height,
        greaterThan(150),
      );
      final ring = tester.getSize(find.byType(CircularProgressIndicator));
      expect(ring.width, ring.height);
    });

    testWidgets('large text on a phone on its side starts with the number, and '
        'keeps the place whole', (tester) async {
      await live();
      await open(tester);
      tester.view.physicalSize = const Size(851, 393);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      final number = find.textContaining(RegExp(r'^≈ .* cigarettes?$'));
      expect(
        tester.getRect(number).bottom,
        lessThan(tester.getRect(find.byIcon(Icons.smoking_rooms)).top),
      );
      final place = tester.renderObject<RenderParagraph>(find.text('Delhi'));
      expect(place.size.width, place.getMaxIntrinsicWidth(double.infinity));
    });

    testWidgets('a small phone does not cut off “Your area”', (tester) async {
      final area = Place(lat: delhi.lat, lon: delhi.lon, label: Place.unnamed);
      places.here = area;
      await store.completeOnboarding(
        lungName: 'Puff',
        age: 30,
        baseline: 5,
        place: area,
      );
      await open(tester);
      tester.view.physicalSize = const Size(320, 568);
      await tester.pumpAndSettle();
      expect(find.textContaining('AQI'), findsOneWidget);
      final place = tester.renderObject<RenderParagraph>(
        find.text(Place.unnamed),
      );
      expect(place.size.width, place.getMaxIntrinsicWidth(double.infinity));
    });

    testWidgets('asks about a smoke-free day in the evening', (tester) async {
      await live();
      now = DateTime(2026, 3, 1, 19);
      await open(tester);
      expect(find.text('Smoke-free today?'), findsOneWidget);
      await tap(tester, 'Yes, smoke-free');
      expect(find.text('Smoke-free today?'), findsNothing);
      expect((await store.load()).lung!.today.logged, 0);
    });

    testWidgets('says so when there is no air data yet', (tester) async {
      air.offline = true;
      await live();
      await open(tester);
      expect(find.text('No air data yet'), findsOneWidget);
    });
  });

  group('a fact about lungs on Home', () {
    LungFact? shown() => lungFacts
        .where((f) => find.text(f.text).evaluate().isNotEmpty)
        .firstOrNull;

    testWidgets('a tap brings the next one', (tester) async {
      await live();
      await open(tester);
      final first = shown()!;
      expect(first.heavy, isFalse);
      await tap(tester, first.text);
      expect(shown(), isNot(first));
    });

    testWidgets('fits a small phone, and leaves a very low window', (
      tester,
    ) async {
      await live();
      await open(tester);
      for (final size in const [Size(360, 740), Size(360, 640)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        final fact = tester.getRect(find.text(shown()!.text));
        final button = tester.getRect(find.byType(CravingButton));
        expect(fact.bottom, lessThan(button.top), reason: '$size');
      }
      tester.view.physicalSize = const Size(360, 480);
      await tester.pumpAndSettle();
      expect(shown(), isNull);
    });
  });

  group('exploring the lung in 3D', () {
    Future<void> explore(WidgetTester tester) async {
      await live();
      await open(tester);
      await tester.tap(find.byTooltip('Explore in 3D'));
      await tester.pumpAndSettle();
    }

    /// Taps the lung at a fraction of its area.
    Future<void> tapLung(WidgetTester tester, double x, double y) async {
      final area = tester.getRect(find.byType(Lung3D));
      await tester.tapAt(
        area.topLeft + Offset(area.width * x, area.height * y),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('tapping a part says what it is', (tester) async {
      await explore(tester);
      // The body's right lung is on the viewer's left.
      await tapLung(tester, 0.3, 0.45);
      expect(find.text('Right upper lobe'), findsOneWidget);
      expect(find.textContaining('emphysema'), findsOneWidget);
    });

    testWidgets('pinching zooms in', (tester) async {
      await explore(tester);
      await tapLung(tester, 0.5, 0.2);
      expect(find.text('Trachea (windpipe)'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      final centre = tester.getCenter(find.byType(Lung3D));
      final a = await tester.startGesture(centre - const Offset(20, 0));
      final b = await tester.startGesture(centre + const Offset(20, 0));
      for (var i = 0; i < 10; i++) {
        await a.moveBy(const Offset(-10, 0));
        await b.moveBy(const Offset(10, 0));
        await tester.pump();
      }
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
      // The windpipe is now far above the top of the view.
      await tapLung(tester, 0.5, 0.2);
      expect(find.text('Trachea (windpipe)'), findsNothing);
    });

    testWidgets('it is the character from Home', (tester) async {
      await live();
      await store.updatePrefs(look: CharacterLook.nova);
      await open(tester);
      await tester.tap(find.byTooltip('Explore in 3D'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Lung3D>(find.byType(Lung3D)).look,
        CharacterLook.nova,
      );
    });

    testWidgets('shows what smoke does, and leaves the own lung alone', (
      tester,
    ) async {
      await explore(tester);
      Lung3D shown() => tester.widget(find.byType(Lung3D));
      final own = shown();
      expect(own.air, isNull);
      await tap(tester, 'Smoke');
      expect(shown().air, LungAir.smoke);
      expect(shown().health, lessThan(own.health));
      expect(find.textContaining('Carbon monoxide'), findsOneWidget);
      expect(find.textContaining('not a forecast'), findsOneWidget);
      await tap(tester, 'My lung');
      expect(shown().health, own.health);
      expect(shown().mood, own.mood);
      expect(find.textContaining('not a forecast'), findsNothing);
    });

    testWidgets('has facts with their source, about what is picked', (
      tester,
    ) async {
      await explore(tester);
      LungFact fact() =>
          lungFacts.singleWhere((f) => find.text(f.text).evaluate().isNotEmpty);
      final first = fact();
      expect(find.text('Source: ${first.source}'), findsOneWidget);
      await tap(tester, 'Next fact');
      expect(fact(), isNot(first));
      await tap(tester, 'All parts');
      await tap(tester, 'Trachea (windpipe)');
      expect(fact().parts, contains(LungPart.trachea));
    });

    testWidgets('a hidden part can be found from the list', (tester) async {
      await explore(tester);
      await tap(tester, 'All parts');
      await tap(tester, 'Alveoli (air sacs)');
      expect(
        find.textContaining('Oxygen passes into the blood'),
        findsOneWidget,
      );
      // It cannot be seen from the outside, so it is no longer selected there.
      await tap(tester, 'Outside');
      expect(find.textContaining('Oxygen passes into the blood'), findsNothing);
    });

    testWidgets('from below, one can look through the diaphragm', (
      tester,
    ) async {
      await explore(tester);
      await tap(tester, 'Inside');
      await tester.drag(find.byType(Lung3D), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tapLung(tester, 0.45, 0.5);
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(find.text('Diaphragm'), findsNothing);
    });

    testWidgets('a phone on its side still shows a large lung', (tester) async {
      await explore(tester);
      tester.view.physicalSize = const Size(851, 393);
      await tester.pumpAndSettle();
      final lung = tester.getRect(find.byType(Lung3D));
      expect(lung.height, greaterThan(300));
      for (final button in ['Zoom in', 'Start over']) {
        final at = tester.getRect(find.byTooltip(button));
        expect(lung.expandToInclude(at), lung, reason: button);
      }
      await tap(tester, 'All parts');
      await tap(tester, 'Trachea (windpipe)');
      expect(find.textContaining('Smoke and dirty air'), findsOneWidget);
    });

    testWidgets('turning the phone keeps the part that was picked', (
      tester,
    ) async {
      await explore(tester);
      await tap(tester, 'All parts');
      await tap(tester, 'Trachea (windpipe)');
      final lung = tester.state(find.byType(Lung3D));
      tester.view.physicalSize = const Size(900, 400);
      await tester.pumpAndSettle();
      expect(find.text('Trachea (windpipe)'), findsOneWidget);
      expect(tester.state(find.byType(Lung3D)), same(lung));
    });

    testWidgets('the heart is not left hiding behind the lobes', (
      tester,
    ) async {
      await explore(tester);
      await tap(tester, 'All parts');
      await tester.scrollUntilVisible(
        find.text('Heart'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(tester, 'Heart');
      final views = tester.widget<SegmentedButton<LungLayer>>(
        find.byType(SegmentedButton<LungLayer>),
      );
      expect(views.selected, {LungLayer.seeThrough});
    });

    testWidgets('turning it half way round shows the other side', (
      tester,
    ) async {
      await explore(tester);
      await tester.drag(find.byType(Lung3D), const Offset(349, 0));
      await tester.pumpAndSettle();
      await tapLung(tester, 0.3, 0.55);
      expect(find.text('Left lower lobe'), findsOneWidget);
    });
  });

  group('a craving', () {
    Finder lung() => find.byType(LungCharacter).last;

    /// Lets time pass while the screen is open.
    Future<void> wait(WidgetTester tester, Duration time) async {
      now = now.add(time);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
    }

    Future<void> start(WidgetTester tester, {double baseline = 5}) async {
      await live(baseline: baseline);
      await open(tester);
      await tap(tester, 'I want to smoke');
    }

    Future<CravingLog> log() async => (await store.load()).cravings;

    testWidgets('gets help with one tap on Home, before anything is stored', (
      tester,
    ) async {
      air.offline = true;
      await live();
      await open(tester);
      await tester.tap(find.text('I want to smoke'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Do'), findsOneWidget);
      expect(find.text('Think'), findsOneWidget);
      await tester.pumpAndSettle();
      expect((await log()).all, hasLength(1));
      expect(find.textContaining('stairs'), findsOneWidget);
      expect(find.text('How is it now?'), findsNothing);
    });

    testWidgets('gets help with one tap on the Plan, without a goal', (
      tester,
    ) async {
      await live();
      await open(tester);
      await go(tester, 'Plan');
      await tap(tester, 'I want to smoke');
      expect(find.text('Glad you’re here.'), findsOneWidget);
      // The clock of the phone stays readable on the light page.
      expect(
        SystemChrome.latestStyle!.statusBarIconBrightness,
        Brightness.dark,
      );
    });

    for (final (name, size, scale) in const [
      ('a small phone', Size(360, 640), 1.0),
      ('a phone on its side', Size(800, 380), 1.0),
      ('large text', Size(390, 844), 2.0),
    ]) {
      testWidgets('has its help in sight at once on $name', (tester) async {
        await live();
        await open(tester);
        tester.view.physicalSize = size;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpAndSettle();
        await tap(tester, 'I want to smoke');
        Rect todo(String words) => tester.getRect(find.textContaining(words));
        expect(todo('stairs').bottom, lessThan(size.height));
        // The button for it can be further down.
        await tap(tester, 'Something else');
        expect(todo('Go to another room').top, isPositive);
        expect(todo('Go to another room').bottom, lessThan(size.height));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('is not offered to someone who does not smoke', (tester) async {
      await live(baseline: 0);
      await open(tester);
      expect(find.text('I want to smoke'), findsNothing);
      await go(tester, 'Plan');
      expect(find.text('I want to smoke'), findsNothing);
    });

    testWidgets('sends nobody out into bad or unknown air', (tester) async {
      air.levels = {delhi.cell: 90};
      await start(tester);
      expect(find.textContaining('Walk around indoors'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      air.levels = {delhi.cell: 10};
      now = DateTime(2026, 3, 1, 13);
      await store.refreshAir();
      await open(tester);
      await tap(tester, 'I want to smoke');
      expect(find.textContaining('Take a brisk walk'), findsOneWidget);
    });

    testWidgets('has a calm and well lung, however ill it is', (tester) async {
      air.levels = {delhi.cell: 300};
      await live(baseline: 40);
      // Not a day longer than needed: an ill lung can die of an infection, which
      // is left to chance.
      var health = 100.0;
      for (var day = 2; health >= 80; day++) {
        now = DateTime(2026, 3, day, 9);
        await store.refreshAir();
        await store.setTodayTotal(40);
        health = (await store.load()).lung!.state.health;
      }
      await open(tester);
      await tap(tester, 'I want to smoke');
      final shown = tester.widget<LungCharacter>(lung());
      expect(shown.health, 100);
      expect(shown.mood, Mood.content);
      expect(shown.coughs, 0);
    });

    testWidgets('that passed is counted, and seen in Trends', (tester) async {
      await start(tester);
      await wait(tester, const Duration(minutes: 2));
      expect(find.text('2 minutes so far'), findsOneWidget);
      expect(find.text('How is it now?'), findsNothing);
      await wait(tester, const Duration(minutes: 1));
      expect(find.text('How is it now?'), findsOneWidget);
      await tap(tester, 'It passed');
      expect(find.text('You got through that one.'), findsOneWidget);
      await tap(tester, 'Done');
      expect(find.textContaining('How did it go'), findsNothing);
      await go(tester, 'Trends');
      expect(find.text('1 craving passed'), findsOneWidget);
    });

    testWidgets('that is still there brings other help and a person', (
      tester,
    ) async {
      await start(tester);
      expect(find.textContaining('1800-11-2356'), findsNothing);
      await wait(tester, const Duration(minutes: 3));
      await tap(tester, 'Still there');
      expect(find.textContaining('That’s normal'), findsOneWidget);
      expect(find.textContaining('Go to another room'), findsOneWidget);
      expect(find.textContaining('1800-11-2356'), findsOneWidget);
      expect(find.textContaining('14416'), findsOneWidget);
      expect(find.text('How is it now?'), findsNothing);
      await wait(tester, const Duration(minutes: 3));
      expect(find.text('How is it now?'), findsOneWidget);
    });

    testWidgets('that ended in a cigarette gets no blame, and an undo', (
      tester,
    ) async {
      await live();
      await store.confirmSmokeFree();
      now = DateTime(2026, 3, 2, 9);
      await open(tester);
      await tap(tester, 'I want to smoke');
      // A tap is enough here, and two are still one cigarette.
      await tester.tap(find.text('I smoked'));
      await tester.tap(find.text('I smoked'));
      await tester.pumpAndSettle();
      expect((await store.load()).lung!.today.logged, 1);
      expect(find.textContaining('doesn’t erase'), findsOneWidget);
      expect(find.textContaining('1 smoke-free day this month'), findsOne);
      expect(find.text('For the rest of today'), findsOneWidget);
      await tap(tester, 'Undo, I didn’t smoke');
      expect((await store.load()).lung!.today.logged, isNull);
      expect(find.text('Something else'), findsOneWidget);
    });

    testWidgets('does not speak of smoke-free days where there are none', (
      tester,
    ) async {
      await start(tester);
      await tap(tester, 'I smoked');
      expect(find.textContaining('smoke-free'), findsNothing);
      expect(find.textContaining('the rest of your day'), findsOneWidget);
    });

    testWidgets('goes on where it was after coming back', (tester) async {
      await start(tester);
      await tap(tester, 'Something else');
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      now = now.add(const Duration(minutes: 5));
      // As if the app had been closed.
      await open(tester);
      await tap(tester, 'I want to smoke');
      expect((await log()).all, hasLength(1));
      expect(find.textContaining('Go to another room'), findsOneWidget);
      expect(find.text('5 minutes so far'), findsOneWidget);
      expect(find.text('How is it now?'), findsOneWidget);
    });

    testWidgets('without an answer is asked about on Home, never counted', (
      tester,
    ) async {
      await start(tester);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.textContaining('How did it go'), findsNothing);
      now = DateTime(2026, 3, 1, 19);
      await open(tester);
      // One question at a time.
      expect(find.text('Smoke-free today?'), findsNothing);
      expect(find.textContaining('How did it go'), findsOneWidget);
      expect((await log()).passed, 0);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.textContaining('How did it go'), findsNothing);
      expect(find.text('Smoke-free today?'), findsOneWidget);
      expect((await log()).passed, 0);
    });

    testWidgets('can be answered later, with the same words after it', (
      tester,
    ) async {
      await start(tester);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      now = DateTime(2026, 3, 1, 12);
      await open(tester);
      await tap(tester, 'Answer');
      expect(find.text('How did it go?'), findsOneWidget);
      // Hours later there is nothing to get through any more.
      expect(find.text('Do'), findsNothing);
      expect(find.textContaining('so far'), findsNothing);
      await tap(tester, 'I smoked');
      expect((await store.load()).lung!.today.logged, 1);
      expect(find.text('For the rest of today'), findsOneWidget);
      await tap(tester, 'Done');
      expect((await log()).all, hasLength(1));
      expect(find.textContaining('How did it go'), findsNothing);
    });

    testWidgets('keeps an answer when the screen is closed at once', (
      tester,
    ) async {
      await live();
      await open(tester);
      await tester.tap(find.text('I want to smoke'));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('I smoked'));
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect((await store.load()).lung!.today.logged, 1);
    });

    testWidgets('sends nobody out on the air of hours ago', (tester) async {
      air.levels = {delhi.cell: 10};
      await live();
      await store.refreshAir();
      air.offline = true;
      now = now.add(const Duration(hours: 8));
      await open(tester);
      expect((await store.load()).oldAirAt, isNotNull);
      await tap(tester, 'I want to smoke');
      expect(find.textContaining('Walk around indoors'), findsOneWidget);
    });

    testWidgets('can be breathed through with the lung, or by words alone', (
      tester,
    ) async {
      await start(tester);
      await tester.tap(find.text('Breathe with Puff'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Breathe in'), findsOneWidget);
      expect(find.textContaining('Stop if you feel dizzy'), findsOneWidget);
      expect(tester.widget<LungCharacter>(lung()).lungful!.value, isPositive);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Breathe out'), findsOneWidget);
      await tester.tap(find.text('Something else'));
      await tester.pumpAndSettle();
      expect(find.text('Breathe out'), findsNothing);
      expect(tester.widget<LungCharacter>(lung()).lungful, isNull);
    });
  });

  group('the breathing exercise', () {
    Future<void> openIt(WidgetTester tester) async {
      await live(baseline: 0);
      await store.practiseBreathing(true);
      await open(tester);
      await go(tester, 'Plan');
      await tap(tester, 'Breathe now');
    }

    Future<int> kept() async => (await store.load()).breathing!.kept;

    testWidgets('is added and removed on the Plan', (tester) async {
      await live(baseline: 10);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.textContaining('does not change Puff’s health'), findsOne);
      // Never above the step that matters.
      expect(
        tester.getTopLeft(find.text('Start this step')).dy,
        lessThan(tester.getTopLeft(find.text('Slow breathing, 5 minutes')).dy),
      );
      await tapTip(tester, 'Add to my week');
      expect(find.text('Breathe now'), findsOneWidget);
      await tap(tester, 'Remove from my week');
      expect((await store.load()).breathing, isNull);
    });

    testWidgets('says how to do it safely', (tester) async {
      await openIt(tester);
      expect(find.textContaining('Stop if you feel dizzy'), findsOneWidget);
      expect(find.textContaining('while driving'), findsOneWidget);
      expect(find.textContaining('ask a doctor first'), findsOneWidget);
      expect(find.textContaining('blowing out a candle'), findsOneWidget);
      await tap(tester, 'Belly breathing');
      expect(find.textContaining('hand on your belly'), findsOneWidget);
    });

    testWidgets('tells when to breathe, and ticks off the day', (tester) async {
      await openIt(tester);
      await tester.tap(find.text('Start 5 minutes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Breathe in'), findsOneWidget);
      expect(find.text('5:00 left'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Breathe out'), findsOneWidget);
      await tester.pump(const Duration(minutes: 4));
      expect(await kept(), 0);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(find.text('Well done'), findsOneWidget);
      expect(find.textContaining('1 of 5 days this week'), findsOneWidget);
      expect(await kept(), 1);
      await tap(tester, 'Done');
      expect(find.text('1 of 5 days'), findsOneWidget);
    });

    testWidgets('stopped early it does not count, without blame', (
      tester,
    ) async {
      await openIt(tester);
      await tester.tap(find.text('Start 5 minutes'));
      await tester.pump();
      await tester.pump(const Duration(minutes: 3));
      await tester.ensureVisible(find.text('Stop here'));
      await tester.tap(find.text('Stop here'));
      await tester.pumpAndSettle();
      expect(find.text('Start 5 minutes'), findsOneWidget);
      expect(await kept(), 0);
    });

    testWidgets('waits while the app is out of sight', (tester) async {
      await openIt(tester);
      await tester.tap(find.text('Start 5 minutes'));
      await tester.pump();
      await tester.pump(const Duration(minutes: 1));
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(find.text('Paused'), findsOneWidget);
      expect(find.text('4:00 left'), findsOneWidget);
      await tester.pump(const Duration(minutes: 9));
      expect(await kept(), 0);
      await tester.tap(find.text('Go on'));
      await tester.pump();
      await tester.pump(const Duration(minutes: 4, seconds: 1));
      await tester.pumpAndSettle();
      expect(await kept(), 1);
    });

    for (final (name, size, scale) in [
      ('a small phone with large text', const Size(320, 568), 2.0),
      ('a wide window', const Size(1200, 800), 1.0),
    ]) {
      testWidgets('fits $name', (tester) async {
        await openIt(tester);
        tester.view.physicalSize = size;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Start 5 minutes'));
        await tester.tap(find.text('Start 5 minutes'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Stop here'));
        await tester.tap(find.text('Stop here'));
        await tester.pumpAndSettle();
      });
    }
  });

  group('the plan', () {
    testWidgets('a smoker picks a way to stop and follows it', (tester) async {
      await live(baseline: 10);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.textContaining('10 cigarettes smoked'), findsOneWidget);
      await tap(tester, 'Stop smoking');
      await tap(tester, 'Cut down over 4 weeks');
      expect(find.text('Smoke 8 or fewer'), findsOneWidget);
      expect(find.textContaining('1800-11-2356'), findsOneWidget); // India's.
      await go(tester, 'Lung');
      expect(find.text('Plan 0 of 1'), findsOneWidget);
      await go(tester, 'Plan');
      expect(find.text('Smoke-free from 29 Mar 2026'), findsOneWidget);
      await tap(tester, 'Remove');
      expect(find.text('Smoke 8 or fewer'), findsNothing);
      expect(find.text('Stop smoking'), findsOneWidget);
    });

    testWidgets('a non-smoker in dirty air is offered protection', (
      tester,
    ) async {
      air.levels = {delhi.cell: 125.4};
      await live(baseline: 0);
      await store.refreshAir();
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('Cut down over 4 weeks'), findsNothing);
      expect(find.textContaining('1800-11-2356'), findsNothing);
      await tap(tester, 'Run an air purifier at home');
      expect((await store.load()).plan!.choices.also, {PlanAction.purifier});
      // Ticking it off tells the lung about it.
      await tap(tester, 'Get an air purifier for home');
      expect((await store.load()).habits.purifier, isTrue);
      // It is listed once: as a step, no longer as a suggestion.
      expect(find.text('Run an air purifier at home'), findsNothing);
      await tester.tap(find.byTooltip('Remove from plan'));
      await tester.pumpAndSettle();
      expect((await store.load()).plan!.choices.also, isEmpty);
    });

    testWidgets('a non-smoker takes a step against bad air', (tester) async {
      air.levels = {delhi.cell: 125.4};
      await live(baseline: 0);
      await store.refreshAir();
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('One small step this week'), findsOneWidget);
      expect(
        find.text('Wear an N95 outside on 3 bad-air days'),
        findsOneWidget,
      );
      // Said once, not again as something else that would help.
      expect(find.text('Wear an N95 when you go out'), findsNothing);
      await tap(tester, 'Start this step');
      expect(find.text('0 of 3 days'), findsOneWidget);
      expect(find.textContaining('The air is bad today'), findsOneWidget);
      await tap(tester, 'I wore an N95 outside today');
      expect((await store.load()).lung!.today.n95, isTrue);
      expect(find.text('1 of 3 days'), findsOneWidget);

      await tap(tester, 'Change');
      await tap(tester, 'Something else');
      expect(find.text('Get an air purifier for home'), findsOneWidget);
      expect(find.text('Easier'), findsNothing);
      await tap(tester, 'Start this step');
      await tap(tester, 'I have one now');
      expect((await store.load()).habits.purifier, isTrue);
      expect(find.text('You did it!'), findsOneWidget);
      expect(find.text('Run an air purifier at home'), findsNothing);
    });

    testWidgets('in clean air nothing more is asked for', (tester) async {
      air.levels = {delhi.cell: 4};
      await live(baseline: 10);
      await store.refreshAir();
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('Nothing more is needed for the air'), findsOneWidget);
      await tap(tester, 'Something else');
      await tap(tester, 'Something else');
      expect(find.text('9 or fewer cigarettes on 5 of 7 days'), findsOneWidget);
      await tapTip(tester, 'Add to my week');
      expect(find.text('0 of 5 days'), findsOneWidget);
    });

    /// Logs [perDay] each evening of these March days.
    Future<void> logged(int from, int to, int perDay) async {
      for (var day = from; day <= to; day++) {
        now = DateTime(2026, 3, day, 21);
        await store.setTodayTotal(perDay);
        await store.load();
      }
      now = DateTime(2026, 3, to + 1, 9);
    }

    testWidgets('a smoker takes one small step for the week', (tester) async {
      await live(baseline: 10);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('9 or fewer cigarettes on 5 of 7 days'), findsOneWidget);
      expect(find.text('You said you smoke about 10 a day.'), findsOneWidget);
      // The step is the first thing, and stopping at once comes right after.
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Start this step'), lessThan(top('Stop smoking')));
      expect(top('Stop smoking'), lessThan(top('Puff in 30 days')));
      await tap(tester, 'Something else');
      expect(find.text('1 day without a cigarette'), findsOneWidget);
      await tap(tester, 'Something else');
      await tap(tester, 'Start this step');
      expect(find.text('This week'), findsOneWidget);
      expect(find.text('0 of 5 days'), findsOneWidget);

      await logged(1, 3, 9);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('3 of 5 days'), findsOneWidget);
      expect(find.textContaining('Nothing logged yet today'), findsOneWidget);
      expect(find.byTooltip('1 Mar: done'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('3 of 5 days')).dy,
        lessThan(tester.getTopLeft(find.text('Stop smoking')).dy),
      );

      await tap(tester, 'Change');
      await tap(tester, 'Keep my step');
      expect(find.text('3 of 5 days'), findsOneWidget);
      await tap(tester, 'Change');
      await tap(tester, 'Something else');
      await tap(tester, 'Start this step');
      expect(find.text('0 of 1 day'), findsOneWidget);
      await tap(tester, 'Drop this step');
      expect(find.text('This week'), findsNothing);
    });

    testWidgets('the week ends with a result and a next step', (tester) async {
      await live(baseline: 10);
      await store.acceptStep(
        const WeekStep(StepKind.limit, days: 5, target: 9),
      );
      await logged(1, 7, 9);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('You did it!'), findsOneWidget);
      expect(
        find.textContaining('7 days, 5 needed, 1 Mar to 7 Mar'),
        findsOneWidget,
      );
      expect(find.text('8 or fewer cigarettes on 5 of 7 days'), findsOneWidget);
      // The result, then the next step, then stopping.
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('You did it!'), lessThan(top('Start this step')));
      expect(top('Start this step'), lessThan(top('Stop smoking')));
      await tap(tester, 'Start this step');

      await logged(8, 14, 12);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('Not quite, and that is fine'), findsOneWidget);
      expect(find.textContaining('The same again'), findsOneWidget);
      expect(find.text('Is it time to pick a day to stop?'), findsNothing);
      await tap(tester, 'Start this step');

      await logged(15, 21, 12);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('9 or fewer cigarettes on 5 of 7 days'), findsOneWidget);
      expect(find.text('A bit easier than the last one.'), findsOneWidget);
      expect(find.text('Is it time to pick a day to stop?'), findsOneWidget);
      await tap(tester, 'Not yet');
      expect(find.text('Is it time to pick a day to stop?'), findsNothing);
      expect(find.text('A bit easier than the last one.'), findsOneWidget);

      await tap(tester, 'Earlier steps');
      expect(find.text('7 days, 5 needed, 1 Mar to 7 Mar'), findsOneWidget);
      expect(find.text('0 of 5 days, 8 Mar to 14 Mar'), findsOneWidget);
    });

    testWidgets('a step can always be made easier or harder', (tester) async {
      await live(baseline: 10);
      await open(tester);
      await go(tester, 'Plan');
      await tap(tester, 'Harder');
      expect(find.text('8 or fewer cigarettes on 5 of 7 days'), findsOneWidget);
      await tap(tester, 'Easier');
      await tap(tester, 'Easier');
      expect(find.text('9 or fewer cigarettes on 4 of 7 days'), findsOneWidget);
      await tap(tester, 'Start this step');
      expect(find.text('0 of 4 days'), findsOneWidget);
      await tap(tester, 'Change');
      await tap(tester, 'Harder');
      await tap(tester, 'Start this step');
      expect(find.text('0 of 5 days'), findsOneWidget);
    });

    testWidgets('a stop day can be picked, moved and dropped', (tester) async {
      await live(baseline: 10);
      await open(tester);
      await go(tester, 'Plan');
      await tap(tester, 'Stop smoking');
      await tap(tester, 'Pick a stop day');
      // The day comes first, as elsewhere in the app.
      expect(find.text('Sun, 8 Mar'), findsOneWidget);
      await tap(tester, 'OK');
      expect(find.text('Smoke-free from 8 Mar 2026'), findsOneWidget);
      expect(find.textContaining('In 7 days'), findsOneWidget);
      expect(find.text('One small step until your stop day'), findsOneWidget);
      expect(find.text('Stay smoke-free'), findsNothing);

      await tap(tester, 'Change the day');
      await tap(tester, '2');
      await tap(tester, 'OK');
      expect(find.textContaining('That is tomorrow'), findsOneWidget);
      now = DateTime(2026, 3, 2, 9);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('Stay smoke-free'), findsOneWidget);
      expect(find.textContaining('That is tomorrow'), findsNothing);
      await tap(tester, 'Remove');
      expect(find.text('Stop smoking'), findsOneWidget);
    });

    testWidgets('asks again about stopping after four weeks', (tester) async {
      await live(baseline: 10);
      await store.acceptStep(
        const WeekStep(StepKind.limit, days: 5, target: 9),
      );
      await logged(1, 28, 9);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('Is it time to pick a day to stop?'), findsOneWidget);
      await tap(tester, 'Not yet');
      expect(find.text('Is it time to pick a day to stop?'), findsNothing);
      expect(find.text('Stop smoking'), findsOneWidget);
    });

    testWidgets('a final goal can be chosen, changed and removed', (
      tester,
    ) async {
      await live(baseline: 10);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('Your final goal'), findsOneWidget);
      await tap(tester, 'Stop smoking');
      await tap(tester, 'Smoke-free, one small step at a time');
      expect(find.text('Smoke-free'), findsOneWidget);
      expect(find.text('Stop from today'), findsNothing);
      expect(find.text('9 or fewer cigarettes on 5 of 7 days'), findsOneWidget);

      await tap(tester, 'Another goal');
      await tap(tester, 'Keep my goal');
      expect(find.text('Smoke-free'), findsOneWidget);
      await tap(tester, 'Another goal');
      await tap(tester, 'Only a few a day, for now');
      expect(find.text('3'), findsOneWidget);
      await tap(tester, 'Save');
      expect(find.text('No more than 3 a day'), findsOneWidget);
      expect(find.textContaining('A step on the way'), findsOneWidget);
      expect(
        find.textContaining('a few a day still harm the heart'),
        findsOneWidget,
      );
      expect(
        (await store.load()).plan!.finalGoal,
        const FinalGoal(GoalKind.fewer, most: 3),
      );

      // Stopping is still one tap away.
      await tap(tester, 'Stop today');
      expect(find.text('Smoke-free from 1 Mar 2026'), findsOneWidget);
      await tap(tester, 'Remove');
      expect((await store.load()).plan!.finalGoal, isNull);
    });

    testWidgets('a few a day is not the end once it is reached', (
      tester,
    ) async {
      await live(baseline: 4);
      await store.aimFor(const FinalGoal(GoalKind.fewer, most: 3));
      await logged(1, 8, 3);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.textContaining('You are there'), findsOneWidget);
      expect(find.textContaining('The next goal is none'), findsOneWidget);
      expect(find.text('2 or fewer cigarettes on 5 of 7 days'), findsOneWidget);

      await logged(9, 16, 0);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.textContaining('You are past it'), findsOneWidget);
      expect(find.textContaining('The next goal is none'), findsNothing);
      await tap(tester, 'Another goal');
      expect(find.text('Only a few a day, for now'), findsNothing);
      await tap(tester, 'Stay smoke-free');
      expect(find.text('Smoke-free'), findsOneWidget);
    });

    testWidgets('someone who has stopped is not offered to cut down', (
      tester,
    ) async {
      await live(baseline: 10);
      await store.planSmoking(PlanAction.quit);
      await logged(1, 8, 0);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.textContaining('You are there'), findsOneWidget);
      if (find.text('Another goal').evaluate().isNotEmpty) {
        await tap(tester, 'Another goal');
      }
      expect(find.text('Only a few a day, for now'), findsNothing);
      expect(find.text('Cut down over 4 weeks'), findsNothing);
    });

    testWidgets('choosing the same goal again closes the choice', (
      tester,
    ) async {
      await live(baseline: 10);
      await store.aimFor(const FinalGoal(GoalKind.fewer, most: 3));
      await open(tester);
      await go(tester, 'Plan');
      await tap(tester, 'Another goal');
      await tap(tester, 'Only a few a day, for now');
      await tap(tester, 'Save');
      expect(find.text('No more than 3 a day'), findsOneWidget);
      expect(find.text('Keep my goal'), findsNothing);
    });

    testWidgets('a non-smoker with everything in the plan has goals too', (
      tester,
    ) async {
      air.levels = {delhi.cell: 125.4};
      await live(baseline: 0);
      await store.refreshAir();
      await store.planAlso(PlanAction.mask, true);
      await store.planAlso(PlanAction.purifier, true);
      await open(tester);
      await go(tester, 'Plan');
      await tap(tester, 'Choose a goal');
      await tap(tester, 'An N95 on every bad-air day');
      expect((await store.load()).plan!.finalGoal!.kind, GoalKind.mask);
    });

    testWidgets('a goal without a day still gets the question about one', (
      tester,
    ) async {
      await live(baseline: 10);
      await store.aimFor(const FinalGoal(GoalKind.smokeFree));
      await store.acceptStep(
        const WeekStep(StepKind.limit, days: 5, target: 9),
      );
      await logged(1, 28, 9);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('Is it time to pick a day to stop?'), findsOneWidget);
      expect(find.text('Your final goal'), findsOneWidget);
      expect(find.text('Only a few a day, for now'), findsNothing);
      await tap(tester, 'Not yet');
      expect(find.text('Is it time to pick a day to stop?'), findsNothing);
      expect(find.text('Smoke-free'), findsOneWidget);
    });

    testWidgets('someone who has stopped can aim to stay there', (
      tester,
    ) async {
      await live(baseline: 4);
      await logged(1, 8, 0);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('Stop from today'), findsNothing);
      await tap(tester, 'Choose a goal');
      await tap(tester, 'Stay smoke-free');
      expect(find.text('Smoke-free'), findsOneWidget);
      expect(find.textContaining('You are there'), findsOneWidget);
    });

    testWidgets('a non-smoker picks a final goal for the air', (tester) async {
      air.levels = {delhi.cell: 125.4};
      await live(baseline: 0);
      await store.refreshAir();
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('Your final goal'), findsOneWidget);
      expect(find.textContaining('heart'), findsNothing);
      await tap(tester, 'Choose a goal');
      await tap(tester, 'An air purifier at home');
      expect(
        (await store.load()).plan!.finalGoal,
        const FinalGoal(GoalKind.purifier),
      );
      expect(find.text('Get an air purifier for home'), findsOneWidget);
      expect(find.text('Puff in 30 days'), findsOneWidget);
      expect(find.textContaining('smoke the remaining'), findsNothing);
    });

    testWidgets('the 30 days show both ways, and what to think of them', (
      tester,
    ) async {
      air.levels = {delhi.cell: 0};
      await live(baseline: 10);
      await store.refreshAir();
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('Puff in 30 days'), findsOneWidget);
      expect(
        find.text('4.3 years lost with a small step each week'),
        findsOneWidget,
      );
      expect(find.text('6.1 years if nothing changes'), findsOneWidget);
      // The rest is for who opens it.
      expect(find.byType(YearsChart), findsNothing);
      await openForecast(tester);
      expect(find.byType(YearsChart), findsOneWidget);
      expect(find.textContaining('smoke the remaining'), findsOneWidget);
      expect(
        find.textContaining('Estimate, not medical advice'),
        findsOneWidget,
      );
      expect(find.textContaining('This has moved'), findsNothing);
      await tap(tester, 'Stop smoking');
      await tap(tester, 'Stop from today');
      expect(find.text('0 years lost with your plan'), findsOneWidget);
      expect(find.textContaining('smoke the remaining'), findsNothing);
    });

    testWidgets('says when the 30 days have moved', (tester) async {
      air.levels = {delhi.cell: 0};
      await live(baseline: 10);
      await store.refreshAir();
      await logged(1, 4, 10);
      await logged(5, 10, 5);
      await open(tester);
      await go(tester, 'Plan');
      await openForecast(tester);
      expect(
        find.textContaining('This has moved. On 4 Mar it was 4.4 years'),
        findsOneWidget,
      );
    });

    testWidgets('says nothing about 30 days that stayed the same', (
      tester,
    ) async {
      air.levels = {delhi.cell: 0};
      await live(baseline: 10);
      await store.refreshAir();
      await store.planSmoking(PlanAction.quit);
      await logged(1, 3, 0);
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('0 years lost with your plan'), findsOneWidget);
      await openForecast(tester);
      expect(find.textContaining('This has moved'), findsNothing);
    });

    testWidgets('someone who hardly smokes is not told to cut down', (
      tester,
    ) async {
      await live(baseline: 1);
      await open(tester);
      await go(tester, 'Plan');
      await tap(tester, 'Stop smoking');
      expect(find.text('Stop from today'), findsOneWidget);
      expect(find.text('Cut down over 4 weeks'), findsNothing);
      expect(find.text('1 day without a cigarette'), findsOneWidget);
    });

    testWidgets('says where cutting down begins and when it ends', (
      tester,
    ) async {
      await live(baseline: 2);
      await open(tester);
      await go(tester, 'Plan');
      await tap(tester, 'Stop smoking');
      expect(
        find.text(
          'Cutting down: at most 1 a day at first, and none in the end.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('changing a step still works for who smokes no more', (
      tester,
    ) async {
      await live(baseline: 5);
      await store.acceptStep(
        const WeekStep(StepKind.limit, days: 5, target: 4),
      );
      await store.updateHabits(baseline: 0);
      await open(tester);
      await go(tester, 'Plan');
      if (find.text('Change').evaluate().isNotEmpty) {
        await tap(tester, 'Change');
      }
      expect(tester.takeException(), isNull);
      expect(find.text('Good to know'), findsOneWidget);
    });

    testWidgets('makes nothing of a step too small to see', (tester) async {
      air.levels = {delhi.cell: 0};
      await live(baseline: 0);
      await store.refreshAir();
      await open(tester);
      await go(tester, 'Plan');
      expect(find.textContaining('The same as if'), findsNothing);
    });

    for (final (size, words) in const [
      (Size(320, 568), 1.0),
      (Size(320, 568), 2.0),
      (Size(851, 393), 1.0),
      (Size(1200, 800), 1.0),
    ]) {
      testWidgets('fits in $size with text at $words', (tester) async {
        await live(baseline: 10);
        await store.acceptStep(
          const WeekStep(StepKind.laterStart, days: 5, target: 570),
        );
        await store.planSmoking(PlanAction.quit, on: dayOf(now) + 9);
        await open(tester);
        await go(tester, 'Plan');
        tester.platformDispatcher.textScaleFactorTestValue = words;
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await tap(tester, 'Change');
        expect(find.text('Keep my step'), findsOneWidget);
      });
    }

    for (final (clock24, step, cleanest, notice) in const [
      (false, '9:30 AM', '2:00 PM to 5:00 PM', '8:00 PM and 9:00 PM'),
      (true, '9:30', '14:00 to 17:00', '20:00 and 21:00'),
    ]) {
      testWidgets('says every time as a phone with '
          '${clock24 ? 24 : 12} hours does', (tester) async {
        tester.platformDispatcher.alwaysUse24HourFormatTestValue = clock24;
        now = DateTime(2026, 3, 8, 9);
        air.shape = (h) =>
            switch (DateTime.fromMillisecondsSinceEpoch(h * 3600000).hour) {
              14 || 15 || 16 => 0.4,
              _ => 1.5,
            };
        await live(baseline: 10);
        await store.acceptStep(
          const WeekStep(StepKind.laterStart, days: 5, target: 570),
        );
        await store.refreshAir();
        await open(tester);
        await go(tester, 'Plan');
        expect(
          find.text('No cigarette before $step on 5 of 7 days'),
          findsOneWidget,
        );
        expect(find.text('Cleanest air: $cleanest'), findsOneWidget);
        await go(tester, 'Settings');
        await tap(tester, 'What you are told');
        expect(find.textContaining('between $notice on days'), findsOneWidget);
      });
    }

    group('on a small phone the step is there without scrolling', () {
      Future<void> sees(WidgetTester tester, String step) async {
        await open(tester);
        tester.view.physicalSize = const Size(320, 568);
        await go(tester, 'Plan');
        final box = tester.getRect(find.text(step));
        expect(box.top, greaterThan(0));
        expect(
          box.bottom,
          lessThan(tester.getTopLeft(find.byType(NavigationBar)).dy),
        );
      }

      const nine = WeekStep(StepKind.limit, days: 5, target: 9);
      testWidgets('to start with', (tester) async {
        await live(baseline: 10);
        await sees(tester, 'Start this step');
      });
      testWidgets('while it runs', (tester) async {
        await live(baseline: 10);
        await store.acceptStep(nine);
        await store.planSmoking(PlanAction.quit, on: dayOf(now) + 9);
        await sees(tester, '0 of 5 days');
      });
      testWidgets('after a week that went well', (tester) async {
        await live(baseline: 10);
        await store.acceptStep(nine);
        await logged(1, 7, 9);
        await sees(tester, '8 or fewer cigarettes on 5 of 7 days');
      });
      testWidgets('while being asked about a stop day', (tester) async {
        await live(baseline: 10);
        await store.acceptStep(nine);
        await logged(1, 7, 12);
        await store.acceptStep(nine);
        await logged(8, 14, 12);
        await sees(tester, '10 or fewer cigarettes on 5 of 7 days');
        expect(find.text('Is it time to pick a day to stop?'), findsOneWidget);
      });
      testWidgets('for a non-smoker', (tester) async {
        air.levels = {delhi.cell: 125.4};
        await live(baseline: 0);
        await store.refreshAir();
        await sees(tester, 'Start this step');
      });
      testWidgets('after a week, beside daily protection', (tester) async {
        air.levels = {delhi.cell: 125.4};
        await live(baseline: 10);
        await store.refreshAir();
        await store.planAlso(PlanAction.mask, true);
        await store.planAlso(PlanAction.purifier, true);
        await store.acceptStep(nine);
        await logged(1, 7, 12);
        await sees(tester, '9 or fewer cigarettes on 5 of 7 days');
      });
      testWidgets('beside a goal for today', (tester) async {
        air.levels = {delhi.cell: 125.4};
        await live(baseline: 10);
        await store.refreshAir();
        await store.acceptStep(const WeekStep(StepKind.mask, days: 3));
        await store.planSmoking(PlanAction.cutDown);
        await sees(tester, '0 of 3 days');
        expect(find.text('Smoke 8 or fewer'), findsOneWidget);
      });
    });

    testWidgets('says so when there is nothing to improve', (tester) async {
      air.levels = {delhi.cell: 5};
      await live(baseline: 0);
      await store.refreshAir();
      await open(tester);
      await go(tester, 'Plan');
      expect(find.textContaining('already doing well'), findsOneWidget);
    });
  });

  group('an unusually high number of cigarettes', () {
    void hasKeyboard(WidgetTester tester) => expect(
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .widget
          .focusNode
          .hasFocus,
      isTrue,
    );

    Future<void> openTotal(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Set today’s total'));
      await tester.pumpAndSettle();
    }

    testWidgets('is asked about before it is today’s total', (tester) async {
      await live();
      await open(tester);
      await openTotal(tester);
      await type(tester, '200');
      await tap(tester, 'Save');
      expect(find.text('200 cigarettes today?'), findsOneWidget);
      expect((await store.load()).lung!.today.logged, isNull);
      await tap(tester, 'Change it');
      // The number is still there to be corrected.
      expect(find.widgetWithText(TextField, '200'), findsOneWidget);
      hasKeyboard(tester);
      await type(tester, '20');
      await tap(tester, 'Save');
      expect(find.byType(AlertDialog), findsNothing);
      expect((await store.load()).lung!.today.logged, 20);
    });

    testWidgets('is saved when it is right, also with Enter', (tester) async {
      await live();
      await open(tester);
      await openTotal(tester);
      await type(tester, '61');
      await done(tester);
      await tap(tester, 'Change it');
      hasKeyboard(tester);
      await done(tester);
      await tap(tester, 'Yes, 61');
      expect(find.byType(AlertDialog), findsNothing);
      expect((await store.load()).lung!.today.logged, 61);
    });

    testWidgets('is not saved when the question is dismissed', (tester) async {
      await live();
      await open(tester);
      await openTotal(tester);
      await type(tester, '200');
      await tap(tester, 'Save');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('200 cigarettes today?'), findsNothing);
      expect(find.text('Cigarettes smoked today'), findsOneWidget);
      expect((await store.load()).lung!.today.logged, isNull);
    });

    testWidgets('starts above 60 a day', (tester) async {
      await live();
      await open(tester);
      await openTotal(tester);
      await type(tester, '60');
      await tap(tester, 'Save');
      expect(find.byType(AlertDialog), findsNothing);
      expect((await store.load()).lung!.today.logged, 60);
    });

    testWidgets('is not asked about up to the usual amount', (tester) async {
      await live(baseline: 80);
      await open(tester);
      await openTotal(tester);
      await type(tester, '80');
      await tap(tester, 'Save');
      expect(find.byType(AlertDialog), findsNothing);
      expect((await store.load()).lung!.today.logged, 80);
    });

    testWidgets('is asked about in Settings', (tester) async {
      await live(baseline: 5);
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'Cigarettes on a typical day');
      await type(tester, '150');
      await tap(tester, 'Save');
      expect(find.text('150 cigarettes a day?'), findsOneWidget);
      expect((await store.load()).habits.baseline, 5);
      await tap(tester, 'Change it');
      await type(tester, '15');
      await tap(tester, 'Save');
      expect((await store.load()).habits.baseline, 15);
    });

    testWidgets('is asked about during setup', (tester) async {
      await toAge(tester);
      await type(tester, '30');
      await tap(tester, 'Continue');
      await tap(tester, 'Yes');
      await type(tester, '200');
      await done(tester);
      expect(find.text('200 cigarettes a day?'), findsOneWidget);
      await tap(tester, 'Change it');
      expect(find.text('Where do you breathe?'), findsNothing);
      hasKeyboard(tester);
      await tap(tester, 'Continue');
      await tap(tester, 'Yes, 200');
      expect(find.text('Where do you breathe?'), findsOneWidget);
    });

    testWidgets('is asked about after days away', (tester) async {
      await live();
      await store.load();
      now = DateTime(2026, 3, 9, 9);
      await open(tester);
      await type(tester, '120');
      await done(tester);
      expect(find.text('120 cigarettes a day?'), findsOneWidget);
      await tap(tester, 'Change it');
      expect(find.text('Welcome back'), findsOneWidget);
      hasKeyboard(tester);
      await type(tester, '12');
      await done(tester);
      expect((await store.load()).lung!.days[3].cigarettes, 12);
    });

    testWidgets('fits a phone on its side with large text', (tester) async {
      await live();
      await open(tester);
      await openTotal(tester);
      tester.view.physicalSize = const Size(640, 320);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      await type(tester, '200');
      await done(tester);
      await tap(tester, 'Yes, 200');
      expect((await store.load()).lung!.today.logged, 200);
    });

    testWidgets('is not asked about in a comparison', (tester) async {
      await live(baseline: 5);
      await open(tester);
      await go(tester, 'Trends');
      await tap(tester, 'What if?');
      await tapTip(tester, 'Type an amount');
      await type(tester, '200');
      await tap(tester, 'Save');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('200'), findsWidgets);
    });
  });

  testWidgets('after days away, asks how much was smoked', (tester) async {
    await live();
    await store.load();
    now = DateTime(2026, 3, 9, 9);
    await open(tester);
    expect(find.textContaining('Welcome back'), findsOneWidget);
    expect(find.text('Hold to log one'), findsNothing);
    await type(tester, '12');
    await tap(tester, 'Continue');
    expect(find.text('Hold to log one'), findsOneWidget);
    expect((await store.load()).lung!.days[3].cigarettes, 12);
  });

  testWidgets('Enter right after the last key answers for the days away', (
    tester,
  ) async {
    await live();
    await store.load();
    now = DateTime(2026, 3, 9, 9);
    await open(tester);
    await type(tester, '1');
    tester.testTextInput.enterText('12');
    await done(tester);
    expect((await store.load()).lung!.days[3].cigarettes, 12);
  });

  testWidgets('reopening does not wait for a slow position', (tester) async {
    await live();
    await open(tester);
    final found = Completer<void>();
    places.slow = found.future;
    now = DateTime(2026, 3, 9, 9);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    found.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('the position is looked up only while the app is open', (
    tester,
  ) async {
    await live();
    await open(tester);
    // It looks again every ten minutes.
    await tester.pump(const Duration(minutes: 11));
    final before = places.lookups;
    expect(before, greaterThan(1));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(hours: 3));
    expect(places.lookups, before);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(places.lookups, before + 1);
  });

  testWidgets('choosing a place says when the position is looked up', (
    tester,
  ) async {
    await live();
    await open(tester);
    await tap(tester, 'Delhi');
    expect(find.textContaining('only while it is open'), findsOneWidget);
  });

  group('the country of the area being followed', () {
    Place area(String? country, {double lat = 28.7}) =>
        Place(lat: lat, lon: 77.2, label: 'Your area', country: country);

    Future<void> liveIn(Place place) => store.completeOnboarding(
      lungName: 'Puff',
      age: 30,
      baseline: 5,
      place: place,
    );

    testWidgets('is put right when it was saved wrong', (tester) async {
      air.levels = {area(null).cell: 22};
      await liveIn(area('US'));
      places.here = area('IN');
      await open(tester);
      expect(find.textContaining('AQI 37'), findsOneWidget); // NAQI, not US 75
      await go(tester, 'Plan');
      expect(find.textContaining('1800-11-2356'), findsOneWidget);
    });

    testWidgets('is kept when it cannot be looked up after a move', (
      tester,
    ) async {
      final moved = area(null, lat: 28.4);
      air.levels = {area(null).cell: 22, moved.cell: 22};
      await liveIn(area('IN'));
      places.here = moved;
      await open(tester);
      final s = await store.load();
      expect(s.place!.cell, moved.cell);
      expect(s.place!.country, 'IN');
      expect(s.aqiScale, AqiScale.india);
    });
  });

  testWidgets('a death shows the memorial, then a new lung can be named', (
    tester,
  ) async {
    air.levels = {delhi.cell: 0};
    await live(baseline: 60);
    await store.load();
    now = DateTime(2026, 5, 29, 9);
    await store.answerCatchUp(60);
    await open(tester);
    expect(find.text('Puff has died'), findsOneWidget);
    expect(find.textContaining('crisis'), findsOneWidget);
    expect(find.textContaining('60'), findsWidgets);
    // The memorial comes first, alone.
    expect(find.byType(TextField), findsNothing);
    await tap(tester, 'Continue');
    await type(tester, 'Second Wind');
    await tap(tester, 'Start again');
    expect(find.text('Today Second Wind has breathed'), findsOneWidget);
    expect(find.text('Hold to log one'), findsOneWidget);
  });

  testWidgets('Enter right after the last key names the new lung', (
    tester,
  ) async {
    air.levels = {delhi.cell: 0};
    await live(baseline: 60);
    await store.load();
    now = DateTime(2026, 5, 29, 9);
    await store.answerCatchUp(60);
    await open(tester);
    await tap(tester, 'Continue');
    await tester.ensureVisible(find.byType(TextField));
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('Second Wind');
    await done(tester);
    expect(find.text('Today Second Wind has breathed'), findsOneWidget);
  });

  group('selling lungs', () {
    late FakeShop till;
    setUp(() {
      shop = till = FakeShop(cloud.server, () => now);
      store = AppStore(
        db: db,
        clock: () => now,
        air: air,
        loadLand: () async => land,
        sells: true,
      );
    });

    Future<void> toTrial(WidgetTester tester) async {
      await toAge(tester);
      await type(tester, '30');
      await tap(tester, 'Continue');
      await tap(tester, 'Yes');
      await type(tester, '5');
      await tap(tester, 'Continue');
      await tap(tester, 'Use my location');
    }

    /// Seven days and a night after its birth.
    Future<void> pause(WidgetTester tester) async {
      await live(baseline: 0);
      now = now.add(const Duration(days: 8));
      await open(tester);
    }

    Future<void> die(DeathCause cause) async {
      now = now.add(const Duration(days: 1));
      await letDie(db, (await store.load()).lung!, cause, at: now);
    }

    testWidgets('the free days start after their terms', (tester) async {
      await toTrial(tester);
      expect(find.text('7 days free'), findsOneWidget);
      expect(find.textContaining('pauses until you buy it'), findsOneWidget);
      expect(find.textContaining('₹200, once'), findsOneWidget);
      expect(find.textContaining('the next one costs ₹400'), findsOneWidget);
      expect((await store.load()).phase, AppPhase.onboarding);
      await tap(tester, 'Start 7 free days');
      await tap(tester, 'Turn on reminders');
      expect(find.text('Today FeFu has breathed'), findsOneWidget);
      expect(till.trials, 1);
      await go(tester, 'Settings');
      expect(
        find.text('Free until 8 Mar, 9:00 AM. Then it pauses until you buy it'),
        findsOneWidget,
      );
    });

    testWidgets('free days that the store does not confirm do not start', (
      tester,
    ) async {
      till.agrees = false;
      await toTrial(tester);
      await tap(tester, 'Start 7 free days');
      expect(find.textContaining('have not started'), findsOneWidget);
      expect((await store.load()).phase, AppPhase.onboarding);
    });

    testWidgets('without the store the free days still start', (tester) async {
      till.offline = true;
      await toTrial(tester);
      expect(find.textContaining('cannot be reached now'), findsOneWidget);
      till.offline = false;
      await tap(tester, 'Try again');
      expect(find.textContaining('₹200, once'), findsOneWidget);
      till.offline = true;
      await tap(tester, 'Start 7 free days');
      await tap(tester, 'Not now');
      expect((await store.load()).owned.trialEnd, DateTime(2026, 3, 8, 9));
    });

    testWidgets('after a new install, a purchase is brought back first', (
      tester,
    ) async {
      final claim = cloud.server.pay(LungItem.first, now);
      till.claims.add(claim);
      await toTrial(tester);
      await tap(tester, 'Restore purchase');
      expect(find.text('Your purchase is back'), findsOneWidget);
      expect(find.textContaining('sign in with Google'), findsOneWidget);
      await tap(tester, 'Continue');
      await tap(tester, 'Not now');
      expect((await store.load()).owned.isBought, isTrue);
      expect(till.trials, 0);
    });

    testWidgets('nothing on the home screen asks for money in the free days', (
      tester,
    ) async {
      await live();
      await open(tester);
      expect(find.textContaining('₹'), findsNothing);
      expect(find.textContaining('uy'), findsNothing);
      expect(find.textContaining('free'), findsNothing);
    });

    testWidgets('a paused lung stands still, and buying lets it go on', (
      tester,
    ) async {
      await pause(tester);
      expect(find.text('Puff is paused'), findsOneWidget);
      expect(find.textContaining('₹'), findsNothing);
      await hold(tester);
      expect(find.text('1 smoked'), findsOneWidget);
      await tap(tester, 'See options');
      expect(find.text('₹200, once'), findsOneWidget);
      expect(find.textContaining('the next one costs ₹400'), findsOneWidget);
      await tap(tester, 'Buy for ₹200');
      expect(till.asked, [LungItem.first]);
      expect(find.textContaining('Puff is yours'), findsOneWidget);
      expect(find.text('Puff is paused'), findsNothing);
      expect(find.text('Today Puff has breathed'), findsOneWidget);
      expect(till.finished, hasLength(1));
      await go(tester, 'Settings');
      expect(find.text('Yours, as long as it lives'), findsOneWidget);
      expect(find.text('₹400'), findsOneWidget);
    });

    for (final (size, words) in const [
      (Size(320, 568), 2.0),
      (Size(568, 320), 1.0),
      (Size(568, 320), 2.0),
      (Size(640, 360), 1.3),
    ]) {
      testWidgets('home fits in $size with text at $words, with a paused lung '
          'and with none', (tester) async {
        Future<void> look(String button) async {
          tester.platformDispatcher.textScaleFactorTestValue = words;
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text(button));
          await tester.pumpAndSettle();
          expect(find.text(button).hitTestable(), findsOneWidget);
        }

        await pause(tester);
        await look('See options');
        await tap(tester, 'See options');
        await tap(tester, 'Buy for ₹200');
        await die(DeathCause.crisis);
        await open(tester);
        await tap(tester, 'Continue');
        await tap(tester, 'Not now');
        await look('New lung');
      });
    }

    testWidgets('going back from the store costs nothing', (tester) async {
      await pause(tester);
      await tap(tester, 'See options');
      till.next = Payment.cancelled;
      await tap(tester, 'Buy for ₹200');
      expect(find.text('Nothing was paid.'), findsOneWidget);
      till.next = Payment.failed;
      await tap(tester, 'Buy for ₹200');
      expect(find.textContaining('did not go through'), findsOneWidget);
      await tap(tester, 'Not now');
      expect(find.text('Puff is paused'), findsOneWidget);
    });

    testWidgets('no money is taken while our server cannot be reached', (
      tester,
    ) async {
      await pause(tester);
      await tap(tester, 'See options');
      cloud.offline = true;
      await tap(tester, 'Buy for ₹200');
      expect(find.textContaining('This needs a connection'), findsOneWidget);
      expect(till.asked, isEmpty);
      // Nor while the server could not check the payment.
      cloud.offline = false;
      cloud.server.broken.add('store');
      await tap(tester, 'Buy for ₹200');
      expect(find.textContaining('This needs a connection'), findsOneWidget);
      expect(till.asked, isEmpty);
    });

    testWidgets('nobody pays another price than the one they saw', (
      tester,
    ) async {
      await pause(tester);
      await tap(tester, 'See options');
      // From before, with a lung that has died since.
      final claim = cloud.server.pay(LungItem.first, now);
      cloud.server.spend(claim);
      till.claims.add(claim);
      await tap(tester, 'Buy for ₹200');
      expect(find.textContaining('the price is another one'), findsOneWidget);
      expect(till.asked, isEmpty);
      expect(find.text('₹400, once'), findsOneWidget);
    });

    testWidgets('a slow payment unlocks the lung when it arrives', (
      tester,
    ) async {
      await pause(tester);
      await tap(tester, 'See options');
      till.next = Payment.waiting;
      await tap(tester, 'Buy for ₹200');
      expect(find.textContaining('do not pay again'), findsOneWidget);
      await tap(tester, 'Not now');
      till.payLate();
      await tester.pumpAndSettle();
      expect(find.text('Puff is paused'), findsNothing);
    });

    testWidgets('a payment from before the app was closed is found', (
      tester,
    ) async {
      await pause(tester);
      await tap(tester, 'See options');
      till.next = Payment.waiting;
      await tap(tester, 'Buy for ₹200');
      till.claims.add(cloud.server.pay(LungItem.first, now));
      await open(tester);
      expect(find.text('Puff is paused'), findsNothing);
      // And it is not paid a second time.
      expect(till.asked, hasLength(1));
    });

    testWidgets('a payment that our server does not find stays open', (
      tester,
    ) async {
      await live();
      till.claims.addAll([
        cloud.server.pay(LungItem.first, now),
        const StoreClaim(store: 'apple', item: LungItem.later, token: 'odd'),
      ]);
      await open(tester);
      expect(till.finished, {'token0'});
    });

    testWidgets('closing the page while restoring is fine', (tester) async {
      await pause(tester);
      await tap(tester, 'See options');
      till.claims.add(cloud.server.pay(LungItem.first, now));
      final answer = Completer<void>();
      cloud.slow = answer.future;
      await tester.ensureVisible(find.text('Restore purchase'));
      await tester.pump();
      await tester.tap(find.text('Restore purchase'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      answer.complete();
      await tester.pumpAndSettle();
      expect(find.text('Your purchase is here.'), findsOneWidget);
      expect(find.text('Puff is paused'), findsNothing);
    });

    testWidgets('a refund pauses the lung and says why', (tester) async {
      await live(baseline: 0);
      final claim = cloud.server.pay(LungItem.first, now);
      till.claims.add(claim);
      await open(tester);
      await go(tester, 'Settings');
      expect(find.text('Yours, as long as it lives'), findsOneWidget);
      cloud.server.refund(claim);
      now = now.add(const Duration(days: 9));
      await open(tester);
      await tap(tester, 'See options');
      expect(find.textContaining('was given back'), findsOneWidget);
      expect(find.text('₹200, once'), findsOneWidget);
    });

    testWidgets('after a crisis comes the memorial, and then the price', (
      tester,
    ) async {
      await live(baseline: 0);
      till.claims.add(cloud.server.pay(LungItem.first, now));
      await open(tester);
      now = now.add(const Duration(days: 40));
      await die(DeathCause.crisis);
      await open(tester);
      expect(find.text('Puff has died'), findsOneWidget);
      expect(find.textContaining('₹'), findsNothing);
      await tap(tester, 'Continue');
      expect(find.text('Puff has died'), findsNothing);
      expect(find.text('₹400, once'), findsOneWidget);
      await tap(tester, 'Buy for ₹400');
      expect(till.asked, [LungItem.second]);
      await type(tester, 'Second Wind');
      await tap(tester, 'Start again');
      expect(find.text('Today Second Wind has breathed'), findsOneWidget);
      expect((await store.load()).owned.isBought, isTrue);
    });

    /// Someone else has paid for a gift. Gives its payment and its code.
    Future<(StoreClaim, String)> gift() async {
      final claim = cloud.server.pay(LungItem.gift, now);
      final giver = FakeCloud(cloud.server, () => now);
      await giver.connect();
      final answer = await giver.settlePurchases([claim], [], take: false);
      return (claim, answer.gifts.last.code);
    }

    /// The link on the page of a gift.
    Future<void> openLink(WidgetTester tester, String code) async {
      final message = const JSONMethodCodec().encodeMethodCall(
        MethodCall('pushRouteInformation', {
          'location': 'fefu://app/gift?code=$code',
          'state': null,
        }),
      );
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/navigation',
        message,
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a gift is bought, made into a card and sent', (tester) async {
      webAddress = 'https://fefu.example';
      await live();
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'Gift a lung');
      expect(find.text('₹200, once'), findsOneWidget);
      expect(find.textContaining('has not bought a lung or used'), findsOne);
      expect(find.textContaining('A lung can die'), findsOneWidget);
      await tap(tester, 'Buy for ₹200');
      expect(till.asked, [LungItem.gift]);
      expect(till.finished, hasLength(1));
      expect(find.text('GAVE-AWAY-0000'), findsOneWidget);
      // Nothing about the giver or their lung.
      expect(find.textContaining('Puff'), findsNothing);

      await tap(tester, 'Sprout');
      await type(tester, 'Breathe well, Mia!');
      expect(find.text('Breathe well, Mia!'), findsNWidgets(2));
      await tester.runAsync(() async {
        await tester.tap(find.text('Send'));
        while (pictures.shared.isEmpty) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
      expect(
        pictures.texts.single,
        contains('https://fefu.example/gift/#GAVE-AWAY-0000'),
      );
      expect(pictures.texts.single, isNot(contains('Mia')));
      final kept = [
        for (final r in await store.records()) r.payload,
        for (final r in cloud.rows.values) r.payload,
      ];
      expect(kept.where((p) => p.contains('Mia')), isEmpty);

      await tapTip(tester, 'Close');
      expect(find.text('Not used yet'), findsOneWidget);
      // Paying for others changes nothing for oneself.
      expect((await store.load()).owned.trialEnd, isNotNull);
      await tapTip(tester, 'Close');
      expect(find.text('1 not used yet'), findsOneWidget);
    });

    testWidgets('a gift that was paid when the app closed is not paid twice', (
      tester,
    ) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'Gift a lung');
      till.next = Payment.waiting;
      await tap(tester, 'Buy for ₹200');
      expect(find.textContaining('do not pay again'), findsOneWidget);
      till
        ..claims.add(cloud.server.pay(LungItem.gift, now))
        ..next = Payment.paid;
      await tap(tester, 'Buy for ₹200');
      expect(till.asked, hasLength(1));
      expect(find.text('Your gift card'), findsOneWidget);
      await tapTip(tester, 'Close');
      expect(find.textContaining('Nothing was paid now'), findsOneWidget);
    });

    testWidgets('no gift is sold without the server, or without its price', (
      tester,
    ) async {
      await live();
      till.sellsGifts = false;
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'Gift a lung');
      expect(find.textContaining('cannot be reached now'), findsOneWidget);
      till.sellsGifts = true;
      await tap(tester, 'Try again');
      cloud.offline = true;
      await tap(tester, 'Buy for ₹200');
      expect(find.textContaining('This needs a connection'), findsOneWidget);
      expect(till.asked, isEmpty);
    });

    testWidgets('the giver sees that a gift was used or refunded', (
      tester,
    ) async {
      await live();
      final claims = [
        cloud.server.pay(LungItem.gift, now),
        cloud.server.pay(LungItem.gift, now),
      ];
      till.claims.addAll(claims);
      await open(tester);
      final other = FakeCloud(cloud.server, () => now);
      await other.connect();
      final code = (await store.load()).gifts.first.code;
      await other.settlePurchases([], [], take: false, code: code);
      cloud.server.refund(claims.last);
      await go(tester, 'Settings');
      await tap(tester, 'Gift a lung');
      expect(find.text('Used'), findsOneWidget);
      expect(find.text('Refunded'), findsOneWidget);
      expect(find.text('Send'), findsNothing);
    });

    testWidgets('a paused lung goes on with a gift', (tester) async {
      final (_, code) = await gift();
      await pause(tester);
      await tap(tester, 'See options');
      await tap(tester, 'I have a gift code');
      await type(tester, 'nonsense');
      await tap(tester, 'Use the code');
      expect(find.textContaining('no such code'), findsOneWidget);
      cloud.offline = true;
      await type(tester, code);
      await tap(tester, 'Use the code');
      expect(find.textContaining('needs a connection'), findsOneWidget);
      cloud.offline = false;
      // It works without the store on this phone.
      till.offline = true;
      await tap(tester, 'Use the code');
      expect(find.text('Puff is yours'), findsOneWidget);
      expect(find.text('0WNC-0DE0-0000'), findsOneWidget);
      await tap(tester, 'Done');
      expect(find.text('Puff is paused'), findsNothing);
      expect(find.text('Today Puff has breathed'), findsOneWidget);
      await go(tester, 'Settings');
      expect(find.text('0WNC-0DE0-0000'), findsOneWidget);
      expect(find.text('Use a gift code'), findsNothing);
      await tap(tester, 'Delete my data');
      expect(find.textContaining('0WNC-0DE0-0000.'), findsOneWidget);
    });

    testWidgets('the link of a used gift does not call it unused', (
      tester,
    ) async {
      final (_, code) = await gift();
      await live(baseline: 0);
      await open(tester);
      await openLink(tester, code);
      await tap(tester, 'Use the code');
      await tap(tester, 'Done');
      await openLink(tester, code);
      expect(find.textContaining('Your gift is in use'), findsOneWidget);
      expect(find.textContaining('still unused'), findsNothing);
    });

    testWidgets('a gift that waits for its money does not stop a lung', (
      tester,
    ) async {
      await pause(tester);
      till.claims.add(
        const StoreClaim(store: 'google', item: LungItem.gift, token: 'slow'),
      );
      await tap(tester, 'See options');
      await tester.tap(find.textContaining('Buy').last);
      await tester.pumpAndSettle();
      expect(till.asked, [LungItem.first]);
    });

    testWidgets('someone who cannot use a gift is told why', (tester) async {
      final (claim, code) = await gift();
      await pause(tester);
      final other = FakeCloud(cloud.server, () => now);
      await other.connect();
      await openLink(tester, code);
      await other.settlePurchases([], [], take: false, code: code);
      await tap(tester, 'Use the code');
      expect(find.textContaining('was used already'), findsOneWidget);

      final (back, second) = await gift();
      cloud.server.refund(back);
      await type(tester, second);
      await tap(tester, 'Use the code');
      expect(find.textContaining('was paid back'), findsOneWidget);

      final (_, third) = await gift();
      till.claims.add(cloud.server.pay(LungItem.first, now));
      await type(tester, third);
      await tap(tester, 'Use the code');
      expect(find.textContaining('you can pass it on'), findsOneWidget);
      expect(claim.item, LungItem.gift);
    });

    testWidgets('a link waits until a new user has set up', (tester) async {
      final (_, code) = await gift();
      await open(tester);
      await openLink(tester, code);
      expect(find.text('I understand'), findsOneWidget);
      await tap(tester, 'I understand');
      await type(tester, '30');
      await tap(tester, 'Continue');
      await tap(tester, 'No');
      await tap(tester, 'Use my location');
      expect(find.textContaining('Got a lung as a gift?'), findsOneWidget);
      await tap(tester, 'Start 7 free days');
      await tap(tester, 'Not now');
      expect(find.text('Use a gift code'), findsOneWidget);
      expect(find.text(code), findsOneWidget);
      await tap(tester, 'Use the code');
      expect(find.text('FeFu is yours'), findsOneWidget);
      await tap(tester, 'Done');
      expect(find.text('Today FeFu has breathed'), findsOneWidget);
    });

    testWidgets('after a death in the free days, a gift gives a new lung', (
      tester,
    ) async {
      final (_, code) = await gift();
      await live(baseline: 0);
      await die(DeathCause.crisis);
      await open(tester);
      await openLink(tester, code);
      await tap(tester, 'Use the code');
      expect(find.text('A new lung is ready'), findsOneWidget);
      await tap(tester, 'Name it');
      await type(tester, 'Second Wind');
      await tap(tester, 'Start again');
      expect(find.text('Today Second Wind has breathed'), findsOneWidget);
      expect((await store.load()).owned.isGift, isTrue);
    });

    testWidgets('a gift that was given back does not blame its receiver', (
      tester,
    ) async {
      final (claim, code) = await gift();
      await live(baseline: 0);
      await open(tester);
      await openLink(tester, code);
      await tap(tester, 'Use the code');
      await tap(tester, 'Done');
      cloud.server.refund(claim);
      now = now.add(const Duration(days: 9));
      await open(tester);
      await tap(tester, 'See options');
      expect(find.textContaining('You did nothing wrong'), findsOneWidget);
      expect(find.text('I have a gift code'), findsOneWidget);
    });

    testWidgets('after "Not now" all that is free still works', (tester) async {
      await live();
      till.claims.add(cloud.server.pay(LungItem.first, now));
      await open(tester);
      now = now.add(const Duration(days: 40));
      await die(DeathCause.crisis);
      await open(tester);
      await tap(tester, 'Continue');
      await tap(tester, 'Not now');
      expect(find.text('No lung for now'), findsOneWidget);
      final card = find.ancestor(
        of: find.text('No lung for now'),
        matching: find.byType(Card),
      );
      expect(tester.getSize(card).height, lessThan(120));
      expect(find.textContaining('AQI'), findsOneWidget);
      await hold(tester);
      expect(find.text('1 smoked'), findsOneWidget);
      // The question about what set it off.
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tap(tester, 'I want to smoke');
      expect(find.text('Glad you’re here.'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await go(tester, 'Plan');
      expect(find.text('Help with stopping'), findsOneWidget);
      await go(tester, 'Trends');
      expect(find.textContaining('Puff, reached'), findsOneWidget);
      await go(tester, 'Settings');
      expect(find.text('Export my data'), findsOneWidget);
      expect(find.text('Delete my data'), findsOneWidget);
      // Later, for the same price.
      now = now.add(const Duration(days: 60));
      await open(tester);
      await tap(tester, 'New lung');
      expect(find.text('₹400, once'), findsOneWidget);
    });

    testWidgets('after old age a new lung starts without the store', (
      tester,
    ) async {
      await live(baseline: 0);
      till.claims.add(cloud.server.pay(LungItem.first, now));
      await open(tester);
      now = now.add(const Duration(days: 40));
      await die(DeathCause.lifespan);
      await open(tester);
      await tap(tester, 'Continue');
      expect(find.textContaining('nothing more to pay'), findsOneWidget);
      await type(tester, 'Second Wind');
      await tap(tester, 'Start again');
      expect(find.text('Today Second Wind has breathed'), findsOneWidget);
      expect(till.asked, isEmpty);
    });

    testWidgets('from the fourth on, the price no longer goes up', (
      tester,
    ) async {
      await live(baseline: 0);
      for (final item in [LungItem.first, LungItem.second, LungItem.third]) {
        till.claims.add(cloud.server.pay(item, now));
      }
      await open(tester);
      await go(tester, 'Settings');
      expect(find.text('₹1,500'), findsOneWidget);
      expect(find.textContaining('no longer goes up'), findsOneWidget);
    });

    testWidgets('deleting says what stays about a purchase', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'Delete my data');
      expect(
        find.textContaining('What you have paid stays with Google Play'),
        findsOneWidget,
      );
    });

    testWidgets('fits a small phone with large text', (tester) async {
      await pause(tester);
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tap(tester, 'See options');
      expect(tester.takeException(), isNull);
      await tap(tester, 'Not now');
      await go(tester, 'Settings');
      expect(tester.takeException(), isNull);
    });
  });

  group('the widget outside the app', () {
    testWidgets('changes with every cigarette logged and taken back', (
      tester,
    ) async {
      await live();
      await open(tester);
      final before = homeWidget.shown!.breathedToday;
      await hold(tester);
      expect(homeWidget.shown!.breathedToday, before + 1);
      await tester.tap(find.byTooltip('Undo the last one'));
      await tester.pumpAndSettle();
      expect(homeWidget.shown!.breathedToday, before);
    });

    testWidgets('hears that there is no lung, too', (tester) async {
      await open(tester);
      expect(homeWidget.shown?.phase, AppPhase.onboarding);
    });

    testWidgets('does not wait for the position, which is slow', (
      tester,
    ) async {
      await live();
      final found = Completer<void>();
      places.slow = found.future;
      await open(tester);
      expect(homeWidget.shown?.phase, AppPhase.alive);
      found.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('is not asked about once the day it showed is over', (
      tester,
    ) async {
      await live();
      await open(tester);
      await hold(tester);
      now = DateTime(2026, 3, 2, 0, 5);
      await tap(tester, '1 smoked');
      await type(tester, '9');
      await tap(tester, 'Save');
      final days = (await store.load()).lung!.days;
      expect([for (final d in days) d.logged], [1, null]);
    });

    testWidgets('a total typed over midnight is not for the new day', (
      tester,
    ) async {
      await live();
      now = DateTime(2026, 3, 1, 23, 59);
      await open(tester);
      await tap(tester, '0 smoked');
      await type(tester, '9');
      now = DateTime(2026, 3, 2, 0, 1);
      // The screen behind shows the new day by then.
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await tap(tester, 'Save');
      expect((await store.load()).today!.logged, isNull);
    });

    testWidgets('never stops the app when it fails', (tester) async {
      homeWidget.broken = true;
      await live();
      await open(tester);
      await hold(tester);
      expect(find.text('1 smoked'), findsOneWidget);
      expect(reminders.planned, isNotEmpty);
    });

    for (final screen in ['Settings', 'Plan', 'Lung and background']) {
      testWidgets('opens Home from $screen', (tester) async {
        await live();
        await open(tester);
        await go(tester, screen);
        expect(find.bySemanticsLabel('Log one cigarette'), findsNothing);
        // What Android sends when the widget is tapped.
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.navigation.name,
          SystemChannels.navigation.codec.encodeMethodCall(
            const MethodCall('pushRouteInformation', {'location': 'fefu:///'}),
          ),
          (_) {},
        );
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Log one cigarette'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('leads to the questions when they come first', (tester) async {
      await live();
      await store.load();
      now = now.add(const Duration(days: 5));
      tester.platformDispatcher.defaultRouteNameTestValue = 'fefu:///';
      await open(tester);
      expect(find.bySemanticsLabel('Log one cigarette'), findsNothing);
      await store.answerCatchUp(5);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Log one cigarette'), findsOneWidget);
    });
  });

  group('trends and settings', () {
    testWidgets('the back button first lowers the sheet', (tester) async {
      await live();
      await open(tester);
      double top() =>
          tester.getTopLeft(find.byTooltip(RegExp('(More|Less) about'))).dy;
      final low = top();
      await tester.tap(find.byTooltip(RegExp('More about')));
      await tester.pumpAndSettle();
      expect(top(), lessThan(low - 100));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(top(), low);
      // And it is down after another screen.
      await go(tester, 'Trends');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(top(), low);
    });

    testWidgets('a screen reader hears the sheet and not what it covers', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await live();
      await open(tester);
      SemanticsFinder button(String name) => find.semantics.byPredicate(
        (node) =>
            node.label == name &&
            node.getSemanticsData().hasAction(SemanticsAction.tap),
        describeMatch: (_) => 'button "$name"',
      );
      expect(button('Log one cigarette'), findsOne);
      expect(button('More about Puff'), findsOne);
      await tester.tap(find.byTooltip('More about Puff'));
      await tester.pumpAndSettle();
      expect(button('Less about Puff'), findsOne);
      for (final covered in const ['Log one cigarette', 'Plan']) {
        expect(button(covered), findsNothing);
      }
      // Nor does the keyboard get there.
      final log = Focus.of(tester.element(find.byIcon(Icons.smoking_rooms)));
      expect(log.canRequestFocus, isFalse);
      await tester.tap(find.byTooltip('Less about Puff'));
      await tester.pumpAndSettle();
      expect(button('Log one cigarette'), findsOne);
      semantics.dispose();
    });

    testWidgets('back leaves the app after turning with the sheet up', (
      tester,
    ) async {
      await live();
      await open(tester);
      await tester.tap(find.byTooltip(RegExp('More about')));
      await tester.pumpAndSettle();
      expect(find.byTooltip(RegExp('Less about')), findsOneWidget);
      tester.view.physicalSize = const Size(900, 400);
      await tester.pumpAndSettle();
      final around = find.ancestor(
        of: find.bySemanticsLabel('Log one cigarette'),
        matching: find.byWidgetPredicate((w) => w is PopScope),
      );
      expect([
        for (final p in tester.widgetList<PopScope>(around)) p.canPop,
      ], everyElement(isTrue));
    });

    testWidgets('the page that was reloaded opens again', (tester) async {
      await live();
      tester.platformDispatcher.defaultRouteNameTestValue = '/trends';
      await open(tester);
      expect(find.textContaining('Today is not over yet'), findsOneWidget);
    });

    testWidgets('there is no page for a new lung while this one lives', (
      tester,
    ) async {
      await live();
      tester.platformDispatcher.defaultRouteNameTestValue = '/new-lung';
      await open(tester);
      expect(find.bySemanticsLabel('Log one cigarette'), findsOneWidget);
    });

    testWidgets('milestones show the latest first, and all when asked', (
      tester,
    ) async {
      await live();
      for (var day = 1; day <= 31; day++) {
        now = DateTime(2026, 3, day, 21);
        await store.setTodayTotal(0);
        await store.load();
      }
      now = DateTime(2026, 4, 1, 9);
      await open(tester);
      await go(tester, 'Trends');
      final all = (await store.load()).milestones.length;
      expect(all, greaterThan(3));
      final shares = find.byTooltip('Share');
      expect(shares, findsNWidgets(3));
      await tap(tester, 'Show all $all milestones');
      expect(shares, findsNWidgets(all));
    });

    testWidgets('new records are sent as the user leaves', (tester) async {
      await live();
      await open(tester);
      await hold(tester);
      await tester.pumpAndSettle();
      final before = cloud.asked.length;
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pumpAndSettle();
      expect(await store.hasUnsent(), isFalse);
      expect(cloud.asked.length, greaterThan(before));
      // Nothing new, nothing sent.
      final sent = cloud.asked.length;
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pumpAndSettle();
      expect(cloud.asked.length, sent);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    });

    testWidgets('trends list the days and past lungs', (tester) async {
      air.levels = {delhi.cell: 0};
      await live(baseline: 60);
      await store.load();
      now = DateTime(2026, 5, 29, 9);
      await store.answerCatchUp(60);
      await store.refreshAir();
      await store.load();
      await store.startNewLung('Second Wind');
      now = DateTime(2026, 5, 31, 12);
      await open(tester);
      await go(tester, 'Trends');
      await tap(tester, 'Show as table');
      expect(find.text('29 May'), findsOneWidget);
      expect(find.text('30 May'), findsOneWidget);
      expect(find.text('Memorial wall'), findsOneWidget);
      expect(find.textContaining('Puff'), findsOneWidget);
    });

    testWidgets('whole counts have no decimals', (tester) async {
      await live();
      await store.setTodayTotal(0);
      await open(tester);
      await go(tester, 'Trends');
      expect(
        find.text('Today so far: 0 smoked and 0.4 from the air'),
        findsOneWidget,
      );
    });

    testWidgets('an estimated amount is not shown as smoked', (tester) async {
      await live(baseline: 8);
      now = DateTime(2026, 3, 1, 21);
      await open(tester);
      expect(find.text('0 smoked'), findsOneWidget);
      await go(tester, 'Trends');
      expect(
        find.textContaining(' smoked (your usual amount) and '),
        findsOneWidget,
      );
      await tap(tester, 'Show as table');
      expect(find.textContaining('≈ '), findsOneWidget);
    });

    testWidgets('large text does not cut off the top of a chart', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await live();
      await open(tester);
      await go(tester, 'Trends');
      final chart = find.byType(DrawnIn).first;
      final clip = find.descendant(of: chart, matching: find.byType(ClipRect));
      final seen = tester
          .widget<ClipRect>(clip.first)
          .clipper!
          .getClip(tester.getSize(clip.first))
          .shift(tester.getTopLeft(clip.first));
      final labels = find.descendant(of: chart, matching: find.byType(Text));
      for (final label in labels.evaluate()) {
        final box = label.renderObject! as RenderBox;
        final top = box.localToGlobal(Offset.zero).dy;
        expect(top, greaterThanOrEqualTo(seen.top));
      }
    });

    testWidgets('trends say that today is not over yet', (tester) async {
      await live();
      now = DateTime(2026, 3, 2, 9);
      await open(tester);
      await go(tester, 'Trends');
      expect(find.text('Last 2 days. Today is not over yet.'), findsOneWidget);
      await tap(tester, 'Show as table');
      expect(find.text('1 Mar'), findsOneWidget);
      expect(find.text('Today so far'), findsOneWidget);
      expect(find.text('2 Mar'), findsNothing);
    });

    for (final (size, last) in const [
      (Size(320, 568), 'handle'),
      (Size(400, 900), 'figures'),
    ]) {
      testWidgets('the sheet’s $last can be seen above the system’s bar on '
          '${size.width.round()} by ${size.height.round()}', (tester) async {
        const bar = FakeViewPadding(top: 24, bottom: 34);
        tester.view.padding = bar;
        tester.view.viewPadding = bar;
        await live();
        await open(tester);
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        final shown = last == 'handle'
            ? find.byTooltip('More about Puff')
            : find.text('Estimate, not medical advice');
        expect(
          tester.getRect(shown).bottom,
          lessThanOrEqualTo(size.height - bar.bottom),
        );
      });
    }

    for (final size in const [Size(320, 568), Size(400, 900)]) {
      testWidgets('the raised sheet leaves no gap for the system’s bar on '
          '${size.width.round()} by ${size.height.round()}', (tester) async {
        /// How far the link to Trends is below the sheet's handle.
        Future<double> depth(FakeViewPadding bar) async {
          await open(tester);
          tester.view.physicalSize = size;
          tester.view.padding = bar;
          tester.view.viewPadding = bar;
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('More about Puff'));
          await tester.pumpAndSettle();
          return tester.getTopLeft(find.text('Trends')).dy -
              tester.getBottomLeft(find.byTooltip('Less about Puff')).dy;
        }

        await live();
        final plain = await depth(FakeViewPadding.zero);
        expect(await depth(const FakeViewPadding(top: 50, bottom: 34)), plain);
      });
    }

    testWidgets('chart labels stay whole at the largest text size', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await live();
      await store.planSmoking(PlanAction.quit); // Plan draws it only then.
      await open(tester);
      for (final screen in ['Trends', 'Plan']) {
        await go(tester, screen);
        if (screen == 'Plan') await openForecast(tester);
        final labels = screen == 'Trends'
            ? find.text('100')
            : find.descendant(
                of: find.byType(YearsChart),
                matching: find.byType(Text),
              );
        expect(labels, findsWidgets);
        for (final label in labels.evaluate()) {
          // One line of 12 point text at double size.
          expect(label.size!.height, lessThan(40));
        }
      }
    });

    testWidgets('changing habits and the AQI scale takes effect', (
      tester,
    ) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'Cigarettes on a typical day');
      await type(tester, '2');
      await tap(tester, 'Save');
      await tap(tester, 'Home has an air purifier');
      await tap(tester, 'AQI scale');
      await tap(tester, 'US');
      final s = await store.load();
      expect(s.habits.baseline, 2);
      expect(s.habits.purifier, isTrue);
      expect(s.aqiScale, AqiScale.us);
      await go(tester, 'Lung');
      expect(find.textContaining('AQI 75'), findsOneWidget); // US at 22 µg/m³
    });

    group('money saved', () {
      Finder field(String label) => find.widgetWithText(TextField, label);

      Future<void> enter(
        WidgetTester tester,
        String price,
        String cigarettes,
      ) async {
        await tester.enterText(field('Price'), price);
        await tester.enterText(field('Cigarettes in a pack'), cigarettes);
        await tester.pumpAndSettle();
      }

      testWidgets('starts with a price from Settings', (tester) async {
        await live(baseline: 10);
        for (var day = 2; day <= 4; day++) {
          now = DateTime(2026, 3, day, 22);
          await store.setTodayTotal(4);
        }
        now = DateTime(2026, 3, 5, 9);
        await open(tester);
        await go(tester, 'Trends');
        expect(find.text('Add the price of a pack to see it'), findsOneWidget);
        await go(tester, 'Settings');
        await tap(tester, 'Price of a pack');
        // From Delhi.
        expect(find.text('Indian Rupee (₹)'), findsOneWidget);
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        await enter(tester, '190', '20');
        expect(find.textContaining('₹9.50 a cigarette'), findsOneWidget);
        await tap(tester, 'Save');
        expect(find.text('₹190 for 20 cigarettes'), findsOneWidget);
        await go(tester, 'Trends');
        expect(find.text('₹171 saved'), findsOneWidget);
        expect(
          find.text(
            'Since 2 Mar 2026, against the 10 cigarettes a day you used to '
            'smoke. Days without an answer are left out',
          ),
          findsOneWidget,
        );
      });

      testWidgets('is said without blame when there is none', (tester) async {
        await live(baseline: 10);
        await store.setPackPrice(
          const PackPrice(price: 200, cigarettes: 20, currency: 'INR'),
        );
        now = DateTime(2026, 3, 2, 22);
        await store.setTodayTotal(15);
        now = DateTime(2026, 3, 3, 9);
        await open(tester);
        await go(tester, 'Trends');
        expect(find.text('Money saved'), findsOneWidget);
        expect(
          find.text('Each cigarette fewer than 10 a day saves ₹10'),
          findsOneWidget,
        );
      });

      testWidgets('can be in another currency', (tester) async {
        await live();
        await open(tester);
        await go(tester, 'Settings');
        await tap(tester, 'Price of a pack');
        await enter(tester, '9,50', '20');
        await tap(tester, 'Indian Rupee (₹)');
        await tester.enterText(field('Search for a currency'), 'eur');
        await tester.pumpAndSettle();
        await tap(tester, 'Euro');
        // What was typed before is still there.
        await tap(tester, 'Save');
        expect(find.text('€9.50 for 20 cigarettes'), findsOneWidget);
        expect((await store.load()).money!.price.toJson(), {
          'price': 9.5,
          'cigarettes': 20,
          'currency': 'EUR',
        });
      });

      testWidgets('can be typed through with the keyboard alone', (
        tester,
      ) async {
        await live();
        await open(tester);
        await go(tester, 'Settings');
        await tap(tester, 'Price of a pack');
        tester.testTextInput.enterText('135');
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();
        tester.testTextInput.enterText('10');
        await done(tester);
        expect(find.text('₹135 for 10 cigarettes'), findsOneWidget);
      });

      testWidgets('keeps a typed price when the currency changes', (
        tester,
      ) async {
        await live();
        await store.setPackPrice(
          const PackPrice(price: 1.25, cigarettes: 20, currency: 'KWD'),
        );
        await open(tester);
        await go(tester, 'Settings');
        await tap(tester, 'Price of a pack');
        expect(find.text('1.250'), findsOneWidget);
        await tap(tester, 'Kuwaiti Dinar (KWD)');
        await tester.enterText(field('Search for a currency'), 'EUR');
        await tester.pumpAndSettle();
        await tap(tester, 'Euro');
        // And not a thousand.
        expect(find.text('1.25'), findsOneWidget);
      });

      testWidgets('says nothing of answers to someone who has stopped', (
        tester,
      ) async {
        await live(baseline: 10);
        await store.setPackPrice(
          const PackPrice(price: 200, cigarettes: 20, currency: 'INR'),
        );
        await store.updateHabits(baseline: 0);
        now = DateTime(2026, 3, 4, 9);
        await open(tester);
        await go(tester, 'Trends');
        expect(find.text('₹200 saved'), findsOneWidget);
        expect(find.textContaining('used to smoke'), findsOneWidget);
        expect(find.textContaining('without an answer'), findsNothing);
      });

      testWidgets('has no currency where the country is not known', (
        tester,
      ) async {
        await live();
        await store.setPlace(
          const Place(lat: 1, lon: 1, label: 'Sea').asManual(),
        );
        await open(tester);
        await go(tester, 'Settings');
        await tap(tester, 'Price of a pack');
        await enter(tester, '9', '20');
        expect(find.text('Pick a currency'), findsOneWidget);
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
      });

      testWidgets('says what is wrong with a price', (tester) async {
        await live();
        await open(tester);
        await go(tester, 'Settings');
        await tap(tester, 'Price of a pack');
        await enter(tester, '9.5.5', '0');
        expect(find.text('Enter a price, such as 9.50'), findsOneWidget);
        expect(find.text('From 1 to 200'), findsOneWidget);
        await done(tester);
        expect((await store.load()).money, isNull);
      });

      testWidgets('ends when the price is removed', (tester) async {
        await live();
        await store.setPackPrice(
          const PackPrice(price: 9.5, cigarettes: 20, currency: 'EUR'),
        );
        await open(tester);
        await go(tester, 'Settings');
        await tap(tester, 'Price of a pack');
        expect(find.text('9.50'), findsOneWidget);
        await tap(tester, 'Remove');
        expect((await store.load()).money, isNull);
        expect(
          find.text('Optional. Shows what smoking less saves you'),
          findsOneWidget,
        );
      });

      testWidgets('fits a small phone with large text', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await live();
        await open(tester);
        tester.view.physicalSize = const Size(320, 568);
        await tester.pumpAndSettle();
        await go(tester, 'Settings');
        await tap(tester, 'Price of a pack');
        await enter(tester, '9.5.5', '0');
        await tap(tester, 'Indian Rupee (₹)');
        expect(find.text('Afghan Afghani'), findsOneWidget);
      });

      testWidgets('is not offered to someone who never smoked', (tester) async {
        await live(baseline: 0);
        await open(tester);
        await go(tester, 'Settings');
        expect(find.text('Price of a pack'), findsNothing);
        await go(tester, 'Trends');
        expect(find.text('Money saved'), findsNothing);
      });
    });

    testWidgets('moving to another city by hand', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'Location');
      await type(tester, 'Goa');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tap(tester, 'Goa');
      expect((await store.load()).place!.label, 'Goa');
      expect((await store.load()).place!.manual, isTrue);
    });

    testWidgets('the privacy policy can be read in Settings', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'Privacy policy');
      expect(find.text('Privacy policy for FeFu'), findsOneWidget);
      expect(find.textContaining('**'), findsNothing);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.text('Privacy policy for FeFu'), findsNothing);
    });

    testWidgets('bad-air alerts can be switched off, also on the server', (
      tester,
    ) async {
      await live();
      await open(tester);
      expect(cloud.server.alerts.keys, ['my phone']);
      await go(tester, 'Settings');
      await tap(tester, 'What you are told');
      await tap(tester, 'Bad-air alerts');
      expect(cloud.server.alerts, isEmpty);
      expect(alerts.isOn, isFalse);
      await tap(tester, 'Bad-air alerts');
      expect(cloud.server.alerts.keys, ['my phone']);
    });

    testWidgets('Firebase is told again when it did not hear that', (
      tester,
    ) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'What you are told');
      alerts.broken = true;
      await tap(tester, 'Bad-air alerts');
      expect(cloud.server.alerts, isEmpty);
      expect(alerts.isOn, isTrue);
      alerts.broken = false;
      await tap(tester, 'Milestones');
      expect(alerts.isOn, isFalse);
    });

    testWidgets('Firebase does not hear of a phone that wants no alerts', (
      tester,
    ) async {
      alerts.broken = true;
      reminders.isAllowed = false;
      await live();
      await open(tester);
      expect(cloud.asked, isNot(contains('keepAlerts')));
      expect(cloud.asked, isNot(contains('stopAlerts')));
      expect(alerts.asked, 0);
    });

    testWidgets('where alerts cannot arrive, there is no switch for them', (
      tester,
    ) async {
      alerts.available = false;
      await live();
      await open(tester);
      expect(cloud.server.alerts, isEmpty);
      await go(tester, 'Settings');
      await tap(tester, 'What you are told');
      expect(find.text('Weekly step'), findsOneWidget);
      expect(find.text('Bad-air alerts'), findsNothing);
    });

    testWidgets('an alert that came today takes a place in the plan', (
      tester,
    ) async {
      await live();
      await open(tester);
      final before = reminders.planned.length;
      expect(before, greaterThan(0));
      cloud.server.alerts['my phone']!.told.day = dayOf(now);
      now = now.add(const Duration(minutes: 10));
      await open(tester);
      final meta = await db.select(db.meta).get();
      expect(
        meta.singleWhere((m) => m.key == 'notices').value,
        contains('"air"'),
      );
    });

    testWidgets('a tapped alert shows the air of today', (tester) async {
      await live();
      alerts.startedBy = NoticeType.air;
      await open(tester);
      expect(find.text('Today Puff has breathed'), findsOneWidget);
      await go(tester, 'Settings');
      alerts.taps.add(NoticeType.air);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Log one cigarette'), findsOneWidget);
    });

    testWidgets('evening reminders can be switched off', (tester) async {
      await live();
      await open(tester);
      expect(reminders.planned, isNotEmpty);
      await go(tester, 'Settings');
      await tap(tester, 'What you are told');
      await tap(tester, 'Evening check-in');
      expect(reminders.planned, isEmpty);
    });

    testWidgets('milestones have a switch of their own', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'What you are told');
      await tap(tester, 'Milestones');
      final s = await store.load();
      expect(s.switchedOff, {NoticeType.milestone});
      expect(reminders.planned, isNotEmpty);
    });

    testWidgets('someone who does not smoke only gets the types that work for '
        'them', (tester) async {
      await live(baseline: 0);
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'What you are told');
      for (final type in [
        'Critical lung',
        'Lung infections',
        'Milestones',
        'Weekly step',
      ]) {
        expect(find.text(type), findsOneWidget);
      }
      expect(find.text('Evening check-in'), findsNothing);
    });

    testWidgets('each new type has a switch of its own', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'What you are told');
      for (final (title, type) in [
        ('Critical lung', NoticeType.critical),
        ('Lung infections', NoticeType.infection),
        ('Weekly step', NoticeType.step),
      ]) {
        await tap(tester, title);
        expect((await store.load()).switchedOff, {type});
        await tap(tester, title);
        expect((await store.load()).switchedOff, isEmpty);
      }
    });

    testWidgets('says when the phone allows no notifications, and helps', (
      tester,
    ) async {
      reminders.isAllowed = false;
      await live();
      await open(tester);
      await go(tester, 'Settings');
      expect(find.text('Not allowed yet'), findsOneWidget);
      await tap(tester, 'Turn on');
      expect(find.text('Not allowed yet'), findsNothing);
      expect(reminders.openedSettings, 0);
    });

    testWidgets('opens the phone’s settings when it no longer asks', (
      tester,
    ) async {
      reminders
        ..isAllowed = false
        ..saysYes = false;
      await live();
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'Turn on');
      expect(reminders.openedSettings, 1);
      expect(find.text('Not allowed yet'), findsOneWidget);
      // Allowed there, and back in the app.
      reminders.isAllowed = true;
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Not allowed yet'), findsNothing);
    });

    for (final type in NoticeType.values) {
      testWidgets('a tapped ${type.name} notification opens what it is about', (
        tester,
      ) async {
        await live();
        await open(tester);
        await go(tester, 'Settings');
        reminders.taps.add(type);
        await tester.pumpAndSettle();
        expect(
          type == NoticeType.step
              ? find.byType(PlanScreen)
              : find.bySemanticsLabel('Log one cigarette'),
          findsOneWidget,
        );
      });
    }

    testWidgets('one that starts the app opens its screen, too', (
      tester,
    ) async {
      await live();
      reminders.startedBy = NoticeType.step;
      await open(tester);
      expect(find.byType(PlanScreen), findsOneWidget);
    });

    testWidgets('one tapped before the questions waits for the answers', (
      tester,
    ) async {
      await live();
      await store.load();
      now = now.add(const Duration(days: 5));
      reminders.startedBy = NoticeType.step;
      await open(tester);
      expect(find.byType(PlanScreen), findsNothing);
      await store.answerCatchUp(5);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(PlanScreen), findsOneWidget);
    });

    testWidgets('one tapped after days away waits for the answers, too', (
      tester,
    ) async {
      await live();
      await open(tester);
      now = now.add(const Duration(days: 5));
      reminders.taps.add(NoticeType.step);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(PlanScreen), findsNothing);
      await store.answerCatchUp(5);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(PlanScreen), findsOneWidget);
      // It leads there once.
      await go(tester, 'Settings');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(PlanScreen), findsNothing);
    });

    testWidgets('plans again before looking up the position, which is slow', (
      tester,
    ) async {
      await live();
      final found = Completer<void>();
      places.slow = found.future;
      await open(tester);
      expect(reminders.planned, isNotEmpty);
      found.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('what was planned is remembered for the daily limit', (
      tester,
    ) async {
      await live();
      await store.updatePrefs(notices: {NoticeType.eveningCheck: false});
      await open(tester);
      reminders.planned = [];
      await store.noticesPlanned([
        Notice(NoticeType.milestone, now, lungName: 'Puff'),
        Notice(NoticeType.step, now, lungName: 'Puff'),
      ]);
      await go(tester, 'Settings');
      await tap(tester, 'What you are told');
      await tap(tester, 'Evening check-in');
      expect(reminders.planned.first.at, DateTime(2026, 3, 2, 20));
    });

    testWidgets('does not ask for what is switched off', (tester) async {
      reminders.isAllowed = false;
      await live();
      await store.updatePrefs(
        notices: {for (final type in NoticeType.values) type: false},
      );
      await open(tester);
      await go(tester, 'Settings');
      expect(find.text('Not allowed yet'), findsNothing);
    });

    testWidgets('leaves unread notifications alone while out of sight', (
      tester,
    ) async {
      await live();
      await open(tester);
      reminders.planned = const [];
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(minutes: 11));
      expect(reminders.planned, isEmpty);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(reminders.planned, isNotEmpty);
    });

    testWidgets('the AQI scales show which one is on', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      Future<void> isOn(String name) async {
        await tap(tester, 'AQI scale');
        final on = find.widgetWithIcon(ListTile, Icons.check);
        expect(
          find.descendant(of: on, matching: find.text(name)),
          findsOneWidget,
        );
      }

      await isOn('Match my location');
      final other = scaleName(AqiScale.us);
      await tap(tester, other);
      await isOn(other);
    });

    testWidgets('a wide window uses a side rail', (tester) async {
      await live();
      await open(tester);
      expect(find.byType(NavigationRail), findsNothing);
      tester.view.physicalSize = const Size(1200, 900);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });
  });

  group('my data', () {
    testWidgets('can be saved as a file', (tester) async {
      await live();
      await store.logCigarette();
      await open(tester);
      await go(tester, 'Settings');
      files.fate = FileFate.cancelled;
      await tap(tester, 'Export my data');
      expect(find.byType(SnackBar), findsNothing);

      files.fate = FileFate.saved;
      await tap(tester, 'Export my data');
      expect(files.saved!.name, 'fefu-data-2026-03-01.csv');
      final text = utf8.decode(files.saved!.bytes);
      expect(text, contains('“Puff”, starting at age 30'));
      expect(text, contains('Cigarette,1 logged'));
      expect(text, contains('Hidden account,account'));
      expect(find.textContaining('Saved.'), findsOneWidget);

      // A browser does not say whether it was kept.
      files.fate = FileFate.handedOver;
      await tap(tester, 'Export my data');
      expect(find.textContaining('Saved.'), findsNothing);
      expect(find.textContaining('in your downloads'), findsOneWidget);
    });

    testWidgets('says so when the file cannot be saved', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      files.broken = true;
      await tap(tester, 'Export my data');
      expect(find.textContaining('could not be saved'), findsOneWidget);
    });

    testWidgets('is only deleted after saying yes twice', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      final before = await store.records();

      await tap(tester, 'Delete my data');
      for (final lost in [
        'Puff and',
        'cigarette',
        'N95',
        'weekly steps',
        'breathing sessions',
        'milestones',
        'places',
        'settings',
        'cannot be undone',
      ]) {
        expect(find.textContaining(lost), findsWidgets, reason: lost);
      }
      await tap(tester, 'Cancel');
      await tap(tester, 'Delete my data');
      await tap(tester, 'Continue');
      expect(find.text('Delete everything for good?'), findsOneWidget);
      await tap(tester, 'Keep everything');
      expect(await store.records(), before);
      expect(cloud.accountId, isNotNull);
      expect(find.text('Delete my data'), findsOneWidget);
    });

    testWidgets('Firebase forgets the phone, even if it answers late', (
      tester,
    ) async {
      await live();
      alerts.answer = Completer();
      await open(tester);
      expect(alerts.asked, 1);
      await go(tester, 'Settings');
      await tap(tester, 'Delete my data');
      await tap(tester, 'Continue');
      await tap(tester, 'Delete everything');
      alerts.answer!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Everything was deleted.'), findsOneWidget);
      expect(alerts.isOn, isFalse);
      expect(cloud.server.alerts, isEmpty);
    });

    testWidgets('Firebase hears of it later when it is away', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      alerts.broken = true;
      await tap(tester, 'Delete my data');
      await tap(tester, 'Continue');
      await tap(tester, 'Delete everything');
      expect(find.text('Everything was deleted.'), findsOneWidget);
      expect(alerts.isOn, isTrue);
      alerts.broken = false;
      await open(tester);
      expect(alerts.isOn, isFalse);
      expect(await store.hasAirAlerts(), isFalse);
    });

    testWidgets('is gone everywhere, and the app starts from the beginning', (
      tester,
    ) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      expect(reminders.planned, isNotEmpty);
      expect(homeWidget.shown!.phase, AppPhase.alive);
      expect(cloud.rows, isNotEmpty);

      await tap(tester, 'Delete my data');
      await tap(tester, 'Continue');
      await tap(tester, 'Delete everything');
      expect(find.text('Look after a digital lung'), findsOneWidget);
      expect(find.text('Everything was deleted.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(await store.records(), isEmpty);
      expect(cloud.rows, isEmpty);
      expect(cloud.accountId, isNull);
      expect(cloud.server.alerts, isEmpty);
      expect(alerts.isOn, isFalse);
      expect(reminders.planned, isEmpty);
      expect(homeWidget.shown!.phase, AppPhase.onboarding);

      // A new life starts with nothing from the old one.
      await tap(tester, 'I understand');
      await type(tester, '44');
      await tap(tester, 'Continue');
      await tap(tester, 'No');
      await tap(tester, 'Use my location');
      await tap(tester, 'Not now');
      final s = await store.load();
      expect(s.lung!.name, 'FeFu');
      expect(s.lung!.state.lungAge, closeTo(44, 0.01));
      expect(s.habits.smokes, isFalse);
    });

    testWidgets('stays complete without a connection, with a way to go on', (
      tester,
    ) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      final before = await store.records();
      cloud.offline = true;
      await tap(tester, 'Delete my data');
      await tap(tester, 'Continue');
      await tap(tester, 'Delete everything');
      expect(find.textContaining('Could not finish'), findsOneWidget);
      expect(find.textContaining('Check your connection'), findsOneWidget);
      expect(await store.records(), before);
      expect(cloud.rows, hasLength(before.length));
      expect(reminders.planned, isNotEmpty);
      expect(homeWidget.shown!.phase, AppPhase.alive);

      cloud.offline = false;
      await tap(tester, 'Try again');
      expect(find.text('Look after a digital lung'), findsOneWidget);
      expect(cloud.rows, isEmpty);
    });

    testWidgets('cannot be interrupted while it is being deleted', (
      tester,
    ) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'Delete my data');
      await tap(tester, 'Continue');
      final answer = Completer<void>();
      cloud.slow = answer.future;
      await tester.tap(find.text('Delete everything'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Delete everything for good?'), findsOneWidget);
      answer.complete();
      await tester.pumpAndSettle();
      expect(find.text('Look after a digital lung'), findsOneWidget);
    });

    testWidgets('leaves no notifications if the app was closed too soon', (
      tester,
    ) async {
      await live();
      reminders.planned = (await store.load()).notices;
      expect(reminders.planned, isNotEmpty);
      await store.deleteEverything(cloud);
      await open(tester);
      expect(reminders.planned, isEmpty);
    });

    testWidgets('makes no new account while looking for the position', (
      tester,
    ) async {
      await live();
      final position = Completer<void>();
      places.slow = position.future;
      await open(tester);
      cloud.accountId = 'account';
      await go(tester, 'Settings');
      await tap(tester, 'Delete my data');
      await tap(tester, 'Continue');
      await tap(tester, 'Delete everything');
      expect(cloud.accountId, isNull);
      position.complete();
      await tester.pumpAndSettle();
      expect(cloud.accountId, isNull);
      expect(await store.records(), isEmpty);
    });

    testWidgets('goes on being deleted if the app was closed in the middle', (
      tester,
    ) async {
      await live();
      await store.sync(cloud);
      // Closed before the server could answer.
      cloud.slow = Completer<void>().future;
      unawaited(store.deleteEverything(cloud));
      await tester.pump(const Duration(seconds: 1));
      cloud.slow = null;
      store = AppStore(db: db, clock: () => now, air: air);
      await open(tester);
      expect(find.text('Look after a digital lung'), findsOneWidget);
      expect(await store.records(), isEmpty);
      expect(cloud.rows, isEmpty);
    });
  });

  group('what set it off', () {
    Future<List<Trigger?>> triggers() async => [
      for (final c in (await store.load()).triggers.all) c.trigger,
    ];

    /// Cigarettes with these on each March day from the 2nd to the 7th.
    Future<void> lived(List<Trigger?> triggers) async {
      for (var day = 2; day <= 7; day++) {
        for (final (i, trigger) in triggers.indexed) {
          now = DateTime(2026, 3, day, 10 + 3 * i, 20);
          final id = await store.logCigarette();
          if (trigger != null) await store.setTrigger(id, trigger);
        }
      }
      now = DateTime(2026, 3, 8, 9);
    }

    Finder chip(String name) => find.widgetWithText(ChoiceChip, name);

    testWidgets('is asked after a log, and takes one tap', (tester) async {
      await live();
      await open(tester);
      expect(find.text('What set it off?'), findsNothing);
      await hold(tester);
      // Logged already.
      expect((await store.load()).lung!.today.logged, 1);
      expect(find.text('What set it off?'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNWidgets(9));
      // Makes room for it, and comes back.
      expect(find.text('I want to smoke'), findsNothing);
      await tap(tester, 'Tea or coffee');
      expect(await triggers(), [Trigger.teaOrCoffee]);
      expect(find.text('What set it off?'), findsNothing);
      expect(find.text('Noted: tea or coffee'), findsOneWidget);
      expect(find.text('I want to smoke'), findsOneWidget);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(chip('Tea or coffee')).selected, isTrue);
      await tap(tester, 'Stress');
      expect(await triggers(), [Trigger.stress]);
    });

    testWidgets('can be answered without scrolling on a phone on its side', (
      tester,
    ) async {
      await live();
      await open(tester);
      await hold(tester);
      tester.view.physicalSize = const Size(851, 393);
      await tester.pumpAndSettle();
      final log = tester.getRect(find.byIcon(Icons.smoking_rooms));
      for (final trigger in Trigger.values) {
        final name = triggerName(trigger);
        expect(tester.getRect(chip(name)).bottom, lessThan(log.top));
        expect(chip(name).hitTestable(), findsOneWidget, reason: name);
      }
      expect(
        tester.getSize(find.byType(LungCharacter)).height,
        greaterThan(150),
      );
    });

    for (final size in const [Size(1200, 900), Size(851, 393)]) {
      testWidgets('says what was noted above the buttons, at '
          '${size.width.round()} by ${size.height.round()}', (tester) async {
        await live();
        await open(tester);
        await hold(tester);
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await tap(tester, 'Stress');
        expect(find.text('Noted: stress'), findsOneWidget);
        for (final button in [
          find.text('Hold to log one'),
          find.byIcon(Icons.masks),
          find.byIcon(Icons.smoking_rooms),
          find.byTooltip('Undo the last one'),
        ]) {
          expect(button.hitTestable(), findsOneWidget, reason: '$button');
        }
        expect(find.text('Change').hitTestable(), findsOneWidget);
        // Turned, it would be in the way.
        tester.view.physicalSize = const Size(400, 900);
        await tester.pumpAndSettle();
        expect(find.text('Noted: stress'), findsNothing);
      });
    }

    testWidgets('can be left out, and does not come back', (tester) async {
      await live();
      await open(tester);
      await hold(tester);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('What set it off?'), findsNothing);
      await open(tester);
      expect(find.text('What set it off?'), findsNothing);
      expect(await triggers(), [null]);
    });

    testWidgets('does not hold up the next one', (tester) async {
      await live();
      await open(tester);
      await hold(tester);
      await hold(tester);
      expect((await store.load()).lung!.today.logged, 2);
      await tap(tester, 'Stress');
      expect(await triggers(), [null, Trigger.stress]);
    });

    testWidgets('is about the latest one, whatever came before', (
      tester,
    ) async {
      await live();
      await open(tester);
      await hold(tester);
      await tap(tester, 'Stress');
      expect(find.text('Change'), findsOneWidget);
      await hold(tester);
      expect(find.text('Change'), findsNothing);
      expect(find.text('What set it off?'), findsOneWidget);
    });

    testWidgets('leaves the one before a craving alone', (tester) async {
      await live();
      await store.setTrigger(await store.logCigarette(), Trigger.meal);
      now = now.add(const Duration(hours: 2));
      await open(tester);
      await tap(tester, 'I want to smoke');
      // Added without a time, as with the number on the home screen.
      await store.setTodayTotal(2);
      await tap(tester, 'I smoked');
      expect(find.textContaining('Logged.'), findsOneWidget);
      expect(find.text('What set it off?'), findsNothing);
    });

    testWidgets('is not asked about a cigarette that was undone', (
      tester,
    ) async {
      await live();
      await open(tester);
      await hold(tester);
      await tester.tap(find.byTooltip('Undo the last one'));
      await tester.pumpAndSettle();
      expect(find.text('What set it off?'), findsNothing);
    });

    testWidgets('can be said after a craving, too', (tester) async {
      await live();
      await open(tester);
      await tap(tester, 'I want to smoke');
      await tap(tester, 'I smoked');
      expect(find.text('You can skip this.'), findsOneWidget);
      await tap(tester, 'Friends');
      expect(await triggers(), [Trigger.friends]);
      expect(tester.widget<ChoiceChip>(chip('Friends')).selected, isTrue);
      // A second tap takes it back.
      await tap(tester, 'Friends');
      expect(await triggers(), [null]);
    });

    testWidgets('is seen in Trends, with the times, and can be put right', (
      tester,
    ) async {
      await live();
      await lived([Trigger.meal, Trigger.stress, Trigger.meal, null]);
      await open(tester);
      await go(tester, 'Trends');
      expect(find.text('Most often after a meal, then stress'), findsOne);
      await tap(tester, 'What sets it off');
      expect(find.bySemanticsLabel(RegExp(r'^After a meal\n12$')), findsOne);
      expect(find.bySemanticsLabel(RegExp(r'^Stress\n6$')), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'^9 AM to 12 PM\n6$')),
        findsOneWidget,
      );
      expect(find.textContaining('12 AM to 3 AM'), findsNothing);
      // The latest first.
      expect(find.text('7 Mar, 7:20 PM'), findsOneWidget);
      expect(find.text('2 Mar, 10:20 AM'), findsNothing);
      await tap(tester, 'Show earlier ones');
      await tap(tester, '2 Mar, 10:20 AM');
      expect(find.text('The cigarette of 2 Mar, 10:20 AM.'), findsOneWidget);
      await tap(tester, 'Remove');
      expect((await triggers()).first, isNull);
      await tap(tester, '2 Mar, 10:20 AM');
      await tester.tap(chip('Travel'));
      await tester.pumpAndSettle();
      expect((await triggers()).first, Trigger.travel);
    });

    testWidgets('is explained before the first one', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Trends');
      expect(find.text('Add a reason after you log a cigarette'), findsOne);
      await tap(tester, 'What sets it off');
      expect(find.textContaining('with one tap'), findsOneWidget);
    });

    testWidgets('is nothing for someone who does not smoke', (tester) async {
      await live(baseline: 0);
      await open(tester);
      await go(tester, 'Trends');
      expect(find.text('What sets it off'), findsNothing);
    });

    testWidgets('gives a step on the Plan, to tick once a day', (tester) async {
      await live();
      await lived([Trigger.teaOrCoffee, Trigger.teaOrCoffee]);
      await open(tester);
      await go(tester, 'Plan');
      const step = 'One tea or coffee without a cigarette, on 5 of 7 days';
      expect(find.text(step), findsOneWidget);
      expect(
        find.textContaining('with tea or coffee on 6 of your last 7 days'),
        findsOneWidget,
      );
      await tap(tester, 'Start this step');
      expect(find.text('0 of 5 days'), findsOneWidget);
      await tap(tester, 'I had a tea or coffee without a cigarette today');
      expect(find.text('1 of 5 days'), findsOneWidget);
      expect((await store.load()).plan!.week.running!.kept, 1);
      await tap(tester, 'I had a tea or coffee without a cigarette today');
      expect(find.text('0 of 5 days'), findsOneWidget);
    });

    testWidgets('leads to an if-then plan, ready-made or own', (tester) async {
      await live();
      await lived([Trigger.teaOrCoffee, Trigger.stress]);
      await open(tester);
      await go(tester, 'Plan');
      await tap(tester, 'Make a plan for tea or coffee');
      await tap(tester, '… drink it in a different place, standing up');
      expect(find.text('If I have my tea or coffee,'), findsOneWidget);
      expect(
        find.text('then I drink it in a different place, standing up'),
        findsOneWidget,
      );
      // One at a time.
      await tap(tester, 'Make a plan for stress');
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
            .onPressed,
        isNull,
      );
      await type(tester, 'I  call my sister ');
      await tap(tester, 'Save');
      expect(find.text('then I call my sister'), findsOneWidget);
      expect(find.textContaining('Make a plan for'), findsNothing);
      await tap(tester, 'If I get stressed,');
      await tap(tester, 'Remove');
      expect((await store.load()).ifThens.keys, [Trigger.teaOrCoffee]);
    });

    testWidgets('offers no plan while too little is known', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Plan');
      expect(find.text('If it gets hard'), findsNothing);
    });

    for (final (size, text) in const [
      (Size(320, 568), 1.0),
      (Size(360, 640), 1.0),
      (Size(360, 640), 2.0),
      (Size(851, 393), 1.0),
      (Size(851, 393), 2.0),
      (Size(1200, 900), 1.0),
    ]) {
      testWidgets('fits ${size.width.round()} by ${size.height.round()} at '
          'text size $text', (tester) async {
        await live();
        await lived([Trigger.meal, Trigger.stress]);
        tester.platformDispatcher.textScaleFactorTestValue = text;
        await open(tester);
        await hold(tester);
        // Anything that does not fit throws, and fails the test.
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await tester.ensureVisible(chip('Other'));
        await tester.pumpAndSettle();
        await tap(tester, 'Other');
        expect((await triggers()).last, Trigger.other);
        // The way there is another one on a wide screen.
        tester.view.physicalSize = const Size(400, 900);
        await tester.pumpAndSettle();
        await go(tester, 'Plan');
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await tap(tester, 'Make a plan for after a meal');
        await tap(tester, '… wash the dishes straight away');
        tester.view.physicalSize = const Size(400, 900);
        await tester.pumpAndSettle();
        await go(tester, 'Trends');
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await tap(tester, 'What sets it off');
        await tap(tester, '8 Mar, 9:00 AM');
        await tap(tester, 'Remove');
        expect((await triggers()).last, isNull);
      });
    }
  });

  group('milestones', () {
    /// Enters these totals from 1 March on. It is the morning after them.
    Future<void> lived(List<int> totals) async {
      for (final (i, total) in totals.indexed) {
        now = DateTime(2026, 3, 1 + i, 21);
        await store.refreshAir();
        await store.setTodayTotal(total);
        await store.load();
      }
      now = DateTime(2026, 3, 1 + totals.length, 8);
    }

    testWidgets('are told on the home screen until they are closed', (
      tester,
    ) async {
      await live();
      await lived([0, 0, 0]);
      await open(tester);
      expect(find.text('3 smoke-free days in a row'), findsOneWidget);
      // Told now, so the notification for 9:00 is gone.
      expect(reminders.planned.first.at, DateTime(2026, 3, 4, 20));
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('3 smoke-free days in a row'), findsNothing);
    });

    testWidgets('are kept in Trends, with the days in all', (tester) async {
      await live();
      await lived([0, 0, 0, 2, 0]);
      await open(tester);
      await go(tester, 'Trends');
      expect(find.text('4 smoke-free days this month'), findsOneWidget);
      expect(find.text('3 smoke-free days in a row'), findsOneWidget);
      expect(find.text('3 Mar 2026'), findsOneWidget);
      expect(find.text('First smoke-free day'), findsOneWidget);
    });

    testWidgets('open Trends when tapped, and are put away', (tester) async {
      await live();
      await lived([0]);
      await open(tester);
      await tap(tester, 'First smoke-free day');
      expect(find.text('Memorial wall'), findsOneWidget);
      await go(tester, 'Lung');
      expect(find.byTooltip('Close'), findsNothing);
    });

    testWidgets('never come with a logged cigarette', (tester) async {
      await live();
      await lived([0, 0, 0]);
      await open(tester);
      await hold(tester);
      expect(find.text('3 smoke-free days in a row'), findsNothing);
      expect(find.textContaining('1 smoked'), findsOneWidget);
    });

    testWidgets('wait for the evening question', (tester) async {
      await live();
      await lived([0, 0, 0]);
      now = DateTime(2026, 3, 4, 19);
      await open(tester);
      expect(find.text('Smoke-free today?'), findsOneWidget);
      expect(find.text('3 smoke-free days in a row'), findsNothing);
      await tap(tester, 'Yes, smoke-free');
      expect(find.text('3 smoke-free days in a row'), findsOneWidget);
    });

    testWidgets('are explained before the first one', (tester) async {
      await live(baseline: 0);
      await open(tester);
      await go(tester, 'Trends');
      expect(find.textContaining('comes with fewer years lost'), findsOne);
      expect(find.textContaining('smoke-free'), findsNothing);
    });

    for (final (size, text) in const [
      (Size(320, 568), 1.0),
      (Size(360, 640), 2.0),
      (Size(851, 393), 1.0),
      (Size(851, 393), 2.0),
      (Size(1200, 900), 1.0),
    ]) {
      testWidgets('two at once fit ${size.width.round()} by '
          '${size.height.round()} at text size $text', (tester) async {
        await live(baseline: 10);
        await lived(List.filled(7, 0));
        // Seven in a row and five years, on the same day.
        expect((await store.load()).news, hasLength(2));
        tester.platformDispatcher.textScaleFactorTestValue = text;
        await open(tester);
        // Anything that does not fit throws, and fails the test.
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect((await store.load()).news, isEmpty);
      });
    }
  });

  group('a card to share', () {
    /// Enters these totals from 1 March on. It is the morning after them.
    Future<void> lived(List<int> totals) async {
      for (final (i, total) in totals.indexed) {
        now = DateTime(2026, 3, 1 + i, 21);
        await store.refreshAir();
        await store.setTodayTotal(total);
        await store.load();
      }
      now = DateTime(2026, 3, 1 + totals.length, 9);
    }

    /// From 10 cigarettes a day down to 2, over two weeks.
    const fewer = [10, 10, 10, 10, 10, 10, 10, 2, 2, 2, 2, 2, 2, 2];

    Finder onCard(Pattern text) => find.descendant(
      of: find.byType(ShareCard),
      matching: find.textContaining(text),
    );

    Future<void> openProgress(WidgetTester tester) async {
      await open(tester);
      await go(tester, 'Trends');
      await tapTip(tester, 'Share your progress');
    }

    Future<void> openMilestone(WidgetTester tester, String title) async {
      await open(tester);
      await go(tester, 'Trends');
      final button = find.descendant(
        of: find.widgetWithText(ListTile, title),
        matching: find.byTooltip('Share'),
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    /// Making the picture takes real time.
    Future<void> share(WidgetTester tester, bool Function() isDone) async {
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(FilledButton, 'Share'));
        for (var i = 0; i < 200 && !isDone(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
      expect(isDone(), isTrue);
    }

    /// The width and the height in a PNG file.
    (int, int) sizeOf(Uint8List png) {
      final data = ByteData.sublistView(png);
      return (data.getUint32(16), data.getUint32(20));
    }

    testWidgets('of the progress says what Trends says', (tester) async {
      await live(baseline: 10);
      await lived(fewer);
      await openProgress(tester);
      final lung = (await store.load()).lung!;
      String years(double n) => n.toStringAsFixed(1).replaceFirst('.0', '');
      final from = years(lung.states.first.projectedYearsLost);
      final to = years(lung.state.projectedYearsLost);
      expect(onCard('Day 15'), findsOneWidget);
      expect(onCard('From $from to $to years\u00A0lost'), findsOneWidget);
      expect(onCard('at this rate'), findsOneWidget);
      expect(onCard('not medical advice'), findsOneWidget);
      expect(onCard('FeFu'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('$to years, at this rate'), findsOneWidget);
    });

    testWidgets('can look back a week instead', (tester) async {
      await live(baseline: 10);
      await lived(fewer);
      await openProgress(tester);
      await tap(tester, '7 days');
      expect(onCard('In 7 days'), findsOneWidget);
      expect(onCard('Day 15'), findsNothing);
    });

    testWidgets('hides the city, the cigarettes and the name at first', (
      tester,
    ) async {
      await live(baseline: 10);
      await lived(fewer);
      await openProgress(tester);
      for (final (title, words) in [
        ('City', 'Delhi'),
        ('Cigarettes', 'From 10 to 2 cigarettes a day'),
        ('Your lung’s name', 'Puff'),
      ]) {
        expect(onCard(words), findsNothing);
        await tap(tester, title);
        expect(onCard(words), findsOneWidget);
        await tap(tester, title);
        expect(onCard(words), findsNothing);
      }
      expect(onCard(RegExp('igarette|Delhi|Puff')), findsNothing);
      // They are off again the next time.
      await tap(tester, 'City');
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tapTip(tester, 'Share your progress');
      expect(onCard('Delhi'), findsNothing);
    });

    testWidgets('shows a picked city where only the area is known', (
      tester,
    ) async {
      const area = Place(lat: 28.65, lon: 77.23, label: Place.unnamed);
      places.here = area;
      await store.completeOnboarding(
        lungName: 'Puff',
        age: 30,
        baseline: 10,
        place: area,
      );
      await lived(fewer);
      await openProgress(tester);
      // Closed without picking one, it stays off.
      await tap(tester, 'City');
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      expect(onCard(RegExp('area')), findsNothing);
      await tap(tester, 'City');
      await type(tester, 'Goa');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tap(tester, 'Goa');
      expect(onCard('Goa'), findsOneWidget);
      expect((await store.load()).place, area);
      await tap(tester, 'City');
      expect(onCard('Goa'), findsNothing);
    });

    testWidgets('goes to the share menu as a tall or a square picture', (
      tester,
    ) async {
      await live(baseline: 10);
      await lived(fewer);
      await openProgress(tester);
      await share(tester, () => pictures.shared.length == 1);
      expect(sizeOf(pictures.shared.last), (1080, 1920));
      await tap(tester, 'Square');
      await share(tester, () => pictures.shared.length == 2);
      expect(sizeOf(pictures.shared.last), (1080, 1080));
      expect(files.saved, isNull);
      // Nothing about it is kept or sent.
      expect(
        (await store.records()).map((r) => r.kind),
        isNot(contains('share')),
      );
    });

    testWidgets('is saved where there is no share menu', (tester) async {
      pictures.hasMenu = false;
      await live(baseline: 10);
      await lived(fewer);
      await openProgress(tester);
      await share(tester, () => files.saved != null);
      expect(find.textContaining('the picture was saved'), findsOneWidget);
      expect((files.saved!.name, files.saved!.type), ('FeFu.png', 'image/png'));
      expect(sizeOf(files.saved!.bytes), (1080, 1920));
    });

    testWidgets('that cannot be saved says so, and can be tried again', (
      tester,
    ) async {
      pictures.hasMenu = false;
      files.broken = true;
      await live(baseline: 10);
      await lived(fewer);
      await openProgress(tester);
      await share(tester, () => files.asked == 1);
      expect(find.textContaining('Try again'), findsOneWidget);
      files.broken = false;
      await share(tester, () => files.saved != null);
    });

    testWidgets('of progress is not offered when more years are lost', (
      tester,
    ) async {
      await live();
      await lived(List.filled(10, 12));
      await open(tester);
      await go(tester, 'Trends');
      expect(find.text('What if?'), findsOneWidget);
      expect(find.byTooltip('Share your progress'), findsNothing);
    });

    testWidgets('of a milestone comes from Trends', (tester) async {
      await live(baseline: 10);
      await lived([0, 0, 0]);
      await openMilestone(tester, '3 smoke-free days in a row');
      expect(onCard('3 smoke-free days in a row'), findsOneWidget);
      expect(onCard('3 Mar 2026'), findsOneWidget);
      expect(onCard(RegExp('10|Delhi|Puff')), findsNothing);
      await tap(tester, 'Cigarettes');
      expect(onCard('Before: 10 cigarettes a day'), findsOneWidget);
      await tap(tester, 'City');
      expect(onCard('Delhi'), findsOneWidget);
    });

    testWidgets('of a milestone comes from its news, too', (tester) async {
      await live(baseline: 10);
      await lived([0, 0, 0]);
      await open(tester);
      await tester.tap(find.byTooltip('Share'));
      await tester.pumpAndSettle();
      expect(onCard('3 smoke-free days in a row'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('3 smoke-free days in a row'), findsOneWidget);
    });

    testWidgets('of years won back does not name the lung by itself', (
      tester,
    ) async {
      await live(baseline: 10);
      await lived(List.filled(7, 0));
      await openMilestone(tester, 'Puff won back 2 years, at this rate');
      expect(onCard('2 years won back'), findsOneWidget);
      expect(onCard('at this rate'), findsOneWidget);
      expect(onCard('Puff'), findsNothing);
    });

    testWidgets('of years that only the air won back is not offered', (
      tester,
    ) async {
      air.levels = {delhi.cell: 400};
      await live();
      await lived(List.filled(7, 5));
      air.levels = {delhi.cell: 5};
      for (var day = 8; day <= 16; day++) {
        now = DateTime(2026, 3, day, 21);
        await store.refreshAir();
        await store.setTodayTotal(7);
      }
      now = DateTime(2026, 3, 17, 9);
      final app = await store.load();
      expect({for (final m in app.milestones) m.kind}, {MilestoneKind.wonBack});
      await open(tester);
      expect(find.byTooltip('Share'), findsNothing);
      await go(tester, 'Trends');
      expect(find.byTooltip('Share'), findsNothing);
      expect(find.byTooltip('Share your progress'), findsNothing);
    });

    testWidgets('of something that is not there says so', (tester) async {
      await live();
      await open(tester);
      final context = tester.element(find.byType(LungCharacter));
      unawaited(GoRouter.of(context).push('/share?milestone=nothing'));
      await tester.pumpAndSettle();
      expect(find.textContaining('nothing to share'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Share'), findsNothing);
    });

    testWidgets('is deleted with the rest of the data', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'Delete my data');
      await tap(tester, 'Continue');
      await tap(tester, 'Delete everything');
      final before = pictures.forgotten;
      expect(before, isPositive);
      // Also when the app was closed before it came to that.
      await open(tester);
      expect(pictures.forgotten, greaterThan(before));
    });

    for (final (size, text) in const [
      (Size(320, 568), 1.0),
      (Size(360, 640), 2.0),
      (Size(851, 393), 1.0),
      (Size(851, 393), 2.0),
      (Size(1200, 900), 1.0),
    ]) {
      testWidgets(
        'fits ${size.width.round()} by ${size.height.round()} at text '
        'size $text',
        (tester) async {
          await live(baseline: 10);
          await lived(fewer);
          tester.platformDispatcher.textScaleFactorTestValue = text;
          await openProgress(tester);
          // Anything that does not fit throws, and fails the test.
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          await tap(tester, 'Square');
          for (final title in ['City', 'Cigarettes', 'Your lung’s name']) {
            await tap(tester, title);
          }
          // The picture is the same, whatever the size of the letters.
          await share(tester, () => pictures.shared.isNotEmpty);
          expect(sizeOf(pictures.shared.last), (1080, 1080));
        },
      );
    }
  });

  group('the weekly summary', () {
    /// Lives from 1 March on with these totals, or no log where one is null,
    /// and [pm25] in the air of each week. It is the morning after them.
    Future<void> lived(
      List<int?> totals, {
      List<double> pm25 = const [22],
      double baseline = 10,
    }) async {
      air
        ..levels = {delhi.cell: 1}
        ..shape = (hour) {
          final at = DateTime.fromMillisecondsSinceEpoch(hour * 3600000);
          final week = (dayOf(at) - dayOf(DateTime(2026, 3))) ~/ 7;
          return pm25[week.clamp(0, pm25.length - 1)];
        };
      now = DateTime(2026, 3);
      await live(baseline: baseline);
      for (final (i, total) in totals.indexed) {
        now = DateTime(2026, 3, 1 + i, 21);
        if (total != null) await store.setTodayTotal(total);
      }
      now = DateTime(2026, 3, 1 + totals.length, 9);
      await store.refreshAir();
      await store.closeNews();
    }

    List<int> weeksOf(List<int> perDay) => [
      for (final n in perDay) ...List.filled(7, n),
    ];

    Future<void> openWeek(WidgetTester tester) async {
      await open(tester);
      await go(tester, 'Trends');
      await tap(tester, 'Your week');
    }

    Finder onCard(Pattern text) => find.descendant(
      of: find.byType(ShareCard),
      matching: find.textContaining(text),
    );

    testWidgets('of a better week says what helped', (tester) async {
      await lived(weeksOf([10, 4]));
      await openWeek(tester);
      final states = (await store.load()).lung!.states;
      final [then, today] = [
        for (final i in [6, 13])
          (states[i].projectedYearsLost * 10).round() / 10,
      ];
      expect(find.text('Week 2'), findsOneWidget);
      expect(find.text('8 to 14 Mar 2026'), findsOneWidget);
      expect(find.text('$today years lost'), findsOneWidget);
      expect(
        find.text(
          '${(then - today).toStringAsFixed(1)} years less lost than the week '
          'before.',
        ),
        findsOneWidget,
      );
      expect(find.text('You smoked less.'), findsOneWidget);
      expect(find.text('28 cigarettes'), findsOneWidget);
      expect(find.text('4 a day, 10 the week before'), findsOneWidget);
      expect(find.text('Like 7 cigarettes'), findsOneWidget);
      expect(find.text('Smoking less'), findsOneWidget);
      expect(find.text('4 a day instead of 10'), findsOneWidget);
      expect(find.text('4 smoked and 1 from the air'), findsOneWidget);
      expect(find.textContaining('not medical advice'), findsOneWidget);
      expect(find.text('The next one comes on 22 Mar.'), findsOneWidget);
    });

    testWidgets('does not put a week of bad air down to the user', (
      tester,
    ) async {
      await lived(weeksOf([5, 5]), pm25: [22, 110]);
      await openWeek(tester);
      expect(find.textContaining('more lost than'), findsOneWidget);
      expect(
        find.text('The air was worse. Bad air is not your doing.'),
        findsOneWidget,
      );
    });

    testWidgets('names both, when less smoke met worse air', (tester) async {
      await lived(weeksOf([8, 6]), pm25: [22, 154]);
      await openWeek(tester);
      expect(
        find.text(
          'You smoked less, but the air was worse. Bad air is not your doing.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('says plainly that more was smoked, and offers no card', (
      tester,
    ) async {
      await lived(weeksOf([5, 9]));
      await openWeek(tester);
      expect(find.text('You smoked more.'), findsOneWidget);
      expect(find.text('Helped most'), findsNothing);
      expect(find.text('Share this week'), findsNothing);
    });

    testWidgets('does not let the air hide a cigarette more', (tester) async {
      await lived(weeksOf([5, 6]), pm25: [22, 154]);
      await openWeek(tester);
      expect(
        find.text('The air was worse and you smoked more.'),
        findsOneWidget,
      );
      expect(find.textContaining('not your doing'), findsNothing);
      expect(find.text('Share this week'), findsNothing);
    });

    testWidgets('comes when the first week is over', (tester) async {
      await lived(weeksOf([5]).sublist(1));
      await open(tester);
      expect(find.text('Your week is over'), findsNothing);
      await go(tester, 'Trends');
      expect(find.text('The first summary comes on 8 Mar'), findsOneWidget);
      await tap(tester, 'Your week');
      expect(find.textContaining('It says how Puff changed'), findsOneWidget);
      expect(find.text('Share this week'), findsNothing);
    });

    testWidgets('of the first week has nothing to compare with', (
      tester,
    ) async {
      await lived(weeksOf([5]));
      await openWeek(tester);
      expect(find.textContaining('This was the first week'), findsOneWidget);
      expect(find.text('5 a day'), findsOneWidget);
      expect(find.text('5 a day instead of your usual 10'), findsOneWidget);
    });

    testWidgets('says so when too little is known', (tester) async {
      await lived([5, 5, 5, null, null, null, null]);
      await open(tester);
      expect(find.text('Your week is over'), findsNothing);
      await go(tester, 'Trends');
      await tap(tester, 'Your week');
      expect(
        find.text(
          'Cigarettes were logged on 3 of these 7 days. That is too little to '
          'say how the week went.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('years lost'), findsNothing);
      expect(find.text('Share this week'), findsNothing);
    });

    testWidgets('marks a number that is partly the usual one', (tester) async {
      await lived([5, 5, 5, null, 5, 5, 5]);
      await openWeek(tester);
      expect(find.text('About 38 cigarettes'), findsOneWidget);
      expect(find.text('about 5.4 a day'), findsOneWidget);
      expect(
        find.textContaining('Nothing was logged on 1 day'),
        findsOneWidget,
      );
    });

    testWidgets('can look back on earlier weeks', (tester) async {
      await lived(weeksOf([10, 7, 4]));
      await openWeek(tester);
      expect(find.text('Week 3'), findsOneWidget);
      await tester.tap(find.byTooltip('The week before'));
      await tester.pumpAndSettle();
      expect(find.text('49 cigarettes'), findsOneWidget);
      expect(find.textContaining('The next one comes'), findsNothing);
      await tester.tap(find.byTooltip('The week before'));
      await tester.pumpAndSettle();
      expect(find.text('1 to 7 Mar 2026'), findsOneWidget);
      await tester.tap(find.byTooltip('The week before'));
      await tester.pumpAndSettle();
      expect(find.text('Week 1'), findsOneWidget);
      await tester.tap(find.byTooltip('The week after'));
      await tester.pumpAndSettle();
      expect(find.text('Week 2'), findsOneWidget);
    });

    testWidgets('is told on Home until it is seen', (tester) async {
      await lived(weeksOf([5, 5]), pm25: [22, 110]);
      await open(tester);
      expect(
        find.textContaining(
          'lost than before, at this rate. The air was worse.',
        ),
        findsOneWidget,
      );
      await tap(tester, 'Your week is over');
      expect(find.text('Week 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(LungCharacter), findsOneWidget);
      expect(find.text('Your week is over'), findsNothing);
    });

    testWidgets('can be closed on Home and still be found', (tester) async {
      await lived(weeksOf([5, 5]), pm25: [22, 110]);
      await open(tester);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Your week is over'), findsNothing);
      await go(tester, 'Trends');
      await tap(tester, 'Your week');
      expect(find.text('Week 2'), findsOneWidget);
    });

    testWidgets('can be shared, with the private things off at first', (
      tester,
    ) async {
      await lived(weeksOf([10, 4]));
      await openWeek(tester);
      await tap(tester, 'Share this week');
      expect(onCard('8 to 14 Mar 2026'), findsOneWidget);
      expect(onCard(RegExp('^From .* years\u00A0lost\$')), findsOneWidget);
      expect(onCard('at this rate'), findsOneWidget);
      expect(onCard(RegExp('igarette|moke|Delhi|Puff')), findsNothing);
      for (final (title, words) in [
        ('City', 'Delhi'),
        ('Cigarettes', 'From 10 to 4 cigarettes a day'),
        ('Your lung’s name', 'Puff'),
      ]) {
        await tap(tester, title);
        expect(onCard(words), findsOneWidget);
      }
      // It is the lung and the air of that week, not of today.
      final lung = (await store.load()).lung!;
      expect(
        tester.widget<LungCharacter>(find.byType(LungCharacter)).health,
        lung.states[13].health,
      );
    });

    testWidgets('of bad air can be shared, with the reason', (tester) async {
      await lived(weeksOf([5, 5]), pm25: [22, 110]);
      await openWeek(tester);
      await tap(tester, 'Share this week');
      expect(onCard('at this rate, because the air was worse'), findsOneWidget);
    });

    for (final (size, text) in const [
      (Size(320, 568), 1.0),
      (Size(360, 640), 2.0),
      (Size(568, 320), 2.0),
      (Size(851, 393), 1.0),
      (Size(1200, 900), 1.0),
    ]) {
      testWidgets(
        'fits ${size.width.round()} by ${size.height.round()} at text size '
        '$text, and so does its card on Home',
        (tester) async {
          await lived(weeksOf([8, 6]), pm25: [22, 154]);
          tester.platformDispatcher.textScaleFactorTestValue = text;
          await open(tester);
          // Anything that does not fit throws, and fails the test.
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          expect(
            tester.getSize(find.byType(LungCharacter)).height,
            greaterThanOrEqualTo(150),
          );
          await tester.ensureVisible(find.text('Your week is over'));
          await tester.pumpAndSettle();
          await tap(tester, 'Your week is over');
          expect(find.text('Week 2'), findsOneWidget);
          await tester.ensureVisible(find.text('Share this week'));
          await tester.pumpAndSettle();
          await tap(tester, 'Share this week');
          await tap(tester, 'Square');
        },
      );
    }
  });

  group('the comparison', () {
    /// Lives ten days at [perDay] and opens the comparison on the 11th.
    Future<void> compare(WidgetTester tester, {required int perDay}) async {
      await live(baseline: perDay.toDouble());
      for (var day = 1; day <= 10; day++) {
        now = DateTime(2026, 3, day, 21);
        await store.setTodayTotal(perDay);
        await store.refreshAir();
      }
      now = DateTime(2026, 3, 11, 9);
      await open(tester);
      await go(tester, 'Trends');
      await tap(tester, 'What if?');
    }

    Finder lungs() => find.byType(LungCharacter);
    List<double> health(WidgetTester tester) => [
      for (final l in tester.widgetList<LungCharacter>(lungs())) l.health,
    ];

    testWidgets('shows a smoker their lung beside one that never smoked', (
      tester,
    ) async {
      air.levels = {delhi.cell: 0};
      await store.updatePrefs(look: CharacterLook.sprout);
      await compare(tester, perDay: 10);
      expect(lungs(), findsNWidgets(2));
      for (final l in tester.widgetList<LungCharacter>(lungs())) {
        expect(l.look, CharacterLook.sprout);
      }
      final [real, other] = health(tester);
      expect(other, 100);
      expect(real, lessThan(75));
      expect(find.text('6.1 years'), findsOneWidget);
      expect(find.text('0 years'), findsOneWidget);
      expect(find.text('lost at this rate'), findsNWidgets(2));
      expect(
        find.text('Without cigarettes, Puff would lose 6.1 years less.'),
        findsOneWidget,
      );
      expect(find.textContaining('not medical advice'), findsOneWidget);
      expect(find.textContaining('can differ'), findsOneWidget);
    });

    Finder onCard(Pattern text) => find.descendant(
      of: find.byType(ShareCard),
      matching: find.textContaining(text),
    );

    testWidgets('can be shared with both lungs, and private things off', (
      tester,
    ) async {
      air.levels = {delhi.cell: 22, goa.cell: 11};
      await compare(tester, perDay: 10);
      await tap(tester, 'Pick a city');
      await type(tester, 'Goa');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tap(tester, 'Goa');
      final less = find.byTooltip('One less a day');
      await tester.ensureVisible(less);
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await tester.tap(less);
        await tester.pumpAndSettle();
      }
      await tap(tester, 'N95 outside');
      final [real, other] = health(tester);
      await tap(tester, 'Share');
      expect(
        onCard('What if I smoked less, lived elsewhere and wore an N95'),
        findsOneWidget,
      );
      expect(onCard(RegExp('^From .* years\u00A0lost\$')), findsOneWidget);
      expect(onCard('As it was'), findsOneWidget);
      expect(health(tester), [real, other]);
      expect(onCard(RegExp('igarette|Goa|Delhi|Puff')), findsNothing);
      for (final (title, words) in [
        ('City', 'Goa instead of Delhi'),
        ('Cigarettes', '5 cigarettes a day instead of 10'),
        ('Your lung’s name', 'Puff'),
      ]) {
        await tap(tester, title);
        expect(onCard(words), findsOneWidget);
      }
      await tap(tester, 'Square');
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      // Back where it was, with everything that was picked.
      expect(find.text('Goa'), findsWidgets);
    });

    testWidgets('does not make a smoker of someone on their card', (
      tester,
    ) async {
      await compare(tester, perDay: 0);
      await tap(tester, 'Share');
      expect(onCard('What if I smoked?'), findsOneWidget);
    });

    testWidgets('changes with the amount, and adds no records', (tester) async {
      await compare(tester, perDay: 2);
      final records = (await db.select(db.records).get()).length;
      await tester.tap(find.byTooltip('One more a day'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('One more a day'));
      await tester.pumpAndSettle();
      final [real, same] = health(tester);
      expect(same, real);
      expect(find.textContaining('about the same'), findsOneWidget);

      await tester.tap(find.byTooltip('Type an amount'));
      await tester.pumpAndSettle();
      await type(tester, '20');
      await tap(tester, 'Save');
      expect(health(tester).last, lessThan(real - 20));
      expect(find.textContaining('years more.'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Memorial wall'), findsOneWidget);
      expect(await db.select(db.records).get(), hasLength(records));
      expect((await store.load()).lung!.today.logged, isNull);
    });

    testWidgets('lets someone who does not smoke ask too', (tester) async {
      await compare(tester, perDay: 0);
      expect(find.textContaining('With 5 a day'), findsWidgets);
      expect(find.textContaining('years more.'), findsOneWidget);
    });

    testWidgets('says what still differs after a clean week', (tester) async {
      air.levels = {delhi.cell: 0};
      await live(baseline: 10);
      for (var day = 1; day <= 11; day++) {
        now = DateTime(2026, 3, day, 21);
        await store.setTodayTotal(day <= 3 ? 10 : 0);
        await store.refreshAir();
      }
      now = DateTime(2026, 3, 12, 9);
      await open(tester);
      await go(tester, 'Trends');
      await tap(tester, 'What if?');
      expect(
        find.textContaining('about as much time, but its health would be'),
        findsOneWidget,
      );
      expect(find.textContaining('higher.'), findsOneWidget);
    });

    /// Picks a city in the comparison, with the search used everywhere.
    Future<void> pickCity(WidgetTester tester, String city) async {
      await tester.tap(find.byTooltip('Pick another city'));
      await tester.pumpAndSettle();
      await type(tester, city);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, city));
      await tester.pumpAndSettle();
    }

    testWidgets('looks ahead when the lung was born today', (tester) async {
      air.levels = {delhi.cell: 60, goa.cell: 10};
      await live(baseline: 10);
      await open(tester);
      await go(tester, 'Trends');
      await tap(tester, 'What if?');
      expect(find.text('So far'), findsNothing);
      expect(find.textContaining('From tomorrow'), findsOneWidget);
      expect(find.text('≈ 10 a day'), findsOneWidget);
      expect(find.text('0 a day'), findsOneWidget);
      expect(find.textContaining('you said you usually smoke'), findsOneWidget);
      final [real, other] = health(tester);
      expect(other, greaterThan(real));
      await pickCity(tester, 'Goa');
      expect(find.text('60 µg/m³ of PM2.5'), findsOneWidget);
      expect(find.text('10 µg/m³ of PM2.5'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('One more a day'));
      await tester.tap(find.byTooltip('One more a day'));
      await tester.pumpAndSettle();
      await tap(tester, 'Use my usual amount');
      await tester.ensureVisible(find.byTooltip('Back'));
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Memorial wall'), findsOneWidget);
    });

    testWidgets('shows life in another city, with what was smoked', (
      tester,
    ) async {
      air.levels = {delhi.cell: 125.4, goa.cell: 11};
      await compare(tester, perDay: 10);
      final records = (await db.select(db.records).get()).length;
      await pickCity(tester, 'Goa');
      expect(find.text('125 µg/m³ of PM2.5'), findsOneWidget);
      expect(find.text('11 µg/m³ of PM2.5'), findsOneWidget);
      expect(find.text('≈ 10 a day'), findsNWidgets(2));
      expect(find.text('Delhi'), findsOneWidget);
      expect(find.textContaining('In Goa, Puff would lose'), findsOneWidget);
      expect(find.textContaining('Life in Goa starts'), findsNothing);
      final [real, other] = health(tester);
      expect(other, greaterThan(real));

      // It was only a question.
      expect(await db.select(db.records).get(), hasLength(records));
      expect((await store.load()).place!.label, 'Delhi');
    });

    testWidgets('changes the city and the amount together', (tester) async {
      air.levels = {delhi.cell: 125.4, goa.cell: 0};
      await compare(tester, perDay: 10);
      await pickCity(tester, 'Goa');
      await tester.tap(find.byTooltip('Type an amount'));
      await tester.pumpAndSettle();
      await type(tester, '0');
      await tap(tester, 'Save');
      expect(health(tester).last, 100);
      expect(
        find.textContaining('In Goa without cigarettes, Puff would lose'),
        findsOneWidget,
      );
      await tap(tester, 'Use what I smoked');
      expect(find.textContaining('In Goa, Puff would'), findsOneWidget);

      await tester.tap(find.byTooltip('Back to my own air'));
      await tester.pumpAndSettle();
      expect(find.textContaining('µg/m³'), findsNothing);
      expect(
        find.textContaining('Without cigarettes, Puff would'),
        findsOneWidget,
      );
    });

    testWidgets('says from when, for a lung older than the air history', (
      tester,
    ) async {
      air.levels[goa.cell] = 0;
      await live(baseline: 0);
      now = DateTime(2026, 6, 28, 9);
      await open(tester);
      await go(tester, 'Trends');
      await tap(tester, 'What if?');
      await pickCity(tester, 'Goa');
      expect(
        find.textContaining('Life in Goa starts on 30 Mar 2026'),
        findsOneWidget,
      );
    });

    testWidgets('without a connection, the city can be tried again', (
      tester,
    ) async {
      air.levels[goa.cell] = 0;
      await compare(tester, perDay: 10);
      air.offline = true;
      await pickCity(tester, 'Goa');
      expect(find.textContaining('Check your connection'), findsOneWidget);
      expect(find.textContaining('µg/m³'), findsNothing);
      air.offline = false;
      await tap(tester, 'Try again');
      expect(find.textContaining('Check your connection'), findsNothing);
      expect(find.textContaining('In Goa, Puff would'), findsOneWidget);
    });

    testWidgets('says so when a city has no air data', (tester) async {
      await compare(tester, perDay: 10);
      await pickCity(tester, 'Goa');
      expect(find.textContaining('no air data for Goa'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.textContaining('µg/m³'), findsNothing);
    });

    testWidgets('does not compare with air of one’s own that is missing', (
      tester,
    ) async {
      air.levels = {goa.cell: 44};
      await compare(tester, perDay: 10);
      await pickCity(tester, 'Goa');
      expect(find.textContaining('no air data yet for Puff'), findsOneWidget);
      air.levels[delhi.cell] = 88;
      now = now.add(const Duration(hours: 4));
      await tap(tester, 'Try again');
      expect(find.text('88 µg/m³ of PM2.5'), findsOneWidget);
    });

    testWidgets('says calmly when the other lung would have died', (
      tester,
    ) async {
      air.levels = {delhi.cell: 0};
      await store.completeOnboarding(
        lungName: 'Puff',
        age: 79,
        baseline: 0,
        place: delhi,
      );
      now = DateTime(2027, 1, 10, 9);
      await open(tester);
      await go(tester, 'Trends');
      await tap(tester, 'What if?');
      await tester.tap(find.byTooltip('Type an amount'));
      await tester.pumpAndSettle();
      await type(tester, '60');
      await tap(tester, 'Save');
      expect(
        find.text(
          'With 60 a day, Puff would have died on 24 Dec 2026, at the age of '
          '87.2.',
        ),
        findsOneWidget,
      );
      // That is no picture to send around.
      expect(find.text('Share'), findsNothing);
    });

    Future<void> flip(WidgetTester tester, String protection) async {
      final target = find.widgetWithText(SwitchListTile, protection);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    bool isOn(WidgetTester tester, String protection) => tester
        .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, protection))
        .value;

    testWidgets('shows what an N95 and a purifier would do', (tester) async {
      air.levels = {delhi.cell: 330};
      await compare(tester, perDay: 10);
      final records = (await db.select(db.records).get()).length;
      await flip(tester, 'N95 outside');
      expect(find.text('≈ 10 a day'), findsNWidgets(2));
      expect(find.textContaining('only the N95 changed'), findsOneWidget);
      expect(find.textContaining('With an N95, Puff would'), findsOneWidget);
      final masked = health(tester).last;
      expect(masked, greaterThan(health(tester).first));

      await flip(tester, 'Air purifier at home');
      expect(
        find.textContaining('With an N95 and a purifier, Puff would lose'),
        findsOneWidget,
      );
      expect(health(tester).last, greaterThan(masked));

      await tester.ensureVisible(find.byTooltip('Type an amount'));
      await tester.tap(find.byTooltip('Type an amount'));
      await tester.pumpAndSettle();
      await type(tester, '0');
      await tap(tester, 'Save');
      expect(
        find.textContaining(
          'With an N95 and a purifier, and without cigarettes, Puff',
        ),
        findsOneWidget,
      );
      await tap(tester, 'Use what I smoked');
      await flip(tester, 'N95 outside');
      await flip(tester, 'Air purifier at home');
      expect(find.textContaining('Without cigarettes, Puff'), findsOneWidget);

      expect(await db.select(db.records).get(), hasLength(records));
      expect((await store.load()).habits.purifier, isFalse);
    });

    testWidgets('says that protection one already uses changes nothing', (
      tester,
    ) async {
      air.levels = {delhi.cell: 330};
      await live(baseline: 5);
      await store.updateHabits(purifier: true);
      now = DateTime(2026, 3, 1, 20);
      await store.setN95(true);
      now = DateTime(2026, 3, 4, 9);
      await open(tester);
      await go(tester, 'Trends');
      await tap(tester, 'What if?');
      expect(isOn(tester, 'Air purifier at home'), isTrue);
      expect(find.textContaining('makes no difference'), findsOneWidget);
      expect(isOn(tester, 'N95 outside'), isFalse);
      expect(find.text('You had it on 1 of 3 days'), findsOneWidget);

      await flip(tester, 'Air purifier at home');
      expect(
        find.textContaining('Without a purifier, Puff would lose'),
        findsOneWidget,
      );
      expect(find.textContaining('more.'), findsOneWidget);
      expect(find.text('You really had it every day'), findsOneWidget);
    });

    testWidgets('goes down to none from less than one every other day', (
      tester,
    ) async {
      await live(baseline: 0);
      await store.setTodayTotal(1);
      now = DateTime(2026, 3, 4, 9);
      await open(tester);
      await go(tester, 'Trends');
      await tap(tester, 'What if?');
      await flip(tester, 'N95 outside');
      await tester.ensureVisible(find.byTooltip('One less a day'));
      await tester.tap(find.byTooltip('One less a day'));
      await tester.pumpAndSettle();
      expect(find.textContaining('and without cigarettes'), findsWidgets);
    });

    testWidgets('looks 30 days ahead, as Plan does', (tester) async {
      air.levels = {delhi.cell: 125.4};
      await compare(tester, perDay: 10);
      final sofar = health(tester);
      await tap(tester, 'Next 30 days');
      expect(find.text('If nothing changes'), findsNWidgets(2));
      expect(find.text('As it was'), findsNothing);
      expect(find.text('Days from now'), findsOneWidget);
      expect(find.textContaining('Plan goes on'), findsNothing);
      final plan = (await store.load()).plan!;
      final [real, other] = health(tester);
      expect(real, plan.asNow.health.last);
      expect(real, lessThan(sofar.first));
      expect(other, greaterThan(real));

      await tap(tester, 'So far');
      expect(health(tester), sofar);
    });

    testWidgets('says why it can differ from a plan under way', (tester) async {
      await live(baseline: 10);
      await store.planSmoking(PlanAction.quit);
      now = DateTime(2026, 3, 3, 9);
      await open(tester);
      await go(tester, 'Trends');
      await tap(tester, 'What if?');
      expect(find.textContaining('Plan goes on'), findsNothing);
      await tap(tester, 'Next 30 days');
      expect(find.textContaining('Plan goes on from before'), findsOneWidget);
    });

    testWidgets('says when the other lung would die', (tester) async {
      air.levels = {delhi.cell: 0};
      await store.completeOnboarding(
        lungName: 'Puff',
        age: 79,
        baseline: 0,
        place: delhi,
      );
      now = DateTime(2026, 12, 10, 9);
      await open(tester);
      await go(tester, 'Trends');
      await tap(tester, 'What if?');
      await tester.tap(find.byTooltip('Type an amount'));
      await tester.pumpAndSettle();
      await type(tester, '60');
      await tap(tester, 'Save');
      await tap(tester, 'Next 30 days');
      expect(
        find.textContaining('Puff would die on 25 Dec 2026'),
        findsOneWidget,
      );
      expect(find.text('Dies 25 Dec 2026'), findsOneWidget);
    });

    for (final (size, words) in const [
      (Size(320, 568), 1.0),
      (Size(320, 568), 2.0),
      (Size(851, 393), 1.0),
      (Size(1200, 800), 1.0),
    ]) {
      testWidgets('fits in $size with text at $words', (tester) async {
        air.levels[goa.cell] = 44;
        await compare(tester, perDay: 5);
        await pickCity(tester, 'Goa');
        await flip(tester, 'N95 outside');
        await flip(tester, 'Air purifier at home');
        tester.platformDispatcher.textScaleFactorTestValue = words;
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        final [real, other] = [
          for (final e in lungs().evaluate())
            tester.getRect(find.byWidget(e.widget)),
        ];
        expect(real.top, other.top);
        expect(real.right, lessThan(other.left));
        await tap(tester, 'Next 30 days');
        expect(find.text('Days from now'), findsOneWidget);
      });
    }
  });

  group('look', () {
    testWidgets('is chosen on its own screen and kept', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Lung and background');
      expect(find.text('FeFu'), findsOneWidget);
      await tester.tap(find.byTooltip('Next lung'));
      await tester.pumpAndSettle();
      expect(find.text('Sprout'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Coast background'));
      await tester.pumpAndSettle();
      await tap(tester, 'Use this look');

      final lung = find.byType(LungCharacter);
      expect(tester.widget<LungCharacter>(lung).look, CharacterLook.sprout);
      final sky = tester.widget<OpenSky>(find.byType(OpenSky));
      expect(sky.backdrop, Backdrop.coast);

      final again = await AppStore(db: db, clock: () => now, air: air).load();
      expect(
        (again.look, again.backdrop),
        (CharacterLook.sprout, Backdrop.coast),
      );
    });

    Backdrop shown(WidgetTester tester) =>
        tester.widget<OpenSky>(find.byType(OpenSky)).backdrop;

    testWidgets('starts with the backdrop on auto, and says which it is', (
      tester,
    ) async {
      await live();
      await open(tester);
      expect(shown(tester), Backdrop.city);
      await go(tester, 'Settings');
      expect(find.text('FeFu, Auto: City'), findsOneWidget);
      await tap(tester, 'Lung and background');
      expect(find.text('Auto: City'), findsOneWidget);
      final auto = tester.getCenter(
        find.bySemanticsLabel('Auto background, now City'),
      );
      final sky = tester.getCenter(
        find.bySemanticsLabel('Open sky background'),
      );
      expect(auto.dx, lessThan(sky.dx));
      expect(auto.dy, sky.dy);
    });

    testWidgets('can go back to auto', (tester) async {
      await live();
      await store.updatePrefs(backdrop: Backdrop.meadow);
      await open(tester);
      expect(shown(tester), Backdrop.meadow);
      await go(tester, 'Lung and background');
      expect(find.text('Meadow'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Auto background, now City'));
      await tester.pumpAndSettle();
      await tap(tester, 'Use this look');
      expect(shown(tester), Backdrop.city);
      expect((await store.load()).pickedBackdrop, isNull);
    });

    testWidgets('changes its backdrop when the phone is somewhere else', (
      tester,
    ) async {
      await live();
      places.here = const Place(lat: 34.2, lon: 77.6, label: 'Your area');
      await open(tester);
      expect(shown(tester), Backdrop.mountains);
    });

    testWidgets('changes its backdrop as it gets dark in the far north', (
      tester,
    ) async {
      const tromso = Place(lat: 69.6, lon: 19, label: 'Tromsø');
      now = DateTime.utc(2026, 3, 1, 12).toLocal();
      await live();
      await store.setPlace(tromso.asManual());
      await open(tester);
      expect(shown(tester), Backdrop.coast);
      now = DateTime.utc(2026, 3, 1, 20).toLocal();
      await tester.pump(const Duration(minutes: 10)); // Until it looks again.
      await tester.pumpAndSettle();
      expect(shown(tester), Backdrop.aurora);
    });

    testWidgets('does not change when the screen is closed', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Lung and background');
      await tester.tap(find.byTooltip('Next lung'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close without changing'));
      await tester.pumpAndSettle();
      final lung = find.byType(LungCharacter);
      expect(tester.widget<LungCharacter>(lung).look, CharacterLook.fefu);
    });

    for (final (size, words) in const [
      (Size(320, 568), 1.0),
      (Size(320, 568), 2.0),
      (Size(568, 320), 1.0),
      (Size(851, 393), 2.0),
      (Size(1200, 800), 1.0),
    ]) {
      testWidgets('fits in $size with text at $words', (tester) async {
        await live();
        await open(tester);
        await go(tester, 'Lung and background');
        tester.platformDispatcher.textScaleFactorTestValue = words;
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await tap(tester, 'Use this look');
        expect(find.byTooltip('Explore in 3D'), findsOneWidget);
      });
    }
  });

  testWidgets('everything arrives when animations are on', (tester) async {
    await live();
    await open(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    Future<void> wait() async {
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.tap(find.byIcon(Icons.checklist));
    await wait();
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.text('Lung'));
    await wait();
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.byTooltip(RegExp('More about')));
    await wait();
    await tester.tap(find.text('Lung and background'));
    await wait();
    await tester.tap(find.text('Use this look'));
    await wait();
    expect(find.byTooltip('Explore in 3D').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  group('signing in with Google', () {
    Future<void> live([String name = 'Puff']) => store.completeOnboarding(
      lungName: name,
      age: 30,
      baseline: 5,
      place: delhi,
    );

    /// Another phone, whose lung is kept with Ann's Google account.
    Future<AppStore> anns({String name = 'Old'}) async {
      final old = AppDatabase(NativeDatabase.memory());
      addTearDown(old.close);
      final phone = AppStore(db: old, clock: () => now, air: air);
      await phone.completeOnboarding(
        lungName: name,
        age: 40,
        baseline: 9,
        place: goa,
      );
      await phone.signIn(
        FakeCloud(cloud.server),
        proofOf('ann'),
        choose: (_, _) async => null,
      );
      return phone;
    }

    setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

    testWidgets('is offered in Settings, with the reason', (tester) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      expect(find.textContaining('survives a new phone'), findsOneWidget);
      expect(find.textContaining('email address and picture'), findsOneWidget);
      expect(google.asked, 0);

      await tap(tester, 'Sign in with Google');
      expect(
        find.textContaining('Signed in. Your lung is kept'),
        findsOneWidget,
      );
      expect(find.text('Signed in with Google'), findsOneWidget);
      expect(find.textContaining('ann@example.com'), findsOneWidget);
      expect((await store.load()).lung!.name, 'Puff');
    });

    testWidgets('is not offered where it cannot work', (tester) async {
      google.available = false;
      await open(tester);
      expect(find.text('Sign in with Google'), findsNothing);
      await live();
      await open(tester);
      await go(tester, 'Settings');
      expect(find.text('Sign in with Google'), findsNothing);
    });

    testWidgets('changes nothing when cancelled, and says why it failed', (
      tester,
    ) async {
      await live();
      await open(tester);
      await go(tester, 'Settings');
      google.picks = null;
      await tap(tester, 'Sign in with Google');
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Sign in with Google'), findsOneWidget);

      google.broken = true;
      await tap(tester, 'Sign in with Google');
      expect(find.textContaining('Google could not'), findsOneWidget);

      google
        ..broken = false
        ..picks = 'ann';
      cloud.offline = true;
      await tap(tester, 'Sign in with Google');
      expect(find.textContaining('No lung was lost'), findsOneWidget);
      cloud.offline = false;
      await tap(tester, 'Sign in with Google');
      expect(find.text('Signed in with Google'), findsOneWidget);
    });

    testWidgets('brings a lung back from the first screen', (tester) async {
      await anns();
      places.here = delhi;
      await open(tester);
      await tap(tester, 'Sign in with Google');
      expect(find.text('Look after a digital lung'), findsNothing);
      expect(find.textContaining('Welcome back'), findsOneWidget);
      final app = await store.load();
      expect(app.lung!.name, 'Old');
      expect(app.place!.label, 'Delhi', reason: 'it follows this phone now');
      expect(reminders.asked, 1);
    });

    testWidgets('keeps the first questions waiting meanwhile', (tester) async {
      await anns();
      await open(tester);
      final answer = Completer<void>();
      cloud.slow = answer.future;
      await tap(tester, 'Sign in with Google');
      await tap(tester, 'I understand');
      expect(find.text('How old are you?'), findsNothing);
      answer.complete();
      await tester.pumpAndSettle();
      expect((await store.load()).lung!.name, 'Old');
    });

    testWidgets('goes on to a new lung when there is none', (tester) async {
      await open(tester);
      await tap(tester, 'Sign in with Google');
      expect(find.textContaining('has no lung yet'), findsOneWidget);
      expect(find.textContaining('as ann@example.com'), findsOneWidget);
      expect(find.text('I understand'), findsOneWidget);
    });

    testWidgets('asks which of two lungs to keep', (tester) async {
      await anns();
      now = DateTime(2026, 3, 9, 9);
      await live();
      await open(tester);
      await go(tester, 'Settings');
      final before = await store.records();

      await tap(tester, 'Sign in with Google');
      expect(find.text('Which lung do you want to keep?'), findsOneWidget);
      expect(
        find.textContaining('Goa. Started at age 40 on 1 Mar 2026'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Delhi. Started at age 30 on 9 Mar 2026'),
        findsOneWidget,
      );
      await tap(tester, 'Cancel');
      expect(await store.records(), before);

      await tap(tester, 'Sign in with Google');
      await tap(tester, 'Old');
      expect(find.textContaining('Puff on this phone'), findsOneWidget);
      await tap(tester, 'Back');
      await tap(tester, 'Puff');
      expect(find.textContaining('Old in your Google account'), findsOneWidget);
      await tap(tester, 'Delete it');
      expect(find.text('Signed in with Google'), findsOneWidget);
      expect((await store.load()).lung!.name, 'Puff');
      expect(cloud.server.accounts, hasLength(1));
    });

    testWidgets('first finishes a deletion, and then keeps what comes back', (
      tester,
    ) async {
      await anns();
      await live();
      await store.sync(cloud);
      // The app was closed in the middle of deleting everything.
      await db
          .into(db.meta)
          .insertOnConflictUpdate(
            MetaCompanion.insert(key: 'deleting', value: 'yes'),
          );
      cloud.offline = true;
      await open(tester);
      expect((await store.load()).lung!.name, 'Puff');
      await go(tester, 'Settings');
      cloud.offline = false;
      await tap(tester, 'Sign in with Google');
      await open(tester);
      expect((await store.load()).lung!.name, 'Old');
      expect(await store.deletionWasCutShort(), isFalse);
    });

    testWidgets('is asked for again after being signed out', (tester) async {
      await live();
      await store.signIn(cloud, proofOf('ann'), choose: (_, _) async => null);
      cloud.accountId = null;
      await open(tester);
      await go(tester, 'Settings');
      expect(find.textContaining('nothing new is backed up'), findsOneWidget);
      await tap(tester, 'Delete my data');
      expect(find.textContaining('sign in again first'), findsOneWidget);
      await tap(tester, 'Cancel');
      await tap(tester, 'Sign in again');
      expect(find.text('Signed in with Google'), findsOneWidget);
    });

    testWidgets('is undone by deleting everything', (tester) async {
      await live();
      await store.signIn(cloud, proofOf('ann'), choose: (_, _) async => null);
      await open(tester);
      await go(tester, 'Settings');
      await tap(tester, 'Delete my data');
      expect(find.textContaining('your name, email address'), findsOneWidget);
      await tap(tester, 'Continue');
      await tap(tester, 'Delete everything');
      expect(cloud.server.googles, isEmpty);
      expect(cloud.server.accounts, isEmpty);
      expect(google.forgotten, 1);
    });

    testWidgets('leaves the location to the phone in use', (tester) async {
      await live();
      await store.signIn(cloud, proofOf('ann'), choose: (_, _) async => null);
      final next = AppDatabase(NativeDatabase.memory());
      addTearDown(next.close);
      await AppStore(db: next, clock: () => now, air: air).signIn(
        FakeCloud(cloud.server),
        proofOf('ann'),
        choose: (_, _) async => null,
      );
      places.here = goa;
      await open(tester);
      expect(places.lookups, 0);
      expect((await store.load()).place!.label, 'Delhi');
      await go(tester, 'Settings');
      expect(find.textContaining('where your other phone is'), findsOneWidget);
      await tap(tester, 'Location');
      await tap(tester, 'Follow my location');
      expect((await store.load()).place!.label, 'Goa');
      expect(find.textContaining('your other phone is'), findsNothing);
    });
  });
}
