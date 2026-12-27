import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'looks_screen.dart';
import 'lung_shop_parts.dart';
import 'motion.dart';
import 'my_data_tiles.dart';
import 'number_dialog.dart';
import 'pack_price_sheet.dart';
import 'place_sheet.dart';
import 'privacy_screen.dart';
import 'sign_in.dart';
import 'theme.dart';
import 'words.dart';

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
      Future<void> Function(AppStore, double) save, {
      int? askAbove,
    }) async {
      final n = await askNumber(
        context,
        title: title,
        label: label,
        initial: now.round(),
        max: max,
        askAbove: askAbove,
      );
      if (n != null) await run((s) => save(s, n.toDouble()));
    }

    Future<void> pickScale() async {
      final current = app.aqiScaleIsAuto ? null : app.aqiScale;
      final picked = await showDialog<(AqiScale?,)>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Show AQI as'),
          children: [
            for (final scale in [null, ...AqiScale.values])
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                title: Text(
                  scale == null ? 'Match my location' : scaleName(scale),
                ),
                selected: scale == current,
                trailing: scale == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, (scale,)),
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

    final services = ref.watch(servicesProvider);
    final hasAirAlerts = services.hasAirAlerts;
    final noticeTypes = [
      for (final type in app.noticeTypes)
        if (type != NoticeType.air || hasAirAlerts) type,
    ];
    final on = noticeTypes.where((t) => !app.switchedOff.contains(t)).length;

    final clock24 = MediaQuery.alwaysUse24HourFormatOf(context);
    String at(int hour) => clock(hour * 60, clock24: clock24);

    Widget noticeSwitch(NoticeType type) {
      final name = app.lung?.name ?? 'your lung';
      final (icon, detail) = switch (type) {
        NoticeType.critical => (
          Icons.warning_amber,
          'When $name may be close to dying, after ${at(9)} or ${at(18)}',
        ),
        NoticeType.infection => (
          Icons.coronavirus_outlined,
          'When $name may have caught one, after ${at(9)} or ${at(18)}',
        ),
        NoticeType.step => (
          Icons.checklist,
          'When the week of a step is over, between ${at(9)} and ${at(10)}',
        ),
        NoticeType.eveningCheck => (
          Icons.nightlight_outlined,
          'Asks whether you were smoke-free, between ${at(20)} and ${at(21)} on days '
              'you logged nothing',
        ),
        NoticeType.milestone => (
          Icons.flag_outlined,
          'Good news, such as '
              '${app.smokeFreeDays == null ? 'fewer years lost' : '7 smoke-free days'}'
              ', between ${at(9)} and ${at(10)}',
        ),
        NoticeType.air => (
          Icons.masks_outlined,
          'In the morning, when the air where $name is will be much worse than '
              'in the last week. Sent through Google’s Firebase',
        ),
      };
      return SwitchListTile(
        secondary: Icon(icon),
        title: Text(noticeTypeName(type)),
        subtitle: Text(detail),
        value: !app.switchedOff.contains(type),
        onChanged: (on) async {
          if (on) await ref.read(appProvider.notifier).askForReminders();
          await run((s) => s.updatePrefs(notices: {type: on}));
        },
      );
    }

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
            // It shows the living lung in each look.
            if (app.lung != null) ...[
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
                    onTap: () =>
                        context.push('/looks', extra: openFrom(context)),
                  ),
                ),
              ]),
            ],
            const SectionTitle('Habits'),
            _Group([
              ListTile(
                leading: const Icon(Icons.smoking_rooms),
                title: const Text('Cigarettes on a typical day'),
                subtitle: const Text(
                  'The most that a day counts when you log nothing',
                ),
                trailing: value('${habits.baseline.round()}'),
                onTap: () => number(
                  'Cigarettes on a typical day',
                  'A day',
                  habits.baseline,
                  999,
                  (s, n) => s.updateHabits(baseline: n),
                  askAbove: asksAbove(habits.baseline),
                ),
              ),
              if (app.smokeFreeDays != null)
                ListTile(
                  leading: const Icon(Icons.savings_outlined),
                  title: const Text('Price of a pack'),
                  subtitle: Text(switch (app.money) {
                    null => 'Optional. Shows what smoking less saves you',
                    final saved => packPriceText(saved.price),
                  }),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => askPackPrice(context),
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
                subtitle: Text(switch (app.place) {
                  null => 'Not set',
                  final place when !place.manual && !app.isPrimary =>
                    '${place.label}, where your other phone is',
                  final place => place.label,
                }),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => choosePlace(context),
              ),
              ListTile(
                leading: const Icon(Icons.speed),
                title: const Text('AQI scale'),
                subtitle: Text(
                  '${scaleName(app.aqiScale)}'
                  '${app.aqiScaleIsAuto ? ', from your location' : ''}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: pickScale,
              ),
            ]),
            if (services.reminders.available && noticeTypes.isNotEmpty) ...[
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
                ExpansionTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: const Text('What you are told'),
                  subtitle: Text(
                    '$on of ${noticeTypes.length} switched on. Never more than '
                    '$noticesPerDay a day',
                  ),
                  children: [
                    for (final type in noticeTypes) noticeSwitch(type),
                  ],
                ),
              ]),
            ],
            if (app.owned.sells) ...[
              const SectionTitle('Your lung'),
              _Group([
                _LungStatus(app),
                _NextPrice(app),
                ListTile(
                  leading: const Icon(Icons.card_giftcard),
                  title: const Text('Gift a lung'),
                  subtitle: Text(switch (app.gifts
                      .where((g) => g.state == GiftState.unused)
                      .length) {
                    0 => 'Send someone a lung, as a card with a code',
                    final waiting => '$waiting not used yet',
                  }),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/gifts'),
                ),
                if (app.owned.canUseGift)
                  ListTile(
                    leading: const Icon(Icons.confirmation_number_outlined),
                    title: const Text('Use a gift code'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/gift'),
                  ),
                const RestorePurchase(asTile: true),
              ]),
              if (app.owned.giftCode case final own?) OwnGiftCode(own),
            ],
            const SectionTitle('Your data'),
            _Group([
              if (ref.watch(accountProvider).value case final account?)
                SignInTile(
                  account: account,
                  lungName: app.lung?.name ?? 'your lung',
                ),
              const ExportMyData(),
              DeleteMyData(lungName: app.lung?.name ?? 'Your lung'),
            ]),
            const SectionTitle('About'),
            _Group([
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy policy'),
                subtitle: const Text('What is kept, why, and who gets it'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showPrivacyPolicy(context),
              ),
              const ExpansionTile(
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

/// Whether the lung is paid for, and the way to do that.
class _LungStatus extends StatelessWidget {
  const _LungStatus(this.app);
  final AppSnapshot app;

  @override
  Widget build(BuildContext context) {
    final owned = app.owned;
    final (title, detail) = switch (app.lung) {
      null when owned.hasRight => (
        'A new lung is ready',
        'You do not have to pay for it',
      ),
      null => ('No lung for now', 'You can start a new one at any time'),
      final lung when owned.isPaused => (
        '${lung.name} is paused',
        'It does not age, get sick or die',
      ),
      final lung => (
        lung.name,
        switch (owned.trialEnd) {
          final end? =>
            'Free until ${freeUntil(context, end)}. Then it pauses until you '
                'buy it',
          null when owned.isBought => 'Yours, as long as it lives',
          null => 'Free, as long as it lives',
        },
      ),
    };
    final leads = app.lung == null || owned.needsPaying;
    return ListTile(
      leading: const Icon(Icons.favorite_outline),
      title: Text(title),
      subtitle: Text(detail),
      trailing: leads ? const Icon(Icons.chevron_right) : null,
      onTap: leads ? () => context.push('/new-lung') : null,
    );
  }
}

/// What has to be paid next, so that it never comes as a surprise.
class _NextPrice extends ConsumerWidget {
  const _NextPrice(this.app);
  final AppSnapshot app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = app.owned.next, prices = ref.watch(pricesProvider);
    final now = app.owned.needsPaying || app.lung == null;
    return ListTile(
      leading: const Icon(Icons.sell_outlined),
      title: Text(now ? 'Price of a lung' : 'Price of the next lung'),
      subtitle: Text(
        prices.hasError
            ? '$storeName cannot be reached now. Tap to try again'
            : [
                if (app.owned.isBought)
                  'Only after a crisis. After old age it is free'
                else if (!now)
                  'Once this one has died',
                item.hasLastPrice
                    ? 'The price no longer goes up'
                    : 'After a crisis, the one after it costs '
                          '${prices.value?[item.next] ?? '…'}',
              ].join('. '),
      ),
      trailing: Text(prices.value?[item] ?? ''),
      onTap: prices.hasError ? () => ref.invalidate(pricesProvider) : null,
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
