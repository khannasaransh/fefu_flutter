import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'city_picker.dart';
import 'lung_character.dart';
import 'theme.dart';
import 'words.dart';

enum _Step { intro, name, age, smoking, place, reminders }

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  var _step = _Step.intro;
  var _name = '', _age = '', _perDay = '';
  bool? _smokes;
  Place? _place;
  var _pickCity = false, _notFound = false, _busy = false;

  void _go(_Step step) => setState(() => _step = step);

  void _doesNotSmoke() {
    _smokes = false;
    _go(_Step.place);
  }

  Future<void> _locate() async {
    setState(() {
      _busy = true;
      _pickCity = _notFound = false;
    });
    final here = await ref.read(servicesProvider).places.current(ask: true);
    if (!mounted) return;
    // The user went back, or chose to pick a city, while this was looking.
    final moot = _step != _Step.place || _pickCity;
    setState(() {
      _busy = false;
      if (!moot) _pickCity = _notFound = here == null;
    });
    if (here != null && !moot) await _placed(here);
  }

  Future<void> _placed(Place place) async {
    _place = place;
    if (_smokes! && ref.read(servicesProvider).reminders.available) {
      _go(_Step.reminders);
    } else {
      await _finish();
    }
  }

  Future<void> _finish({bool notify = true}) async {
    setState(() => _busy = true);
    final app = ref.read(appProvider.notifier);
    await app.run((store) async {
      await store.completeOnboarding(
        lungName: _name.trim(),
        age: int.parse(_age),
        baseline: _smokes! ? double.parse(_perDay) : 0,
        place: _place!,
      );
      if (!notify) {
        await store.updatePrefs(
          notices: {for (final type in NoticeType.values) type: false},
        );
      }
    });
    await app.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final back = _step == _Step.intro
        ? null
        : BackButton(onPressed: () => _go(_Step.values[_step.index - 1]));
    return Scaffold(
      appBar: AppBar(
        leading: back,
        title: TweenAnimationBuilder<double>(
          tween: Tween(end: (_step.index + 1) / _Step.values.length),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          builder: (_, done, _) => LinearProgressIndicator(
            value: done,
            borderRadius: BorderRadius.circular(4),
            semanticsLabel: 'Setup progress',
          ),
        ),
      ),
      body: PageBody(
        key: ValueKey(_step),
        children: switch (_step) {
          _Step.intro => [
            Text(
              appName,
              textAlign: TextAlign.center,
              style: text.titleLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const ExcludeSemantics(
              child: SizedBox(
                height: 230,
                child: LungCharacter(health: 100, mood: Mood.happy),
              ),
            ),
            const SizedBox(height: 12),
            Text('Look after a digital lung', style: text.headlineMedium),
            const SizedBox(height: 16),
            const Text(
              'It breathes your air and shares your smoking habits. It ages '
              'ten days for each of yours, so you see early where they lead.',
            ),
            const SizedBox(height: 16),
            const Text(
              'Everything it shows is an estimate, not medical advice.',
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => _go(_Step.name),
              child: const Text('I understand'),
            ),
          ],
          _Step.name => _question(
            title: 'Name your lung',
            field: (done) => _field(
              onDone: done,
              label: 'Name',
              value: _name,
              onChanged: (v) => _name = v,
              maxLength: 20,
            ),
            ready: () => _name.trim().isNotEmpty,
            next: () => _go(_Step.age),
          ),
          _Step.age => _question(
            title: 'How old are you?',
            detail: 'Your lung starts healthy, at your age.',
            field: (done) => _field(
              onDone: done,
              label: 'Age',
              value: _age,
              onChanged: (v) => _age = v,
              digits: 3,
            ),
            problem: _age.length >= 2 && (int.parse(_age) < 18)
                ? 'This app is for people aged 18 and over.'
                : null,
            ready: () => switch (int.tryParse(_age)) {
              final age? => age >= 18 && age <= 110,
              null => false,
            },
            next: () => _go(_Step.smoking),
          ),
          _Step.smoking =>
            _smokes != true
                ? [
                    Text('Do you smoke?', style: text.headlineSmall),
                    const SizedBox(height: 24),
                    // Neither answer is the better one.
                    FilledButton.tonal(
                      onPressed: () => setState(() => _smokes = true),
                      child: const Text('Yes'),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonal(
                      onPressed: _doesNotSmoke,
                      child: const Text('No'),
                    ),
                  ]
                : [
                    ..._question(
                      title: 'How many cigarettes on a typical day?',
                      detail: 'Used for days when you log nothing.',
                      field: (done) => _field(
                        onDone: done,
                        label: 'Cigarettes a day',
                        value: _perDay,
                        onChanged: (v) => _perDay = v,
                        digits: 3,
                      ),
                      ready: () => (int.tryParse(_perDay) ?? 0) > 0,
                      next: () => _go(_Step.place),
                    ),
                    TextButton(
                      onPressed: _doesNotSmoke,
                      child: const Text('I don’t smoke'),
                    ),
                  ],
          _Step.place => [
            Text('Where do you breathe?', style: text.headlineSmall),
            const SizedBox(height: 12),
            const Text('Your lung needs the air quality around you.'),
            const SizedBox(height: 24),
            if (_pickCity) ...[
              if (_notFound) ...[
                const Text(
                  'Your area could not be found. Location may be off, or not '
                  'allowed for this app. Pick your city, or try again.',
                ),
                const SizedBox(height: 16),
              ],
              CityPicker(onPicked: _placed),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _locate,
                icon: const Icon(Icons.my_location),
                label: const Text('Use my location'),
              ),
            ] else ...[
              FilledButton.icon(
                onPressed: _busy ? null : _locate,
                icon: const Icon(Icons.my_location),
                label: Text(_busy ? 'Finding your area…' : 'Use my location'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => setState(() => _pickCity = true),
                child: const Text('Choose a city'),
              ),
            ],
            const SizedBox(height: 16),
            Text(locationUse, style: text.bodySmall),
          ],
          _Step.reminders => [
            Text('Reminders and good news', style: text.headlineSmall),
            const SizedBox(height: 12),
            const Text(
              'On days you log nothing, the app can ask in the evening whether '
              'you were smoke-free. Without an answer it assumes your usual '
              'amount.',
            ),
            const SizedBox(height: 12),
            const Text(
              'It can also tell you when your digital lung needs help, when a '
              'weekly step is over, and about milestones, such as 7 smoke-free '
              'days. You never get more than $noticesPerDay notifications a '
              'day.',
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy
                  ? null
                  : () async {
                      await ref.read(appProvider.notifier).askForReminders();
                      await _finish();
                    },
              child: const Text('Turn on reminders'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy ? null : () => _finish(notify: false),
              child: const Text('Not now'),
            ),
          ],
        },
      ),
    );
  }

  /// [ready] is asked again when Enter is pressed. That can be before the last
  /// key has been drawn, and the button still shows the answer before it.
  List<Widget> _question({
    required String title,
    String? detail,
    required Widget Function(VoidCallback onDone) field,
    String? problem,
    required bool Function() ready,
    required VoidCallback next,
  }) => [
    Text(title, style: Theme.of(context).textTheme.headlineSmall),
    if (detail != null) ...[const SizedBox(height: 12), Text(detail)],
    const SizedBox(height: 24),
    field(() {
      if (ready()) next();
    }),
    if (problem != null)
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(
          problem,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    const SizedBox(height: 24),
    FilledButton(
      onPressed: ready() ? next : null,
      child: const Text('Continue'),
    ),
  ];

  Widget _field({
    required String label,
    required String value,
    required ValueChanged<String> onChanged,
    required VoidCallback onDone,
    int? digits,
    int? maxLength,
  }) => TextFormField(
    initialValue: value,
    autofocus: true,
    maxLength: maxLength,
    onChanged: (v) => setState(() => onChanged(v)),
    onFieldSubmitted: (_) => onDone(),
    keyboardType: digits == null ? null : TextInputType.number,
    inputFormatters: digits == null
        ? null
        : [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(digits),
          ],
    decoration: InputDecoration(labelText: label),
  );
}
