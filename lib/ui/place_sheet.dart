import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'city_picker.dart';
import 'words.dart';

/// Lets the user follow the device's position or pick a city by hand.
Future<void> choosePlace(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => const _PlaceSheet(),
);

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
          Text(
            'Where do you breathe?',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          CityPicker(onPicked: _use),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _locate,
            icon: const Icon(Icons.my_location),
            label: Text(_busy ? 'Finding your area…' : 'Follow my location'),
          ),
          if (_refused)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Your area could not be found. Location may be off, or not '
                'allowed for this app. Pick a city, or try again.',
              ),
            ),
          const SizedBox(height: 12),
          Text(locationUse, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}
