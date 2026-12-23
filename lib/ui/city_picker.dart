import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import '../data/app_state.dart';

/// Finds a city while its name is typed.
class CityPicker extends ConsumerStatefulWidget {
  const CityPicker({super.key, required this.onPicked});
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
      problem = 'Search needs an internet connection. Try again.';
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
        decoration: const InputDecoration(
          labelText: 'Search for your city',
          prefixIcon: Icon(Icons.search),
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
