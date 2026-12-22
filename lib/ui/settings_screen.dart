import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'city_picker.dart';
import 'number_dialog.dart';
import 'theme.dart';
import 'words.dart';

String _scaleName(AqiScale s) => switch (s) {
  AqiScale.us => 'US',
  AqiScale.europe => 'Europe',
  AqiScale.india => 'India',
};

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appProvider).value;
    if (app == null) return const Scaffold();
    final habits = app.habits;
    Future<void> run(Future<void> Function(AppStore) change) =>
        ref.read(appProvider.notifier).run(change);

    Future<void> number(
      String title,
      String label,
      int max,
      Future<void> Function(AppStore, double) save,
    ) async {
      final n = await askNumber(context, title: title, label: label, max: max);
      if (n != null) await run((s) => save(s, n.toDouble()));
    }

    Future<void> pickScale() async {
      final picked = await showDialog<(AqiScale?,)>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Show AQI as'),
          children: [
            for (final scale in [null, ...AqiScale.values])
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, (scale,)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    scale == null ? 'Match my location' : _scaleName(scale),
                  ),
                ),
              ),
          ],
        ),
      );
      if (picked case (final scale,)) {
        await run(
          (s) => s.updatePrefs(aqiScale: scale, autoAqiScale: scale == null),
        );
      }
    }

    Widget header(String title) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 4),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );

    return Scaffold(
      body: ListTileTheme(
        data: ListTileThemeData(
          contentPadding: EdgeInsets.zero,
          leadingAndTrailingTextStyle: Theme.of(context).textTheme.bodyLarge,
        ),
        child: PageBody(
          children: [
            Text('Settings', style: Theme.of(context).textTheme.headlineMedium),
            header('Habits'),
            ListTile(
              title: const Text('Cigarettes on a typical day'),
              subtitle: const Text('Used for days when you log nothing'),
              trailing: Text('${habits.baseline.round()}'),
              onTap: () => number(
                'Cigarettes on a typical day',
                'Cigarettes a day',
                999,
                (s, n) => s.updateHabits(baseline: n),
              ),
            ),
            ListTile(
              title: const Text('Hours outside on a typical day'),
              trailing: Text('${habits.hoursOutside.round()}'),
              onTap: () => number(
                'Hours outside on a typical day',
                'Hours',
                24,
                (s, n) => s.updateHabits(hoursOutside: n),
              ),
            ),
            SwitchListTile(
              title: const Text('Home has an air purifier'),
              value: habits.purifier,
              onChanged: (on) => run((s) => s.updateHabits(purifier: on)),
            ),
            header('Air quality'),
            ListTile(
              title: const Text('Location'),
              subtitle: Text(app.place?.label ?? 'Not set'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => const _PlaceSheet(),
              ),
            ),
            ListTile(
              title: const Text('AQI scale'),
              trailing: Text(
                '${_scaleName(app.aqiScale)}'
                '${app.aqiScaleIsAuto ? ' (automatic)' : ''}',
              ),
              onTap: pickScale,
            ),
            if (habits.smokes &&
                ref.watch(servicesProvider).reminders.available) ...[
              header('Notifications'),
              SwitchListTile(
                title: const Text('Evening check-in'),
                subtitle: const Text(
                  'Asks between 20:00 and 21:00 whether you were smoke-free, '
                  'on days you logged nothing.',
                ),
                value: app.eveningCheck,
                onChanged: (on) async {
                  if (on) {
                    await ref.read(appProvider.notifier).askForReminders();
                  }
                  await run((s) => s.updatePrefs(eveningCheck: on));
                },
              ),
            ],
            header('About the numbers'),
            const Text(
              'Everything here is an estimate, not medical advice. One '
              'cigarette is counted as a day of breathing 22 µg/m³ of PM2.5, '
              'and as about 20 minutes of life. These are averages across '
              'many people. They cannot predict what will happen to you. '
              'Infections and sudden deaths are part of the game.',
            ),
            const SizedBox(height: 12),
            const Text('Air quality data: Open-Meteo, from CAMS (Copernicus).'),
          ],
        ),
      ),
    );
  }
}

class _PlaceSheet extends ConsumerStatefulWidget {
  const _PlaceSheet();
  @override
  ConsumerState<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends ConsumerState<_PlaceSheet> {
  var _refused = false, _busy = false;

  Future<void> _use(Place place) async {
    final app = ref.read(appProvider.notifier);
    Navigator.pop(context);
    await app.run((s) => s.setPlace(place));
    await app.refresh();
  }

  Future<void> _locate() async {
    setState(() {
      _busy = true;
      _refused = false;
    });
    final here = await ref.read(servicesProvider).places.current(ask: true);
    if (!mounted) return;
    if (here == null) {
      setState(() {
        _busy = false;
        _refused = true;
      });
    } else {
      await _use(here);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: _busy ? null : _locate,
            icon: const Icon(Icons.my_location),
            label: Text(_busy ? 'Finding your area…' : 'Follow my location'),
          ),
          const SizedBox(height: 8),
          Text(locationUse, style: Theme.of(context).textTheme.bodySmall),
          if (_refused)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Your area could not be found. Location may be off, or not '
                'allowed for this app. Pick a city, or try again.',
              ),
            ),
          const SizedBox(height: 16),
          CityPicker(onPicked: _use),
        ],
      ),
    ),
  );
}
