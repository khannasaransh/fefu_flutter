import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import 'app_controller.dart';
import 'data/app_state.dart';
import 'data/notices.dart';
import 'ui/breathe_screen.dart';
import 'ui/catch_up_screen.dart';
import 'ui/compare_screen.dart';
import 'ui/craving_screen.dart';
import 'ui/explore_screen.dart';
import 'ui/gifts_screen.dart';
import 'ui/home_screen.dart';
import 'ui/looks_screen.dart';
import 'ui/memorial_screen.dart';
import 'ui/motion.dart';
import 'ui/new_lung_screen.dart';
import 'ui/onboarding_screen.dart';
import 'ui/plan_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/share_screen.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';
import 'ui/trends_screen.dart';
import 'ui/triggers_screen.dart';
import 'ui/use_code_screen.dart';
import 'ui/week_summary_screen.dart';
import 'ui/words.dart';

export 'app_controller.dart' show Services;

class LungApp extends StatelessWidget {
  const LungApp({super.key, required this.services});
  final Services services;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [servicesProvider.overrideWithValue(services)],
    child: const _App(),
  );
}

class _App extends ConsumerStatefulWidget {
  const _App();
  @override
  ConsumerState<_App> createState() => _AppState();
}

class _AppState extends ConsumerState<_App> {
  final _phase = ValueNotifier<AppPhase?>(null);
  late final AppLifecycleListener _lifecycle;
  late final Timer _clock;
  late Timer _midnight;
  late final List<StreamSubscription<NoticeType>> _taps;

  /// Where a tapped notification leads, and whether the app is there yet. Kept
  /// until the next update, which can bring questions that come first.
  String? _tapped;
  var _followed = false;

  /// The page of the browser's address when the app was opened there, or a link
  /// to a gift. It waits until the lung is loaded, and a gift until there is
  /// one.
  String? _opened;

  /// Screens that show nothing without a living lung.
  static const _aboutTheLung = {
    '/explore',
    '/looks',
    '/compare',
    '/week',
    '/share',
  };

