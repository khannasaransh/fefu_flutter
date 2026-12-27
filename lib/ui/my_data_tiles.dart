import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import '../data/purchases.dart';
import '../services/file_saver.dart';
import 'lung_shop_parts.dart';
import 'my_data.dart';
import 'theme.dart';
import 'words.dart';

/// Saves a copy of everything the app holds about the user (ADR-0042).
class ExportMyData extends ConsumerWidget {
  const ExportMyData({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> export() async {
      final messenger = ScaffoldMessenger.of(context);
      void say(String text) => messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
      final services = ref.read(servicesProvider);
      try {
        final file = myDataFile(
          await services.store.records(),
          account: services.cloud?.accountId,
          google: services.cloud?.google,
          now: ref.read(appProvider).requireValue.at,
        );
        const careful =
            'Anyone who opens the file can read it, so keep it safe.';
        switch (await services.files.save(
          file.name,
          file.bytes,
          type: 'text/csv',
        )) {
          case FileFate.saved:
            say('Saved. $careful');
          case FileFate.handedOver:
            say('Look for ${file.name} in your downloads. $careful');
          case FileFate.cancelled:
        }
      } catch (e) {
        debugPrint('Could not export: $e');
        say('The file could not be saved. Try another folder.');
      }
    }

    return ListTile(
      leading: const Icon(Icons.download_outlined),
      title: const Text('Export my data'),
      subtitle: const Text(
        'One file with all $appName knows about you, for any spreadsheet app',
      ),
      onTap: export,
    );
  }
}

/// Deletes all of it, after saying what that is and asking once more.
class DeleteMyData extends StatelessWidget {
  const DeleteMyData({super.key, required this.lungName});
  final String lungName;

  @override
  Widget build(BuildContext context) {
    Future<void> delete() async {
      final goOn = await showDialog<bool>(
        context: context,
        builder: (_) => _WhatIsLost(lungName: lungName),
      );
      if (goOn != true || !context.mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _LastQuestion(lungName: lungName),
      );
    }

    return ListTile(
      leading: const Icon(Icons.delete_outline),
      title: const Text('Delete my data'),
      subtitle: const Text('From this device and from the server'),
      onTap: delete,
    );
  }
}

class _WhatIsLost extends ConsumerWidget {
  const _WhatIsLost({required this.lungName});
  final String lungName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider).value;
    final app = ref.watch(appProvider).value;
    return AlertDialog(
      title: const Text('Delete my data?'),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          const Text(
            'This deletes all $appName knows about you, on this device and on '
            'the server:',
          ),
          for (final lost in [
            '$lungName and its whole life, and every lung before it',
            'Every cigarette, craving and N95 you logged',
            'Your plan, weekly steps, breathing sessions and milestones',
            'Your age, habits, places and settings',
            if (account?.google != null)
              'The link to your Google account, with your name, email address and '
                  'picture',
            if (ref.watch(servicesProvider).reminders.available)
              'Planned notifications',
          ])
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ExcludeSemantics(child: Text('•  ')),
                Expanded(child: Text(lost)),
              ],
            ),
          if (account?.google != null)
            const Text(
              'Your Google account itself stays. $appName may still be listed '
              'there under connected apps, where you can remove it. Another phone '
              'with this lung keeps its copy until you delete it there too.',
            ),
          if (app?.owned.sells ?? false)
            Text(
              'What you have paid stays with $storeName, so “Restore purchase” '
              'still works. For that, our server keeps the number of each '
              'purchase, what it was for, when it was made and whether its '
              'lung has died. It no longer knows that it was you.',
            ),
          if (app?.gifts.any((g) => g.state == GiftState.unused) ?? false)
            const Text(
              'A gift that nobody has used yet still works, but you can no '
              'longer see it or send its card. Send it first.',
            ),
          if (app?.owned.giftCode case final own?)
            Text(
              'Your lung was a gift. Only your own code brings that back: '
              '${codeInGroups(own)}.',
            ),
          if (account?.signedOut ?? false)
            const Text(
              'You are signed out of Google, so the backup in that account '
              'stays. To delete it too, sign in again first.',
            ),
          const Text(
            'It cannot be undone. If you want a copy, export your data first.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Continue'),
        ),
      ],
    );
  }
}

class _LastQuestion extends ConsumerStatefulWidget {
  const _LastQuestion({required this.lungName});
  final String lungName;
  @override
  ConsumerState<_LastQuestion> createState() => _LastQuestionState();
}

class _LastQuestionState extends ConsumerState<_LastQuestion> {
  var _busy = false, _failed = false;

  Future<void> _delete() async {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final done = await ref.read(appProvider.notifier).deleteEverything();
    if (!done) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
      return;
    }
    // The app may have gone to its first screen already, and this with it.
    if (route.isActive) navigator.removeRoute(route);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Everything was deleted.')));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: const Text('Delete everything for good?'),
        content: _busy
            ? const Row(
                spacing: 16,
                children: [
                  CircularProgressIndicator(),
                  Expanded(child: Text('Deleting…')),
                ],
              )
            : Text(
                _failed
                    ? 'Could not finish. Everything is still on this device. '
                          'Check your connection and try again, or come back '
                          'later.'
                    : '${widget.lungName} will be gone, and you start again '
                          'from the beginning.',
              ),
        actions: _busy
            ? null
            : [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(_failed ? 'Not now' : 'Keep everything'),
                ),
                FilledButton(
                  style: deleteButton(context),
                  onPressed: _delete,
                  child: Text(_failed ? 'Try again' : 'Delete everything'),
                ),
              ],
      ),
    );
  }
}
