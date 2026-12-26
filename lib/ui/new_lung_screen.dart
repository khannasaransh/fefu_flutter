import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'enter_key.dart';
import 'lung_shop_parts.dart';
import 'theme.dart';

/// Pays for the lung there is, or starts a new one after a death, which has to
/// be bought first or not (ADR-0052). It never comes by itself.
class NewLungScreen extends ConsumerStatefulWidget {
  const NewLungScreen({super.key});
  @override
  ConsumerState<NewLungScreen> createState() => _NewLungScreenState();
}

class _NewLungScreenState extends ConsumerState<NewLungScreen> {
  var _name = '', _busy = false;

  /// How paying last ended.
  ShopOutcome? _outcome;

  AppController get _app => ref.read(appProvider.notifier);

  /// Back to the memorial after a death, or to where it was opened.
  void _close() => context.canPop() ? context.pop() : context.go('/');

  Future<void> _notNow() async {
    if (ref.read(appProvider).value?.phase == AppPhase.dead) {
      await _app.run((s) => s.waitWithNewLung());
      if (mounted) context.go('/');
    } else {
      _close();
    }
  }

  /// Enter can come before the last key is drawn, so this looks again.
  Future<void> _start() async {
    if (_name.isEmpty || _busy) return;
    setState(() => _busy = true);
    await _app.run((s) => s.startNewLung(_name));
    if (!mounted) return;
    setState(() => _busy = false);
    // A refund can come in between, and then this screen says so.
    if (ref.read(appProvider).value?.lung != null) context.go('/');
  }

  Future<void> _buy(LungItem item) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _outcome = null;
    });
    final outcome = await _app.buyLung(item);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _outcome = outcome;
    });
    _paid(outcome);
  }

  /// A lung that was there already just goes on. A new one gets its name first.
  void _paid(ShopOutcome outcome) {
    final lung = ref.read(appProvider).value?.lung;
    if (outcome != ShopOutcome.done || lung == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('${lung.name} is yours, as long as it lives.')),
      );
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    if (app == null) return const Scaffold();
    final Ownership(:sells, :needsPaying, :mustBuy) = app.owned;
    // Closing it is always possible: a payment goes on without this page.
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          onPressed: _close,
          icon: const Icon(Icons.close),
        ),
      ),
      body: PageBody(
        children: switch (app.lung) {
          null when !mustBuy => _nameIt(context, app),
          null => [
            const PageTitle('A new lung'),
            const SizedBox(height: 12),
            const Text(
              'It starts healthy, at your age, in your air. Your settings '
              'stay as they are.',
            ),
            const SizedBox(height: 20),
            ..._offer(app),
          ],
          final lung when !needsPaying => [
            PageTitle(lung.name),
            const SizedBox(height: 12),
            Text(
              app.owned.isBought
                  ? 'It is yours, as long as it lives.'
                  : 'It is free, as long as it lives.',
            ),
          ],
          final lung => [
            PageTitle(app.isPaused ? '${lung.name} is paused' : lung.name),
            const SizedBox(height: 12),
            Text(_why(app)),
            const SizedBox(height: 20),
            if (sells)
              ..._offer(app)
            else
              const Text(
                'Lungs are sold in the app on Android phones and iPhones.',
              ),
          ],
        },
      ),
    );
  }

  String _why(AppSnapshot app) => switch (app.owned.paused) {
    null =>
      'Its free days go on until ${freeUntil(context, app.owned.trialEnd!)}. '
          'Then it pauses until you buy it.',
    PauseReason.notBought =>
      'It does not age, get sick or die. Once you buy it, the same lung goes '
          'on with all its records.',
    PauseReason.refunded when app.owned.isGift =>
      'The gift was paid back to whoever gave it, so ${app.lung!.name} stands '
          'still. You did nothing wrong. It does not age, get sick or die, and '
          'its records stay.',
    PauseReason.moved when app.owned.isGift =>
      'Your own code for it was used on another phone, so it stands still '
          'here. It does not age, get sick or die, and its records stay. To use '
          'it here again, enter that code.',
    PauseReason.refunded =>
      'The payment for it was given back, so it stands still. It does not age, '
          'get sick or die, and its records stay.',
    PauseReason.moved =>
      'The purchase for it is used on another phone now, or in another '
          'account. It does not age, get sick or die, and its records stay. '
          'To use the purchase here again, restore it.',
  };

  List<Widget> _offer(AppSnapshot app) {
    final item = app.owned.next;
    final text = Theme.of(context).textTheme;
    final said = switch (_outcome) {
      final outcome? => outcomeWords(outcome),
      null => null,
    };
    return [
      PriceOf(
        item,
        builder: (price, prices) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$price, once', style: text.headlineSmall),
            const SizedBox(height: 12),
            Points([
              'No subscription. The lung is yours for as long as it lives.',
              nextCosts(item, prices),
              'If a crisis comes within $replacementDays days of buying, the next one is '
                  'free, once.',
              'After old age, the next one is always free.',
              stillFree,
            ]),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : () => _buy(item),
              child: Text(_busy ? 'One moment…' : 'Buy for $price'),
            ),
          ],
        ),
      ),
      if (said != null) ...[
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(said, textAlign: TextAlign.center),
        ),
      ],
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: _busy ? null : _notNow,
        child: const Text('Not now'),
      ),
      const SizedBox(height: 20),
      if (app.owned.canUseGift || app.owned.isGift)
        TextButton(
          onPressed: _busy ? null : () => context.push('/gift'),
          child: const Text('I have a gift code'),
        ),
      RestorePurchase(onDone: () => _paid(ShopOutcome.done)),
    ];
  }

  List<Widget> _nameIt(BuildContext context, AppSnapshot app) => [
    const PageTitle('A new, healthy lung is ready'),
    const SizedBox(height: 12),
    Text(
      '${app.owned.sells ? 'There is nothing more to pay. ' : ''}'
      'It starts at your age, and your settings stay as they are.',
    ),
    const SizedBox(height: 16),
    TextField(
      maxLength: 20,
      decoration: const InputDecoration(labelText: 'Name it'),
      onChanged: (v) => setState(() => _name = v.trim()),
      onEditingComplete: stayUntil(_name.isNotEmpty),
      onSubmitted: (_) => _start(),
    ),
    const SizedBox(height: 12),
    FilledButton(
      onPressed: _name.isEmpty || _busy ? null : _start,
      child: const Text('Start again'),
    ),
    const SizedBox(height: 8),
    TextButton(onPressed: _busy ? null : _notNow, child: const Text('Not now')),
  ];
}