  late final _router = GoRouter(
    initialLocation: '/loading',
    refreshListenable: _phase,
    redirect: (context, state) {
      final path = state.uri.path;
      const gates = {'/loading', '/welcome', '/catch-up', '/memorial'};
      if (_phase.value == null && path != '/' && !gates.contains(path) ||
          path == '/gift' && !_canGoTo(path)) {
        // Without the app's own name in front, which only links have.
        _opened = Uri(path: path, query: state.uri.query).toString();
      }
      return switch (_phase.value) {
        null => path == '/loading' ? null : '/loading',
        AppPhase.onboarding => path == '/welcome' ? null : '/welcome',
        AppPhase.catchUp => path == '/catch-up' ? null : '/catch-up',
        AppPhase.dead =>
          const {'/memorial', '/new-lung', '/gift'}.contains(path)
              ? null
              : '/memorial',
        AppPhase.noLung =>
          gates.contains(path) || _aboutTheLung.contains(path) ? '/' : null,
        AppPhase.alive => gates.contains(path) ? '/' : null,
      };
    },
    routes: [
      GoRoute(path: '/loading', builder: (_, _) => const _Loading()),
      GoRoute(
        path: '/welcome',
        pageBuilder: (_, state) => fadePage(state, const OnboardingScreen()),
      ),
      GoRoute(
        path: '/catch-up',
        pageBuilder: (_, state) => fadePage(state, const CatchUpScreen()),
      ),
      GoRoute(
        path: '/memorial',
        pageBuilder: (_, state) => fadePage(state, const MemorialScreen()),
      ),
      GoRoute(
        path: '/new-lung',
        // There is nothing to do for a lung that lives and is paid for.
        redirect: (_, _) {
          final app = ref.read(appProvider).value;
          return app?.phase == AppPhase.alive && !app!.owned.needsPaying
              ? '/'
              : null;
        },
        pageBuilder: (_, state) => fadePage(state, const NewLungScreen()),
      ),
      GoRoute(
        path: '/gift',
        pageBuilder: (_, state) => fadePage(
          state,
          UseCodeScreen(
            // Another link while it is open starts again.
            key: ValueKey(state.uri.query),
            code: state.uri.queryParameters['code'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/gifts',
        pageBuilder: (_, state) => fadePage(state, const GiftsScreen()),
      ),
      GoRoute(
        path: '/gift-card',
        pageBuilder: (_, state) => fadePage(
          state,
          GiftCardScreen(giftId: state.uri.queryParameters['id']),
        ),
      ),
      GoRoute(
        path: '/explore',
        pageBuilder: (_, state) => circlePage(state, const ExploreScreen()),
      ),
      GoRoute(
        path: '/looks',
        pageBuilder: (_, state) => circlePage(state, const LooksScreen()),
      ),
      GoRoute(
        path: '/compare',
        pageBuilder: (_, state) => circlePage(state, const CompareScreen()),
      ),
      GoRoute(
        path: '/week',
        pageBuilder: (_, state) => circlePage(state, const WeekSummaryScreen()),
      ),
      GoRoute(
        path: '/triggers',
        pageBuilder: (_, state) => circlePage(state, const TriggersScreen()),
      ),
      GoRoute(
        path: '/breathe',
        pageBuilder: (_, state) => circlePage(state, const BreatheScreen()),
      ),
      GoRoute(
        path: '/craving',
        pageBuilder: (_, state) => circlePage(
          state,
          CravingScreen(cravingId: state.uri.queryParameters['id']),
        ),
      ),
      GoRoute(
        path: '/share',
        pageBuilder: (_, state) => circlePage(
          state,
          ShareScreen(
            milestoneId: state.uri.queryParameters['milestone'],
            week: state.uri.queryParameters['week'],
            comparison: state.uri.queryParameters.containsKey('comparison'),
          ),
        ),
      ),
      StatefulShellRoute(
        pageBuilder: (_, state, tabs) => fadePage(state, Shell(tabs: tabs)),
        navigatorContainerBuilder: (_, tabs, children) =>
            TabSwitch(index: tabs.currentIndex, children: children),
        branches: [
          for (final (path, screen) in [
            ('/', const HomeScreen()),
            ('/plan', const PlanScreen()),
            ('/trends', const TrendsScreen()),
            ('/settings', const SettingsScreen()),
          ])
            StatefulShellBranch(
              routes: [GoRoute(path: path, builder: (_, _) => screen)],
            ),
        ],
      ),
    ],
  );

  @override
  void initState() {
    super.initState();
    // A web page that is loaded again stays where it was, also on a screen that
    // was opened on top of another.
    GoRouter.optionURLReflectsImperativeAPIs = true;
    void refresh() => ref.read(appProvider.notifier).refresh();
    _lifecycle = AppLifecycleListener(
      onResume: refresh,
      onHide: () => ref.read(appProvider.notifier).backUp(),
    );
    // The lung keeps ageing while the app stays open. Out of sight it waits:
    // planning notifications again clears those that are still unread.
    void refreshInSight() {
      final seen = WidgetsBinding.instance.lifecycleState;
      if (seen != AppLifecycleState.hidden &&
          seen != AppLifecycleState.paused) {
        refresh();
      }
    }

    _clock = Timer.periodic(
      const Duration(minutes: 10),
      (_) => refreshInSight(),
    );
    // A new day starts at once, or answers would still be about the last one.
    void awaitMidnight() {
      final now = ref.read(servicesProvider).store.now;
      final wait = dayStart(dayOf(now) + 1).difference(now);
      _midnight = Timer(wait + const Duration(seconds: 1), () {
        refreshInSight();
        awaitMidnight();
      });
    }

    awaitMidnight();
    final Services(:reminders, :airAlerts) = ref.read(servicesProvider);
    _taps = [
      for (final taps in [reminders.tapped(), airAlerts.tapped()])
        taps.listen(
          _tap,
          onError: (Object e) => debugPrint('Taps are not known: $e'),
        ),
    ];
  }

  void _tap(NoticeType type) {
    _tapped = switch (type) {
      NoticeType.step => '/plan',
      // Its news, its questions, its air and how it is doing are all there.
      NoticeType.critical ||
      NoticeType.eveningCheck ||
      NoticeType.infection ||
      NoticeType.milestone ||
      NoticeType.air => '/',
    };
    _followed = false;
    _followTap();
  }

  bool get _canFollow =>
      _phase.value == AppPhase.alive || _phase.value == AppPhase.noLung;

  /// Also after a death, when someone may have a gift for them.
  bool _canGoTo(String path) =>
      _canFollow || path == '/gift' && _phase.value == AppPhase.dead;

  void _followTap() {
    final path = _tapped;
    if (path == null || _followed) return;
    if (_canFollow) {
      _followed = true;
      _router.go(path);
    }
  }

  @override
  void dispose() {
    for (final taps in _taps) {
      unawaited(taps.cancel());
    }
    _clock.cancel();
    _midnight.cancel();
    _lifecycle.dispose();
    _router.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(appProvider, (_, next) {
      _phase.value = next.value?.phase;
      if (_phase.value != null) {
        final opened = _opened;
        final path = opened == null ? null : Uri.parse(opened).path;
        // Questions about the lung come first, and lead home afterwards. Only
        // a gift waits for them.
        if (path != '/gift' || _canGoTo('/gift')) _opened = null;
        // A page that the browser brings back later goes on with a craving, but
        // must not start one: that is stored.
        final app = next.requireValue;
        final startsCraving =
            opened == '/craving' && app.cravings.underWayAt(app.at) == null;
        if (path != null && _canGoTo(path) && !startsCraving) {
          _router.go(opened!);
        }
      }
      if (!_canFollow) {
        _followed = false;
      } else if (_followed) {
        _tapped = null;
      }
      _followTap();
    });
    return MaterialApp.router(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: lungTheme(Brightness.light),
      darkTheme: lungTheme(Brightness.dark),
      routerConfig: _router,
      builder: (context, page) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        final icons = dark ? Brightness.light : Brightness.dark;
        return AnnotatedRegion(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: icons,
            statusBarBrightness: Theme.of(context).brightness,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: icons,
          ),
          child: page!,
        );
      },
    );
  }
}

class _Loading extends ConsumerWidget {
  const _Loading();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failed = ref.watch(appProvider).hasError;
    return Scaffold(
      body: Center(
        child: failed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 16,
                children: [
                  const Text('Your lung could not be loaded.'),
                  FilledButton(
                    onPressed: () => ref.invalidate(appProvider),
                    child: const Text('Try again'),
                  ),
                ],
              )
            : const CircularProgressIndicator(),
      ),
    );
  }
}
