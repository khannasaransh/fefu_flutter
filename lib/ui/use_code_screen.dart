import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'enter_key.dart';
import 'lung_shop_parts.dart';
import 'theme.dart';

/// Null when there is nothing to say.
String? _words(CodeOutcome outcome) => switch (outcome) {
  CodeOutcome.done => null,
  CodeOutcome.wrong => 'There is no such code. Check it and try again.',
  CodeOutcome.used =>
    'This code was used already. If that was you, enter your own code instead: '
        'you got it then, and Settings on your old phone still shows it.',
  CodeOutcome.refunded =>
    'This gift was paid back to whoever gave it, so its code no longer works.',
  CodeOutcome.bought =>
    'You have bought a lung or used a gift before, so this one is not for you. '
        'Its code is still unused, and you can pass it on.',
  CodeOutcome.limit =>
    'These were too many tries for today. Try again tomorrow.',
  CodeOutcome.spent => 'This code belongs to a lung that has died.',
  CodeOutcome.offline =>
    'This needs a connection to our server. Try again later: the code cannot '
        'get lost.',
  CodeOutcome.signedOut =>
    'Your lung is kept with Google, and you are signed out there. Sign in '
        'again in Settings first.',
};

/// Uses the code of a gift, or the own one that brings a gifted lung back
/// (ADR-0054).
class UseCodeScreen extends ConsumerStatefulWidget {
  const UseCodeScreen({super.key, this.code = ''});

  /// The one from a link.
  final String code;
  @override
  ConsumerState<UseCodeScreen> createState() => _UseCodeScreenState();
}

class _UseCodeScreenState extends ConsumerState<UseCodeScreen> {
  late final _code = TextEditingController(text: widget.code);
  var _busy = false;
  CodeOutcome? _outcome;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _use() async {
    if (_busy || _code.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _outcome = null;
    });
    final outcome = await ref.read(appProvider.notifier).useCode(_code.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _outcome = outcome;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    if (app == null) return const Scaffold();
    return Scaffold(
      appBar: closeBar(context, home: '/'),
      body: PageBody(
        children: _outcome == CodeOutcome.done
            ? _thanks(app)
            : [
                const PageTitle('Use a gift code'),
                const SizedBox(height: 12),
                ...!app.owned.sells
                    ? const [
                        Text(
                          'Gifts can be used in the app on Android phones and '
                          'iPhones.',
                        ),
                      ]
                    : _outcome == CodeOutcome.bought
                    ? [Text(_words(CodeOutcome.bought)!)]
                    : _notNow(app) != null
                    ? [Text(_notNow(app)!)]
                    : _ask(app),
              ],
      ),
    );
  }

  /// Why this user needs no gift, before any code was looked at. So it says
  /// nothing about whether that one was used: it may be the user's own.
  String? _notNow(AppSnapshot app) => switch (app.owned) {
    Ownership(isBought: true, isGift: true) =>
      'Your gift is in use, and ${app.lung!.name} is yours. If this is the '
          'code of another gift, you can pass it on.',
    Ownership(isBought: true) =>
      'You have bought a lung, so a gift is not for you. You can pass the code '
          'on.',
    Ownership(isFree: true) =>
      '${app.lung!.name} is free for as long as it lives, so a gift would be '
          'wasted on it. Keep the code for your next lung: it does not run out.',
    _ => null,
  };

  List<Widget> _ask(AppSnapshot app) => [
    Text(switch (app.lung) {
      final lung? =>
        'With a lung as a gift, ${lung.name} goes on for as long as it lives, '
            'with all its records. You pay nothing.',
      null => 'With a lung as a gift, you can start a new one without paying.',
    }),
    const SizedBox(height: 20),
    TextField(
      controller: _code,
      autocorrect: false,
      enableSuggestions: false,
      textCapitalization: TextCapitalization.characters,
      inputFormatters: [LengthLimitingTextInputFormatter(40)],
      decoration: const InputDecoration(
        labelText: 'Code',
        hintText: 'XXXX-XXXX-XXXX',
      ),
      onChanged: (_) => setState(() {}),
      onEditingComplete: stayUntil(_code.text.trim().isNotEmpty),
      onSubmitted: (_) => _use(),
    ),
    if (_outcome case final outcome?)
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Semantics(liveRegion: true, child: Text(_words(outcome)!)),
      ),
    const SizedBox(height: 20),
    FilledButton(
      onPressed: _busy || _code.text.trim().isEmpty ? null : _use,
      child: Text(_busy ? 'One moment…' : 'Use the code'),
    ),
  ];

  List<Widget> _thanks(AppSnapshot app) {
    final lung = app.lung;
    return [
      PageTitle(lung == null ? 'A new lung is ready' : '${lung.name} is yours'),
      const SizedBox(height: 12),
      Text(
        lung == null
            ? 'You do not have to pay for it.'
            : 'It goes on for as long as it lives, and you pay nothing.',
      ),
      if (app.owned.giftCode case final own?) ...[
        const SizedBox(height: 20),
        OwnGiftCode(own),
      ],
      const SizedBox(height: 24),
      FilledButton(
        onPressed: () => context.go(lung == null ? '/new-lung' : '/'),
        child: Text(lung == null ? 'Name it' : 'Done'),
      ),
    ];
  }
}
