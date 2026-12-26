import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'gift_card.dart';
import 'looks_screen.dart';
import 'lung_shop_parts.dart';
import 'share_picture.dart';
import 'theme.dart';
import 'words.dart';

/// Buys a lung for someone else, and shows the ones from before (ADR-0054).
class GiftsScreen extends ConsumerStatefulWidget {
  const GiftsScreen({super.key});
  @override
  ConsumerState<GiftsScreen> createState() => _GiftsScreenState();
}

class _GiftsScreenState extends ConsumerState<GiftsScreen> {
  var _busy = false;

  /// How paying last ended.
  ShopOutcome? _outcome;

  @override
  void initState() {
    super.initState();
    // One may have been used since the last time.
    unawaited(ref.read(appProvider.notifier).checkGifts());
  }

  Future<void> _buy() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _outcome = null;
    });
    final (outcome, gift) = await ref.read(appProvider.notifier).buyGift();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _outcome = outcome;
    });
    if (gift != null) unawaited(context.push('/gift-card?id=${gift.id}'));
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    if (app == null) return const Scaffold();
    final text = Theme.of(context).textTheme;
    final said = switch (_outcome) {
      final outcome? => outcomeWords(outcome),
      null => null,
    };
    return Scaffold(
      appBar: closeBar(context, home: '/settings'),
      body: PageBody(
        children: [
          const PageTitle('Gift a lung'),
          const SizedBox(height: 16),
          if (!app.owned.sells)
            const Text(
              'Lungs are sold in the app on Android phones and iPhones.',
            )
          else ...[
            if (app.gifts.isNotEmpty) ...[
              Card(
                child: Column(
                  children: [
                    for (final gift in app.gifts.reversed) _GiftTile(gift),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Text('Another gift', style: text.titleMedium),
              const SizedBox(height: 8),
            ] else ...[
              SizedBox(
                height: 300,
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: const FittedBox(
                      child: GiftCard(design: GiftDesign.meadow, code: null),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
            PriceOf(
              LungItem.gift,
              builder: (price, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('$price, once', style: text.headlineSmall),
                  const SizedBox(height: 12),
                  const Points([
                    'You get a card with a code, to send however you like. The '
                        'code does not run out.',
                    'It is only for someone who has not bought a lung or used '
                        'a gift yet. If they cannot use it, someone else can.',
                    'A lung can die. After a crisis, the next one is for them '
                        'to pay.',
                    'You see whether the gift was used, but not by whom or how '
                        'the lung is doing.',
                  ]),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy ? null : _buy,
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
          ],
        ],
      ),
    );
  }
}

class _GiftTile extends StatelessWidget {
  const _GiftTile(this.gift);
  final GivenGift gift;

  @override
  Widget build(BuildContext context) {
    final canSend = gift.state == GiftState.unused;
    return ListTile(
      leading: Icon(switch (gift.state) {
        GiftState.unused => Icons.card_giftcard,
        GiftState.used => Icons.check_circle_outline,
        GiftState.refunded => Icons.undo,
      }),
      title: Text(giftStateWords(gift.state)),
      subtitle: Text('From ${longDate(dayOf(gift.boughtAt))}'),
      trailing: canSend ? const Text('Send') : null,
      onTap: canSend ? () => context.push('/gift-card?id=${gift.id}') : null,
    );
  }
}

/// Makes the card of a gift and sends it. The picture and its message are made
/// here and kept nowhere.
class GiftCardScreen extends ConsumerStatefulWidget {
  const GiftCardScreen({super.key, required this.giftId});
  final String? giftId;
  @override
  ConsumerState<GiftCardScreen> createState() => _GiftCardScreenState();
}

class _GiftCardScreenState extends ConsumerState<GiftCardScreen> {
  final _picture = GlobalKey();
  var _design = GiftDesign.meadow;
  var _message = '', _busy = false;

  Future<void> _copy(String code) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: codeInGroups(code)));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('The code is copied.')));
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    if (app == null) return const Scaffold();
    final gift = app.gifts.where((g) => g.id == widget.giftId).firstOrNull;
    if (gift == null || gift.state != GiftState.unused) {
      return Scaffold(
        appBar: closeBar(context, home: '/gifts'),
        body: PageBody(
          children: [
            Text(
              gift == null
                  ? 'This gift is not here.'
                  : '${giftStateWords(gift.state)}, so its card can no longer '
                        'be sent.',
            ),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: closeBar(context, home: '/gifts', title: 'Your gift card'),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SizedBox(
                width: double.infinity,
                child: Builder(
                  builder: (button) => FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () {
                            setState(() => _busy = true);
                            unawaited(
                              sharePicture(
                                button,
                                ref,
                                picture: _picture,
                                text: giftText(
                                  gift.code,
                                  webAddress: ref
                                      .read(servicesProvider)
                                      .webAddress,
                                ),
                                onDrawn: () {
                                  if (mounted) setState(() => _busy = false);
                                },
                              ),
                            );
                          },
                    icon: const Icon(Icons.share),
                    label: const Text('Send'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: PageBody(
        children: [
          Semantics(
            container: true,
            label: 'The card',
            child: SizedBox(
              height: 380,
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: FittedBox(
                    child: RepaintBoundary(
                      key: _picture,
                      child: GiftCard(
                        design: _design,
                        code: gift.code,
                        message: _message.trim(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final design in GiftDesign.values)
                ChoiceChip(
                  label: Text(lookWords(design.look).$1),
                  selected: design == _design,
                  onSelected: (_) => setState(() => _design = design),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            maxLength: giftMessageLength,
            maxLines: null,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Message (optional)',
              helperText: 'Only on the picture. It is not sent to our server.',
              helperMaxLines: 2,
            ),
            onChanged: (v) => setState(() => _message = v),
          ),
          TextButton.icon(
            onPressed: () => _copy(gift.code),
            icon: const Icon(Icons.copy),
            label: const Text('Copy only the code'),
          ),
        ],
      ),
    );
  }
}
