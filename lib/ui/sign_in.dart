import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'theme.dart';
import 'words.dart';

/// Signs in with Google and says how it ended. Asks which lung to keep when
/// there are two (ADR-0044).
Future<void> signInWithGoogle(BuildContext context, WidgetRef ref) async {
  // Afterwards this screen may be gone, because a lung came back.
  final messenger = ScaffoldMessenger.of(context);
  final app = ref.read(appProvider.notifier);
  final outcome = await app.signIn((here, there) async {
    if (!context.mounted) return null;
    return showDialog<Keep>(
      context: context,
      builder: (_) => _WhichLung(here: here, there: there),
    );
  });
  final said = switch (outcome) {
    SignInOutcome.cancelled => null,
    SignInOutcome.kept =>
      'Signed in. Your lung is kept with your Google account.',
    SignInOutcome.linkedOnly =>
      'Signed in, but your lung could not be sent yet. That happens by itself '
          'the next time the app has a connection.',
    SignInOutcome.restored => 'Welcome back. Your lung is here again.',
    SignInOutcome.noLung =>
      'Signed in. This Google account has no lung yet, so start one here.',
    SignInOutcome.googleFailed =>
      'Google could not sign you in. Check your connection, and that this '
          'phone has a Google account.',
    SignInOutcome.serverFailed =>
      'Could not finish signing in. No lung was lost. Check your connection '
          'and try again.',
  };
  if (said == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(said)));
}

/// Offers to sign in, with the reason for it, or shows who is signed in.
class SignInTile extends ConsumerStatefulWidget {
  const SignInTile({super.key, required this.account, required this.lungName});
  final Account account;
  final String lungName;

  @override
  ConsumerState<SignInTile> createState() => _SignInTileState();
}

class _SignInTileState extends ConsumerState<SignInTile> {
  var _busy = false;

  Future<void> _signIn() async {
    setState(() => _busy = true);
    await signInWithGoogle(context, ref);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final (:google, :signedOut) = widget.account;
    if (google != null) {
      return ListTile(
        leading: const Icon(Icons.cloud_done_outlined),
        title: const Text('Signed in with Google'),
        subtitle: Text(
          [
            ?google.email,
            '${widget.lungName} survives a new phone or a reinstall',
          ].join('\n'),
        ),
      );
    }
    return ListTile(
      leading: Icon(
        signedOut ? Icons.cloud_off_outlined : Icons.cloud_outlined,
      ),
      title: Text(
        _busy
            ? 'Signing in…'
            : signedOut
            ? 'Sign in again'
            : 'Sign in with Google',
      ),
      subtitle: Text(
        signedOut
            ? 'You were signed out of Google. Until you sign in, nothing new '
                  'is backed up.'
            : 'So that ${widget.lungName} survives a new phone or a reinstall. '
                  '$appName gets your name, email address and picture from '
                  'Google.',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: _busy ? null : _signIn,
    );
  }
}

/// Gives the lung to keep, after saying once more what will be lost.
class _WhichLung extends StatefulWidget {
  const _WhichLung({required this.here, required this.there});
  final LungSummary here, there;

  @override
  State<_WhichLung> createState() => _WhichLungState();
}

class _WhichLungState extends State<_WhichLung> {
  Keep? _keep;

  @override
  Widget build(BuildContext context) => switch (_keep) {
    null => _question(context),
    final keep => _lastQuestion(context, keep),
  };

  String _started(LungSummary lung) =>
      'Started at age ${lung.startAge} on ${longDate(lung.bornDay)}';

  Widget _question(BuildContext context) => AlertDialog(
    title: const Text('Which lung do you want to keep?'),
    scrollable: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        const Text('Your Google account already has another lung.'),
        for (final (keep, where, lung) in [
          (Keep.here, 'On this phone', widget.here),
          (Keep.there, 'In your Google account', widget.there),
        ])
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.all(16),
              alignment: Alignment.centerLeft,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () => setState(() => _keep = keep),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(where),
                Text(lung.name, style: Theme.of(context).textTheme.titleMedium),
                Text(
                  '${lung.city}. ${_started(lung)}, '
                  '${lung.isDead ? 'died' : 'last used'} '
                  '${longDate(lung.lastDay)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );

  Widget _lastQuestion(BuildContext context, Keep keep) {
    final (lost, where) = keep == Keep.here
        ? (widget.there, 'in your Google account')
        : (widget.here, 'on this phone');
    return AlertDialog(
      title: const Text('Delete the other lung?'),
      content: Text(
        '${lost.name} $where will be gone with all its records. '
        '${lost.city}. ${_started(lost)}. It cannot be undone.',
      ),
      actions: [
        TextButton(
          onPressed: () => setState(() => _keep = null),
          child: const Text('Back'),
        ),
        FilledButton(
          style: deleteButton(context),
          onPressed: () => Navigator.pop(context, keep),
          child: const Text('Delete it'),
        ),
      ],
    );
  }
}
