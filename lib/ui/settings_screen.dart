import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'looks_screen.dart';
import 'motion.dart';
import 'number_dialog.dart';
import 'place_sheet.dart';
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
      double now,
      int max,
      Future<void> Function(AppStore, double) save,
    ) async {
      final n = await askNumber(
        context,
        title: title,
        label: label,
        initial: now.round(),
        max: max,
      );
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

    /// The switch of one type of notification.
    Widget notices({
      required IconData icon,
      required String title,
      required String detail,
      required bool on,
      required Future<void> Function(AppStore, bool) save,
    }) => SwitchListTile(
      secondary: Icon(icon),
      title: Text(title),
      subtitle: Text(detail),
      value: on,
      onChanged: (on) async {
        if (on) await ref.read(appProvider.notifier).askForReminders();
        await run((s) => save(s, on));
      },
    );

    Widget value(String text) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [Text(text), const Icon(Icons.chevron_right)],
    );

    return Scaffold(
      body: ListTileTheme(
        data: ListTileThemeData(
          leadingAndTrailingTextStyle: Theme.of(context).textTheme.bodyLarge,
        ),
        child: PageBody(
          children: [
            const PageTitle('Settings'),
            const SectionTitle('Appearance'),
            _Group([
              Builder(
                builder: (context) => ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Lung and background'),
                  subtitle: Text(
                    '${lookWords(app.look).$1}, '
                    '${backdropChoice(app.pickedBackdrop, app.autoBackdrop)}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/looks', extra: openFrom(context)),
                ),
              ),
            ]),
            const SectionTitle('Habits'),
            _Group([
              ListTile(
                leading: const Icon(Icons.smoking_rooms),
                title: const Text('Cigarettes on a typical day'),
                subtitle: const Text('Used for days when you log nothing'),
                trailing: value('${habits.baseline.round()}'),
                onTap: () => number(
                  'Cigarettes on a typical day',
                  'A day',
                  habits.baseline,
                  999,
                  (s, n) => s.updateHabits(baseline: n),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.park_outlined),
                title: const Text('Hours outside a day'),
                trailing: value('${habits.hoursOutside.round()}'),
                onTap: () => number(
                  'Hours outside on a typical day',
                  'Hours',
                  habits.hoursOutside,
                  24,
                  (s, n) => s.updateHabits(hoursOutside: n),
                ),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.air),
                title: const Text('Home has an air purifier'),
                value: habits.purifier,
                onChanged: (on) => run((s) => s.updateHabits(purifier: on)),
              ),
            ]),
            const SectionTitle('Air quality'),
            _Group([
              ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: const Text('Location'),
                subtitle: Text(app.place?.label ?? 'Not set'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => choosePlace(context),
              ),
              ListTile(
                leading: const Icon(Icons.speed),
                title: const Text('AQI scale'),
                subtitle: Text(
                  '${_scaleName(app.aqiScale)}'
                  '${app.aqiScaleIsAuto ? ', from your location' : ''}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: pickScale,
              ),
            ]),
            if (ref.watch(servicesProvider).reminders.available) ...[
              const SectionTitle('Notifications'),
              _Group([
                if (app.wantsNotices &&
                    ref.watch(mayNotifyProvider).value == false)
                  ListTile(
                    leading: const Icon(Icons.notifications_off_outlined),
                    title: const Text('Not allowed yet'),
                    subtitle: const Text(
                      'This phone does not let $appName notify you',
                    ),
                    trailing: TextButton(
                      onPressed: ref.read(appProvider.notifier).allowReminders,
                      child: const Text('Turn on'),
                    ),
                  ),
                if (habits.smokes)
                  notices(
                    icon: Icons.notifications_outlined,
                    title: 'Evening check-in',
                    detail:
                        'Asks whether you were smoke-free, between 20:00 and '
                        '21:00 on days you logged nothing',
                    on: app.eveningCheck,
                    save: (s, on) => s.updatePrefs(eveningCheck: on),
                  ),
                notices(
                  icon: Icons.flag_outlined,
                  title: 'Milestones',
                  detail:
                      'Good news, such as '
                      '${app.smokeFreeDays == null ? 'fewer years lost' : '7 smoke-free days'}'
                      ', between 9:00 and 10:00',
                  on: app.milestoneNotices,
                  save: (s, on) => s.updatePrefs(milestoneNotices: on),
                ),
              ]),
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text('Never more than $noticesPerDay a day.'),
              ),
            ],
            const SectionTitle('About'),
            const _Group([
              ExpansionTile(
                leading: Icon(Icons.info_outline),
                title: Text('How the numbers are made'),
                subtitle: Text('Estimates, not medical advice'),
                childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'One cigarette is counted as a day of breathing 22 µg/m³ '
                    'of PM2.5, and as about 20 minutes of life. These are '
                    'averages across many people. They cannot predict what '
                    'will happen to you. Infections and sudden deaths are '
                    'part of the game.',
                  ),
                  SizedBox(height: 12),
                  Text('Air quality data: Open-Meteo, from CAMS (Copernicus).'),
                ],
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

/// Settings that belong together, on one panel.
class _Group extends StatelessWidget {
  const _Group(this.tiles);
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        for (final (i, tile) in tiles.indexed) ...[
          if (i > 0) const Divider(height: 1, indent: 56),
          tile,
        ],
      ],
    ),
  );
}
