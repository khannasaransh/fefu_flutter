import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/purchases.dart';
import 'words.dart';

/// What the store on this phone is called.
String get storeName => defaultTargetPlatform == TargetPlatform.iOS
    ? 'the App Store'
    : 'Google Play';

/// "8 Mar, 14:20".
String freeUntil(BuildContext context, DateTime end) =>
    '${shortDate(dayOf(end))}, '
    '${clockTime(end, clock24: MediaQuery.alwaysUse24HourFormatOf(context))}';

/// How long the store waits for our server, which only hears of a payment when
/// the app is open.
String get _openSoon => defaultTargetPlatform == TargetPlatform.iOS
    ? 'The app finds it the next time it is open after that.'
    : 'Once it has arrived, open the app within 3 days, or Google Play gives '
          'the money back.';

/// What the user has to know after buying or restoring did not work. Null when
/// there is nothing to say.
String? outcomeWords(ShopOutcome outcome) => switch (outcome) {
  ShopOutcome.done => null,
  ShopOutcome.cancelled => 'Nothing was paid.',
  ShopOutcome.failed =>
    'The payment did not go through. If it arrives after all, the app finds it '
        'by itself, and you do not pay twice.',
  ShopOutcome.waiting =>
    'Your payment is still on its way, so do not pay again. $_openSoon',
  ShopOutcome.unchecked =>
    'You have paid, but the payment could not be checked yet. The app tries '
        'again by itself. You will not be charged twice.',
  ShopOutcome.offline =>
    'This needs a connection to $storeName and to our server. Nothing was '
        'paid. Try again later.',
  ShopOutcome.elsewhere =>
    'This store account has already paid for a lung, on another phone or '
        'before the app was installed again. “Restore purchase” brings it here.',
  ShopOutcome.nothing =>
    'No purchase was found that you can still use for a lung. One that was a '
        'gift comes back with your own code instead.',
  ShopOutcome.changed =>
    'What you bought before was found, so the price is another one now. '
        'Nothing was paid.',
  ShopOutcome.signedOut =>
    'Your lung is kept with Google, and you are signed out there. Sign in '
        'again in Settings first. Nothing was paid.',
  ShopOutcome.foundGift =>
    'The gift you paid for earlier was found. Nothing was paid now.',
};

/// All that the giver learns about a gift.
String giftStateWords(GiftState state) => switch (state) {
  GiftState.unused => 'Not used yet',
  GiftState.used => 'Used',
  GiftState.refunded => 'Refunded',
};

/// For a page that can also be opened directly, with nothing to go back to.
/// Then it closes to [home].
AppBar closeBar(BuildContext context, {required String home, String? title}) =>
    AppBar(
      title: title == null ? null : Text(title),
      leading: IconButton(
        tooltip: 'Close',
        onPressed: () => context.canPop() ? context.pop() : context.go(home),
        icon: const Icon(Icons.close),
      ),
    );

/// The code that brings a gifted lung back, which "Restore purchase" cannot.
class OwnGiftCode extends StatelessWidget {
  const OwnGiftCode(this.code, {super.key});
  final String code;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.key_outlined),
      title: Text(codeInGroups(code)),
      subtitle: const Text(
        'Your own code. Write it down, and show it to nobody. If you did not '
        'sign in with Google, only this brings the gift back on a new phone '
        'or after installing the app again.',
      ),
      trailing: const Icon(Icons.copy),
      onTap: () async {
        final messenger = ScaffoldMessenger.of(context);
        await Clipboard.setData(ClipboardData(text: codeInGroups(code)));
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Your own code is copied.')),
          );
      },
    ),
  );
}

/// What an item costs, in the store's own words, or what to do without them.
/// The price is never written in the app (ADR-0035).
class PriceOf extends ConsumerWidget {
  const PriceOf(this.item, {super.key, required this.builder});
  final LungItem item;

  /// Gets all prices, to say what comes after this one too.
  final Widget Function(String price, Map<LungItem, String> prices) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prices = ref.watch(pricesProvider);
    if (prices.isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final all = prices.value, price = all?[item];
    if (price != null) return builder(price, all!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'The price comes from $storeName, which cannot be reached now. You '
          'always see it before you pay.',
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => ref.invalidate(pricesProvider),
          child: const Text('Try again'),
        ),
      ],
    );
  }
}

/// Points of a text, one below the other.
class Points extends StatelessWidget {
  const Points(this.texts, {super.key});
  final List<String> texts;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      for (final text in texts)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ExcludeSemantics(child: Text('•  ')),
            Expanded(child: Text(text)),
          ],
        ),
    ],
  );
}

/// Said before the first payment and before every later one.
String nextCosts(LungItem item, Map<LungItem, String> prices) =>
    'A lung can die. After a crisis, the next one costs ${prices[item.next]}.'
    '${item.hasLastPrice ? ' The price no longer goes up.' : ''}';

const stillFree =
    'Logging, today’s air, help with cravings and quitting, past lungs, and '
    'exporting or deleting your data are always free.';

/// Asks the store what was paid before, and says how that ended.
class RestorePurchase extends ConsumerStatefulWidget {
  const RestorePurchase({super.key, this.onDone, this.asTile = false});

  /// Instead of the usual words once a purchase is here.
  final VoidCallback? onDone;

  /// As a line in Settings, and not as a button.
  final bool asTile;

  @override
  ConsumerState<RestorePurchase> createState() => _RestorePurchaseState();
}

class _RestorePurchaseState extends ConsumerState<RestorePurchase> {
  static const _about =
      'For a new phone or after installing the app again. A purchase brings '
      'back the right to a lung. Your old records only come back when you sign '
      'in with Google.';

  var _busy = false;

  Future<void> _restore() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final outcome = await ref.read(appProvider.notifier).restorePurchases();
    if (mounted) setState(() => _busy = false);
    final onDone = widget.onDone;
    if (outcome == ShopOutcome.done && onDone != null && mounted) {
      return onDone();
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(outcomeWords(outcome) ?? 'Your purchase is here.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final label = _busy ? 'Restoring…' : 'Restore purchase';
    if (widget.asTile) {
      return ListTile(
        leading: const Icon(Icons.restore),
        title: Text(label),
        subtitle: const Text(_about),
        onTap: _busy ? null : _restore,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(onPressed: _busy ? null : _restore, child: Text(label)),
        Text(
          _about,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
