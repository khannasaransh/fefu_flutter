import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import '../data/app_state.dart';

/// Asks for a city, without following it. Null when the sheet is closed.
Future<Place?> askCity(BuildContext context, {required String title}) =>
    showModalBottomSheet<Place>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => PlaceSheetBody(
        title: title,
        children: [
          CityPicker(
            label: 'Search for a city',
            onPicked: (place) => Navigator.pop(context, place),
          ),
        ],
      ),
    );

/// What is in a sheet with a [CityPicker], kept clear of the keyboard.
class PlaceSheetBody extends StatelessWidget {
  const PlaceSheetBody({
    super.key,
    required this.title,
    required this.children,
  });
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );
}

/// Says that the device could not be found, and what to do about it.
class PlaceNotFound extends ConsumerWidget {
  const PlaceNotFound({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(servicesProvider).places;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your area could not be found. Location may be off, or not allowed '
          'for this app. Pick your city, or try again.',
        ),
        if (places.hasSettings)
          TextButton.icon(
            onPressed: places.openSettings,
            icon: const Icon(Icons.settings_outlined),
            label: const Text('Open location settings'),
          ),
      ],
    );
  }
}

/// Finds a city while its name is typed.
class CityPicker extends ConsumerStatefulWidget {
  const CityPicker({
    super.key,
    this.label = 'Search for your city',
    required this.onPicked,
  });
  final String label;
  final ValueChanged<Place> onPicked;

  @override
  ConsumerState<CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends ConsumerState<CityPicker> {
  List<Place>? _found;
  bool _busy = false;
  String? _problem;
  Timer? _pause;

  /// Counts searches, so a slow answer cannot replace a newer one.
  var _latest = 0;

  @override
  void dispose() {
    _pause?.cancel();
    super.dispose();
  }

  void _typed(String query) {
    _pause?.cancel();
    _pause = Timer(const Duration(milliseconds: 450), () => _search(query));
  }

  Future<void> _search(String query) async {
    _pause?.cancel();
    final mine = ++_latest;
    if (query.trim().length < 2) {
      setState(() {
        _busy = false;
        _found = _problem = null;
      });
      return;
    }
    setState(() => _busy = true);
    List<Place>? found;
    String? problem;
    try {
      found = await ref.read(servicesProvider).places.search(query.trim());
      if (found.isEmpty) problem = 'No city found. Check the spelling.';
    } on Exception {
      problem = 'Search is not working. Check your connection, or try later.';
    }
    if (!mounted || mine != _latest) return;
    setState(() {
      _busy = false;
      _found = found;
      _problem = problem;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        autofocus: true,
        textInputAction: TextInputAction.search,
        onChanged: _typed,
        onSubmitted: _search,
        decoration: InputDecoration(
          labelText: widget.label,
          prefixIcon: const Icon(Icons.search),
        ),
      ),
      if (_busy)
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: LinearProgressIndicator(),
        ),
      if (_problem case final problem?)
        Padding(padding: const EdgeInsets.only(top: 12), child: Text(problem)),
      for (final place in _found ?? const <Place>[])
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.location_city),
          title: Text(place.label),
          onTap: () => widget.onPicked(place.asManual()),
        ),
    ],
  );
}
