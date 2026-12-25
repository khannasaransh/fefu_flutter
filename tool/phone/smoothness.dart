// Measures how smoothly the lung moves on a real phone (ticket 26):
//
//   flutter run --profile -t tool/phone/smoothness.dart
//
// It shows all six looks with all six backdrops, then turns the 3D lung, and
// ends with the numbers, on the screen and in the terminal. That takes about
// two minutes. The lung is a made-up one in memory: the one you look after
// stays as it is, and nothing is sent anywhere.
//
// Never in debug mode, where everything is slow. Animations have to be on in the
// phone's accessibility settings, or nothing moves.
import 'dart:async';
import 'dart:math';

import 'package:airapp_flutter/app.dart';
import 'package:airapp_flutter/app_controller.dart';
import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/lung3d/lung_3d.dart';
import 'package:airapp_flutter/services/land_file.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../test/fakes.dart';

/// Changing the look or the screen has its own short movement, which would be
/// measured with whatever comes next.
const _settle = Duration(milliseconds: 900);
const _measure = Duration(milliseconds: 1700);

/// Milliseconds that 9 of 10 pictures stay within: [app] for our own code, and
/// [drawing] for the graphics chip and what prepares its work.
typedef _Result = ({
  String what,
  int frames,
  double app,
  double drawing,
  double late,
});

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore(
    db: AppDatabase(NativeDatabase.memory()),
    clock: DateTime.now,
    // Dirty enough for specks and haze, which cost the most to draw.
    air: FakeAir()..levels = {delhi.cell: 90},
    loadLand: loadLand,
  );
  await store.completeOnboarding(
    lungName: 'FeFu',
    age: 30,
    baseline: 5,
    place: delhi,
  );
  await store.refreshAir();
  runApp(
    LungApp(
      services: Services(
        store: store,
        places: FakePlaces(),
        reminders: FakeReminders(),
        airAlerts: FakeAirAlerts()..available = false,
        homeWidget: FakeHomeWidget(),
        files: FakeFileSaver(),
        pictures: FakePictureSharer(),
        googleAccounts: FakeGoogle()..available = false,
      ),
    ),
  );
  if (_stopped case final why?) {
    debugPrint(why);
    runApp(_Report(why, const []));
    return;
  }
  await Future<void>.delayed(const Duration(seconds: 4));
  final results = await _everything();
  runApp(_Report('Done', results));
}

/// Why measuring now would say nothing.
String? get _stopped {
  if (kDebugMode) return 'Run it with --profile.';
  final still =
      PlatformDispatcher.instance.accessibilityFeatures.disableAnimations;
  return still ? 'Animations are off on this phone. Turn them on first.' : null;
}

Future<List<_Result>> _everything() async {
  final app = _find((w) => w is MaterialApp)!;
  final router = (app.widget as MaterialApp).routerConfig! as GoRouter;
  final controller = ProviderScope.containerOf(app).read(appProvider.notifier);
  final results = <_Result>[];
  for (final look in CharacterLook.values) {
    for (final backdrop in Backdrop.values) {
      await controller.run(
        (s) => s.updatePrefs(look: look, backdrop: backdrop),
      );
      results.add(await _watch('${look.name}, ${backdrop.name}'));
    }
  }
  router.go('/explore');
  await Future<void>.delayed(const Duration(seconds: 2));
  results.add(await _watch('3D lung, still'));
  final camera = (_find((w) => w is Lung3D)!.widget as Lung3D).camera!;
  final turning = Timer.periodic(
    const Duration(milliseconds: 8),
    (t) => camera.turn(0.02, sin(t.tick / 40) * 0.004),
  );
  results.add(await _watch('3D lung, turning'));
  turning.cancel();
  return results;
}

Element? _find(bool Function(Widget) fits) {
  Element? found;
  void look(Element e) {
    if (found != null) return;
    if (fits(e.widget)) {
      found = e;
    } else {
      e.visitChildren(look);
    }
  }

  WidgetsBinding.instance.rootElement!.visitChildren(look);
  return found;
}

/// How long the phone has for one picture.
double get _budget {
  final rate = PlatformDispatcher.instance.views.first.display.refreshRate;
  return 1000 / (rate > 0 ? rate : 60);
}

Future<_Result> _watch(String what) async {
  await Future<void>.delayed(_settle);
  final timings = <FrameTiming>[];
  void collect(List<FrameTiming> some) => timings.addAll(some);
  SchedulerBinding.instance.addTimingsCallback(collect);
  await Future<void>.delayed(_measure);
  SchedulerBinding.instance.removeTimingsCallback(collect);
  double within(Duration Function(FrameTiming) part) {
    final times = [for (final t in timings) part(t).inMicroseconds / 1000]
      ..sort();
    return times.isEmpty ? 0 : times[(times.length * 0.9).floor()];
  }

  // The two work on each picture one after the other. The next one can start
  // meanwhile, so the slower of them decides.
  final late = timings.where(
    (t) =>
        max(t.buildDuration.inMicroseconds, t.rasterDuration.inMicroseconds) >
        _budget * 1000,
  );
  final result = (
    what: what,
    frames: timings.length,
    app: within((t) => t.buildDuration),
    drawing: within((t) => t.rasterDuration),
    late: timings.isEmpty ? 0.0 : late.length / timings.length,
  );
  debugPrint(_line(result));
  return result;
}

double _slower(_Result r) => max(r.app, r.drawing);

String _line(_Result r) =>
    '${r.what}: app ${r.app.toStringAsFixed(1)} ms, '
    'drawing ${r.drawing.toStringAsFixed(1)} ms, '
    '${(r.late * 100).round()}% late of ${r.frames} pictures';

class _Report extends StatelessWidget {
  const _Report(this.title, this.results);
  final String title;
  final List<_Result> results;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(title, style: const TextStyle(fontSize: 24)),
            if (results.isNotEmpty)
              Text(
                'Smooth means both within ${_budget.toStringAsFixed(1)} ms, '
                'for 9 of 10 pictures. The slowest come first.',
              ),
            for (final r in [
              ...results,
            ]..sort((a, b) => _slower(b).compareTo(_slower(a))))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_line(r)),
              ),
          ],
        ),
      ),
    ),
  );
}
