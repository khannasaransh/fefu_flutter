import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import 'city_picker.dart';
import 'enter_key.dart';
import 'lung_character.dart';
import 'lung_shop_parts.dart';
import 'number_dialog.dart';
import 'privacy_screen.dart';
import 'sign_in.dart';
import 'theme.dart';
import 'words.dart';

enum _Step { intro, age, smoking, place, trial, reminders }

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  var _step = _Step.intro;
  var _age = '', _perDay = '';
  bool? _smokes;
  Place? _place;
  var _pickCity = false, _notFound = false, _busy = false;

  /// Only the location button waits for this: a city can be picked meanwhile.
  var _locating = false;

  void _go(_Step step) => setState(() => _step = step);

  void _back() {
    if (!_busy) _go(_steps[_steps.indexOf(_step) - 1]);
  }

  bool get _sells => ref.read(servicesProvider).shop.available;

  /// Only what this version of the app sells has free days, and only some
  /// devices can notify, so that the last question fills the bar everywhere.
  List<_Step> get _steps => [
    for (final step in _Step.values)
      if (switch (step) {
        _Step.trial => _sells,
        _Step.reminders => _asksAboutNotices,
        _ => true,
      })
        step,
  ];

  bool get _asksAboutNotices =>
      ref.read(servicesProvider).reminders.available &&
      (_smokes != false || _hasAirAlerts);

  void _doesNotSmoke() {
    _smokes = false;
    _go(_Step.place);
  }

  Future<void> _smokesThatMany() async {
    final isRight = await isNoTypo(
      context,
      int.parse(_perDay),
      above: asksAbove(),
    );
    if (isRight && mounted) _go(_Step.place);
  }

  Future<void> _signIn() async {
    setState(() => _busy = true);
    await signInWithGoogle(context, ref);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _pickCity = _notFound = false;
    });
    final here = await ref.read(servicesProvider).places.current(ask: true);
    if (!mounted) return;
    // The user went back, or chose to pick a city, while this was looking.
    final moot = _step != _Step.place || _pickCity;
    setState(() {
      _locating = false;
      if (!moot) _pickCity = _notFound = here == null;
    });
    if (here != null && !moot) await _placed(here);
  }

  bool get _hasAirAlerts {
    final services = ref.read(servicesProvider);
    return services.airAlerts.available && services.cloud != null;
  }

  Future<void> _placed(Place place) async {
    _place = place;
    if (_sells) {
      _go(_Step.trial);
    } else {
      await _askOrFinish();
    }
  }

  /// Nothing was paid for before, so the store may want to know of the free
  /// days first.
  Future<void> _startTrial() async {
    setState(() => _busy = true);
    final agreed = await ref.read(appProvider.notifier).startTrial();
    if (!mounted) return;
    setState(() => _busy = false);
    if (agreed) return _askOrFinish();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'The free days have not started, because $storeName did not '
            'confirm them. They cost nothing.',
          ),
        ),
      );
  }

  Future<void> _askOrFinish() async {
    if (_asksAboutNotices) {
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
        // Named after its look. "Your lung" could be taken for the user's own.
        lungName: appName,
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
        : BackButton(onPressed: _busy ? null : _back);
    // The system's back button goes one question back, too.
    return PopScope(
      canPop: _step == _Step.intro,
      onPopInvokedWithResult: (left, _) {
        if (!left) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: back,
          title: TweenAnimationBuilder<double>(
            tween: Tween(end: (_steps.indexOf(_step) + 1) / _steps.length),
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
                // A lung may be on its way back.
                onPressed: _busy ? null : () => _go(_Step.age),
                child: const Text('I understand'),
              ),
              TextButton(
                onPressed: () => showPrivacyPolicy(context),
                child: const Text('Privacy policy'),
              ),
              if (ref.watch(accountProvider).value case (
                :final google,
                signedOut: _,
              ))
                ...google == null
                    ? [
                        const SizedBox(height: 24),
                        const Text(
                          'Had a lung before? If you signed in with Google then, '
                          'it can come back.',
                          textAlign: TextAlign.center,
                        ),
                        TextButton(
                          onPressed: _busy ? null : _signIn,
                          child: Text(
                            _busy ? 'Signing in…' : 'Sign in with Google',
                          ),
                        ),
                      ]
                    : [
                        const SizedBox(height: 24),
                        Text(
                          'Signed in with Google'
                          '${google.email == null ? '' : ' as ${google.email}'}. '
                          'Your new lung will be kept there.',
                          textAlign: TextAlign.center,
                        ),
                      ],
            ],
            _Step.age => _question(
              title: 'How old are you?',
              detail: 'Your lung starts healthy, at your age.',
              field: (done, ready) => _field(
                ready: ready,
                onDone: done,
                label: 'Age',
                value: _age,
                onChanged: (v) => _age = v,
                digits: 3,
              ),
              problem: switch (int.tryParse(_age)) {
                final age? when _age.length >= 2 && age < 18 =>
                  'This app is for people aged 18 and over.',
                final age? when age > 110 => 'Enter an age up to 110.',
                _ => null,
              },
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
                        field: (done, ready) => _field(
                          ready: ready && int.parse(_perDay) <= asksAbove(),
                          onDone: done,
                          label: 'Cigarettes a day',
                          value: _perDay,
                          onChanged: (v) => _perDay = v,
                          digits: 3,
                        ),
                        ready: () => (int.tryParse(_perDay) ?? 0) > 0,
                        next: _smokesThatMany,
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
                  const PlaceNotFound(),
                  const SizedBox(height: 16),
                ],
                CityPicker(onPicked: _placed),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: _locating ? null : _locate,
                  icon: const Icon(Icons.my_location),
                  label: const Text('Use my location'),
                ),
              ] else ...[
                FilledButton.icon(
                  onPressed: _locating ? null : _locate,
                  icon: const Icon(Icons.my_location),
                  label: Text(
                    _locating ? 'Finding your area…' : 'Use my location',
                  ),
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
            _Step.trial => _trial(
              ref.watch(appProvider).value?.owned ?? const Ownership(),
            ),
            _Step.reminders => [
              Text(
                _smokes!
                    ? 'Reminders and good news'
                    : 'Air alerts and good news',
                style: text.headlineSmall,
              ),
              const SizedBox(height: 16),
              Points([
                if (_smokes!)
                  'In the evening, if you logged nothing: were you '
                      'smoke-free?',
                if (_hasAirAlerts)
                  'In the morning, when the air is much worse than last week',
                'When your digital lung needs help, or a weekly step is over',
                'Milestones, such as '
                    '${_smokes! ? '7 smoke-free days' : 'fewer years lost'}',
              ]),
              const SizedBox(height: 16),
              const Text(
                'Never more than $noticesPerDay a day. You can change each one in '
                'Settings.',
              ),
              if (_hasAirAlerts) ...[
                const SizedBox(height: 12),
                Text(
                  'Air alerts are sent through Google’s Firebase, which gives '
                  'this phone an address for them.',
                  style: text.bodySmall,
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () async {
                        await ref.read(appProvider.notifier).askForReminders();
                        await _finish();
                      },
                child: Text(_smokes! ? 'Turn on reminders' : 'Turn on alerts'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _busy ? null : () => _finish(notify: false),
                child: const Text('Not now'),
              ),
            ],
          },
        ),
      ),
    );
  }

  /// What the lung costs after its free days. Someone who has bought one before
  /// gets no more of them.
  List<Widget> _trial(Ownership owned) {
    final text = Theme.of(context).textTheme;
    if (owned.hasRight) {
      return [
        Text('Your purchase is back', style: text.headlineSmall),
        const SizedBox(height: 12),
        const Text(
          'A new lung starts with it, and you do not pay again. The records of '
          'an earlier one only come back when you sign in with Google.',
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _askOrFinish,
          child: const Text('Continue'),
        ),
      ];
    }
    final free = owned.offersTrial;
    return [
      Text(
        free ? '$trialDays days free' : 'Your lung starts paused',
        style: text.headlineSmall,
      ),
      const SizedBox(height: 12),
      Text(
        free
            ? 'Then your lung pauses until you buy it. A paused lung does not '
                  'age, get sick or die. Nothing is charged by itself.'
            : 'You have bought a lung before, so there are no free days. A '
                  'paused lung does not age, get sick or die until you buy it. '
                  'Nothing is charged by itself.',
      ),
      const SizedBox(height: 16),
      PriceOf(
        owned.next,
        builder: (price, prices) => Points([
          'It costs $price, once. No subscription.',
          nextCosts(owned.next, prices),
          stillFree,
        ]),
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: _busy
            ? null
            : free
            ? _startTrial
            : _askOrFinish,
        child: Text(free ? 'Start $trialDays free days' : 'Continue'),
      ),
      const SizedBox(height: 12),
      const Text(
        'Got a lung as a gift? You can enter its code in Settings right after '
        'this.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 12),
      RestorePurchase(onDone: () {}),
    ];
  }

  /// [ready] is asked again when Enter is pressed. That can be before the last
  /// key has been drawn, and the button still shows the answer before it.
  List<Widget> _question({
    required String title,
    String? detail,
    required Widget Function(VoidCallback onDone, bool ready) field,
    String? problem,
    required bool Function() ready,
    required VoidCallback next,
  }) => [
    Text(title, style: Theme.of(context).textTheme.headlineSmall),
    if (detail != null) ...[const SizedBox(height: 12), Text(detail)],
    const SizedBox(height: 24),
    field(() {
      if (ready()) next();
    }, ready()),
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
    required bool ready,
    required VoidCallback onDone,
    required int digits,
  }) => TextFormField(
    initialValue: value,
    autofocus: true,
    onChanged: (v) => setState(() => onChanged(v)),
    onEditingComplete: stayUntil(ready),
    onFieldSubmitted: (_) => onDone(),
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(digits),
    ],
    decoration: InputDecoration(labelText: label),
  );
}
