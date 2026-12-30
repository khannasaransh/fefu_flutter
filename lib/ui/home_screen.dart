import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import '../data/lung_facts.dart';
import 'craving_screen.dart';
import 'hold_to_log.dart';
import 'lung_character.dart';
import 'motion.dart';
import 'number_dialog.dart';
import 'open_sky.dart';
import 'place_sheet.dart';
import 'share_card.dart';
import 'share_screen.dart';
import 'trigger_chips.dart';
import 'trigger_words.dart';
import 'week_summary_screen.dart';
import 'words.dart';

/// The lung standing in the air it breathes. On phones the details slide up
/// from below and there are no tabs; wide windows show them at the side
/// (ADR-0028).
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _sheet = DraggableScrollableController();
  final _buttons = GlobalKey();

  /// The size of the window for which a message was put above the buttons.
  Size? _saidIn;
  var _coughs = 0;

  /// The cigarette that was logged last here, until the user has said what set
  /// it off or has put the question away.
  String? _asksAbout;

  @override
  void dispose() {
    _sheet.dispose();
    _up.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(AppStore) change) =>
      ref.read(appProvider.notifier).run(change);

  /// For answers about the day that is shown here.
  Future<void> _runToday(Future<void> Function(AppStore) change) =>
      ref.read(appProvider.notifier).runToday(change);

  /// How much of the screen the sheet covers when it is down.
  var _low = 0.0;

  bool get _isUp => _sheet.isAttached && _sheet.size > _low + 0.05;

  /// [_isUp], for what is built around the sheet.
  final _up = ValueNotifier(false);

  /// The sheet can also move while it is laid out, when nothing around it may
  /// change.
  void _follow() {
    if (_up.value == _isUp) return;
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) {
        if (mounted) _up.value = _isUp;
      });
    } else {
      _up.value = _isUp;
    }
  }

  @override
  void initState() {
    super.initState();
    _sheet.addListener(_follow);
  }

  void _moveSheet(double to) => _sheet.animateTo(
    to,
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOut,
  );

  /// A sheet that is down stays down when the height changes, as it does for a
  /// moment while the tabs of the other screens come in.
  void _lowTo(double low) {
    if (low == _low) return;
    final wasUp = _isUp;
    _low = low;
    if (wasUp || !_sheet.isAttached) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _sheet.isAttached) _sheet.jumpTo(_low);
    });
  }

  /// Leaves for another screen, and lets the lung be in sight again after it.
  void _leave(VoidCallback open) {
    if (_isUp) _sheet.jumpTo(_low);
    open();
  }

  /// Starts from [soFar], or from nothing when the user has yet to answer.
  Future<void> _setTotal([int? soFar]) async {
    final app = ref.read(appProvider).value;
    final shown = app?.at;
    final count = await askNumber(
      context,
      title: 'Cigarettes smoked today',
      label: 'So far',
      initial: soFar,
      askAbove: asksAbove(max(app?.habits.baseline ?? 0, soFar ?? 0)),
      when: 'today',
    );
    if (count == null) return;
    await ref
        .read(appProvider.notifier)
        .runToday(
          (s) => s.setTodayTotal(count),
          day: shown == null ? null : dayOf(shown),
        );
  }

  Future<void> _log() async {
    setState(() => _coughs++);
    // Its "Change" is about the one before.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    // Logged first, and only then asked about.
    late final String logged;
    await _run((s) async => logged = await s.logCigarette());
    if (mounted) setState(() => _asksAbout = logged);
  }

  /// In a window of another shape the message would be in the way.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    if (_saidIn == null || _saidIn == size) return;
    _saidIn = null;
    final messenger = ScaffoldMessenger.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (messenger.mounted) messenger.removeCurrentSnackBar();
    });
  }

  /// Where a sheet has no place, the buttons are at the bottom. A message then
  /// comes above them, and not in front of them.
  void _say(
    String text, {
    required int seconds,
    SnackBarAction? action,
  }) => WidgetsBinding.instance
    // The buttons are where they stay once the question about a cigarette has
    // gone.
    ..addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _buttons.currentContext?.findRenderObject() as RenderBox?;
      final screen = MediaQuery.sizeOf(context);
      EdgeInsets? margin;
      _saidIn = null;
      if (box != null && !_sheet.isAttached) {
        _saidIn = screen;
        final at = box.localToGlobal(Offset.zero);
        final below =
            screen.height - at.dy - MediaQuery.viewPaddingOf(context).bottom;
        final right = at.dx + box.size.width;
        // As wide as it needs to be flat, also above a narrow column.
        final home = context.findRenderObject()! as RenderBox;
        final edge = home.localToGlobal(Offset.zero).dx + 16;
        margin = EdgeInsets.fromLTRB(
          max(edge, min(at.dx, right - _messageWidth)),
          0,
          screen.width - right,
          // It has to stay on the screen, however large the text.
          min(below + 4, screen.height / 2),
        );
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: Duration(seconds: seconds),
            persist: false,
            margin: margin,
            content: Text(text),
            action: action,
          ),
        );
    })
    ..ensureVisualUpdate();

  Future<void> _pickTrigger(Cigarette cigarette, Trigger? trigger) async {
    setState(() => _asksAbout = null);
    await _run((s) => s.setTrigger(cigarette.id, trigger));
    if (!mounted) return;
    _say(
      trigger == null
          ? 'Reason removed'
          : 'Noted: ${triggerName(trigger).toLowerCase()}',
      seconds: 4,
      action: SnackBarAction(
        label: 'Change',
        onPressed: () {
          if (mounted) setState(() => _asksAbout = cigarette.id);
        },
      ),
    );
  }

  void _heldTooShort() => _say('Keep holding to log a cigarette.', seconds: 2);

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    final today = app?.today;
    if (app == null || today == null) return const Scaffold();
    // None after a death, while the user does not want a new one.
    final lung = app.lung;
    Widget sky([ValueListenable<double>? lift]) =>
        ChangingSky(pm25: today.pm25, backdrop: app.backdrop, lift: lift);

    return ValueListenableBuilder(
      valueListenable: _up,
      // The system's back button first lowers the sheet.
      builder: (_, up, screen) => PopScope(
        canPop: !up,
        onPopInvokedWithResult: (left, _) {
          if (!left && _isUp) _moveSheet(_low);
        },
        child: screen!,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: LayoutBuilder(
          builder: (context, box) {
            // A low window has no height to spare for a sheet. The lung and its
            // words still need room side by side there.
            if (box.maxWidth >= (box.maxHeight < 480 ? 625 : 680)) {
              // It may have been up when the phone was turned, and is only gone
              // after this frame.
              if (_up.value) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _up.value = _isUp;
                });
              }
              return Row(
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        sky(),
                        SafeArea(child: _stage(app, today)),
                      ],
                    ),
                  ),
                  if (lung != null)
                    SizedBox(
                      width: min(340, box.maxWidth * 0.36),
                      child: SafeArea(
                        left: false,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
                          children: [
                            _YearsLost(state: lung.state, paused: app.isPaused),
                            const SizedBox(height: 16),
                            _Meanings(lung, paused: app.isPaused),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            }
            final inset = MediaQuery.paddingOf(context).bottom;
            final grown = _grown(context);
            // What shows of the sheet when it is down: its handle, the years
            // lost and the disclaimer. Only the handle where the lung and
            // its buttons need the height, of which there is one more for help
            // with a craving.
            final figures = 72 * grown + 16;
            final roomy =
                lung != null &&
                box.maxHeight - _handleHeight - figures - inset >
                    370 + 190 * grown + (app.offersCravingHelp ? 44 : 0);
            final peek = _handleHeight + (roomy ? figures : 0) + inset;
            final low = min(peek / box.maxHeight, 0.5);
            _lowTo(low);
            final lift = _Lift(_sheet, low);
            String about({required bool up}) =>
                '${up ? 'Less' : 'More'} about ${lung?.name ?? appName}';
            return Stack(
              fit: StackFit.expand,
              children: [
                sky(lift),
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: low * box.maxHeight),
                    child: _stage(app, today),
                  ),
                ),
                DraggableScrollableSheet(
                  controller: _sheet,
                  initialChildSize: low,
                  minChildSize: low,
                  maxChildSize: _raised,
                  snap: true,
                  builder: (context, scroll) => _Sheet(
                    scroll: scroll,
                    handle: ValueListenableBuilder(
                      valueListenable: _up,
                      builder: (_, up, child) => Tooltip(
                        // The button says it itself. A tooltip would say it
                        // beside the button, which then has no name.
                        excludeFromSemantics: true,
                        message: about(up: up),
                        child: child,
                      ),
                      child: TextButton.icon(
                        onPressed: () => _moveSheet(_isUp ? low : _raised),
                        iconAlignment: IconAlignment.end,
                        icon: ListenableBuilder(
                          listenable: _sheet,
                          builder: (_, _) => Icon(
                            _isUp
                                ? Icons.keyboard_arrow_down
                                : Icons.keyboard_arrow_up,
                          ),
                        ),
                        label: ListenableBuilder(
                          listenable: _sheet,
                          builder: (_, _) => Text(
                            _isUp ? 'Less' : 'More',
                            semanticsLabel: about(up: _isUp),
                          ),
                        ),
                      ),
                    ),
                    children: [
                      // Whatever comes next stays out of sight behind the
                      // system's bar: the figures, or the links below them.
                      if (!roomy) _BarGap(lift: lift, height: inset),
                      ..._details(
                        app,
                        gap: roomy ? _BarGap(lift: lift, height: inset) : null,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stage(AppSnapshot app, ResolvedDay today) {
    final tally = _Tally(
      app: app,
      today: today,
      onSetTotal: () => _setTotal(today.logged ?? 0),
      onUndo: () => _runToday((s) => s.undoCigarette()),
    );
    // One at a time. Questions first: the lung goes by their answers, and what
    // happened with a craving can answer the one about the day.
    final unanswered = app.unansweredCraving, week = app.newWeek;
    // Gone when it was undone, or is not the last one of today any more.
    final last = app.triggers.lastToday;
    final asksTrigger = last != null && last.id == _asksAbout;
    Widget? cardIn(double width) => asksTrigger
        ? _TriggerCard(
            picked: last.trigger,
            onPick: (trigger) => _pickTrigger(last, trigger),
            onClose: () => setState(() => _asksAbout = null),
          )
        : unanswered != null
        ? _CravingCard(
            craving: unanswered,
            onClose: () =>
                _run((s) => s.endCraving(unanswered.id, CravingEnd.noAnswer)),
          )
        : app.askSmokeFree
        ? _EveningCard(
            onYes: () => _runToday((s) => s.confirmSmokeFree()),
            onNo: _setTotal,
          )
        : app.news.isNotEmpty
        ? _NewsCard(
            icon: Icons.flag,
            title: milestoneTitle(app.news.first),
            text: app.news.length > 1
                ? app.news.skip(1).map(milestoneTitle).join('\n')
                : 'All milestones are in Trends',
            // Where the words would have no room beside it, Trends has it.
            share:
                310 * _grown(context) <= width &&
                    milestoneCard(app, app.news.first) != null
                ? ShareMilestone(app.news.first)
                : null,
            onOpen: () {
              context.go('/trends');
              _run((s) => s.closeNews());
            },
            onClose: () => _run((s) => s.closeNews()),
          )
        : week != null
        ? _NewsCard(
            icon: Icons.calendar_today,
            title: 'Your week is over',
            text: weekLine(week),
            // The screen puts it away.
            onOpen: () => context.push('/week'),
            onClose: () => _run((s) => s.closeWeek(week.number)),
          )
        : null;
    final actions = _Actions(
      app: app,
      worn: today.n95,
      quiet: !app.habits.smokes && (today.logged ?? 0) == 0,
      onLog: _log,
      onShort: _heldTooShort,
      onN95: () => _runToday((s) => s.setN95(!today.n95)),
    );
    // Gives its room to the question about the one just smoked, or little of the
    // lung would be left.
    final craving = app.offersCravingHelp && !asksTrigger
        ? CravingButton(color: Theme.of(context).colorScheme.surface)
        : null;

    Widget view({required double least}) => switch (app.lung) {
      null => const _NoLung(),
      final lung => _LungView(
        app: app,
        lung: lung,
        coughs: _coughs,
        least: least,
      ),
    };
    return LayoutBuilder(
      builder: (context, box) {
        // Low and wide, such as a phone on its side: the lung goes beside the
        // words, so neither gets squeezed.
        if (box.maxHeight < 560 && box.maxWidth >= 400) {
          // Large text over the lung would leave it no height.
          final large = MediaQuery.textScalerOf(context).scale(10) > 13;
          // The row without its margins. The question about a cigarette has
          // many answers, and gets more of it.
          final room = box.maxWidth - 44;
          final left = room * (asksTrigger ? 0.41 : 0.5), right = room - left;
          final card = cardIn(right);
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Row(
              children: [
                SizedBox(
                  width: left,
                  child: Column(
                    children: [
                      if (!large)
                        _TopRow(
                          app: app,
                          today: today,
                          width: left,
                          isNarrow: true,
                        ),
                      Expanded(child: view(least: 170)),
                      ?craving,
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            child: Column(
                              children: [
                                // Asked only now, and out of sight below the
                                // number.
                                if (asksTrigger) ?card,
                                tally,
                                if (!asksTrigger) ?card,
                                // Not below the lung, which needs that height.
                                if (app.lung case final lung?)
                                  _LungWords(app: app, lung: lung),
                                if (card == null && box.maxHeight >= 430)
                                  _LungFact(app: app, today: today),
                                // Today's number comes first.
                                if (large)
                                  _TopRow(
                                    app: app,
                                    today: today,
                                    width: right,
                                    isStacked: true,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      KeyedSubtree(key: _buttons, child: actions),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        final card = cardIn(box.maxWidth - 40);
        // The fact must not take the lung's room. With little of it, a calm
        // lung lets its face say how it feels, and the fact stands there.
        final isTall = box.maxHeight >= 640 * _grown(context);
        final isCalm = app.mood == Mood.happy || app.mood == Mood.content;
        final factOnly =
            !isTall &&
            card == null &&
            isCalm &&
            !app.isPaused &&
            box.maxHeight >= 500 * _grown(context);
        // Fills the height when there is room, and scrolls when there is not.
        // The buttons stay in reach either way.
        return Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                      child: Column(
                        children: [
                          Reveal(
                            order: 2,
                            from: const Offset(0, -14),
                            child: _TopRow(
                              app: app,
                              today: today,
                              width: box.maxWidth - 40,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Reveal(order: 3, child: tally),
                          _UnderSheet(
                            up: _up,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 380),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              transitionBuilder: (card, open) => FadeTransition(
                                opacity: open,
                                child: SizeTransition(
                                  sizeFactor: open,
                                  alignment: Alignment.topCenter,
                                  child: card,
                                ),
                              ),
                              child: card == null
                                  ? const SizedBox(width: double.infinity)
                                  : Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      child: card,
                                    ),
                            ),
                          ),
                          Expanded(
                            child: _UnderSheet(
                              up: _up,
                              child: view(least: card == null ? 170 : 150),
                            ),
                          ),
                          // Beside a card the lung keeps its room, and says
                          // less.
                          if (app.lung case final lung?)
                            _UnderSheet(
                              up: _up,
                              child: _LungWords(
                                app: app,
                                lung: lung,
                                quiet: card != null || factOnly,
                              ),
                            ),
                          if (card == null && (isTall || factOnly))
                            _UnderSheet(
                              up: _up,
                              child: _LungFact(app: app, today: today),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Reveal(
                order: 5,
                from: const Offset(0, 26),
                child: _UnderSheet(
                  up: _up,
                  child: Column(key: _buttons, children: [?craving, actions]),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// [gap] keeps the links out of sight while only the figures show.
  List<Widget> _details(AppSnapshot app, {Widget? gap}) {
    Widget link(
      IconData icon,
      String title,
      String detail,
      void Function(BuildContext) open,
    ) => Builder(
      builder: (context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(detail),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _leave(() => open(context)),
      ),
    );
    return [
      if (app.lung case final lung?) ...[
        _YearsLost(
          state: lung.state,
          paused: app.isPaused,
          onExplain: () => _explain(app, lung),
        ),
        const SizedBox(height: 12),
      ],
      ?gap,
      link(
        Icons.show_chart,
        'Trends',
        'Day by day, and past lungs',
        (context) => context.go('/trends'),
      ),
      // It shows the living lung in each look.
      if (app.lung != null)
        link(
          Icons.palette_outlined,
          'Lung and background',
          'Change how it looks',
          (context) => context.push('/looks', extra: openFrom(context)),
        ),
      link(
        Icons.settings,
        'Settings',
        'City, habits and reminders',
        (context) => context.go('/settings'),
      ),
      SizedBox(height: 16 + MediaQuery.paddingOf(context).bottom),
    ];
  }

  Future<void> _explain(AppSnapshot app, Lung lung) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: _Meanings(lung, paused: app.isPaused),
          ),
        ),
      );
}

/// How many times taller text is than usual. Android makes small text grow more
/// than large text, so it goes by the size that most of it has.
double _grown(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) / 14;

const _handleHeight = 40.0;

/// Room for a short message with its button beside it.
const _messageWidth = 420.0;

/// How much of the screen the sheet covers when it is up.
const _raised = 0.6;

/// What the sheet covers while it is [up]. Nobody sees it then, so a screen
/// reader must not read it and a keyboard must not get to it either.
class _UnderSheet extends StatelessWidget {
  const _UnderSheet({required this.up, required this.child});
  final ValueListenable<bool> up;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: up,
    builder: (_, up, child) => ExcludeFocus(
      excluding: up,
      child: ExcludeSemantics(excluding: up, child: child),
    ),
    child: child,
  );
}

/// How far the sheet has come up from [low], from 0 to 1.
class _Lift implements ValueListenable<double> {
  _Lift(this.sheet, this.low);
  final DraggableScrollableController sheet;
  final double low;

  @override
  void addListener(VoidCallback listener) => sheet.addListener(listener);
  @override
  void removeListener(VoidCallback listener) => sheet.removeListener(listener);

  @override
  double get value => sheet.isAttached
      ? ((sheet.size - low) / (_raised - low)).clamp(0.0, 1.0)
      : 0;

  @override
  bool operator ==(Object other) =>
      other is _Lift && other.sheet == sheet && other.low == low;
  @override
  int get hashCode => Object.hash(sheet, low);
}

/// Room for the system's bar while the sheet is down. It closes as the sheet
/// comes up, where the bar covers nothing any more.
class _BarGap extends StatelessWidget {
  const _BarGap({required this.lift, required this.height});
  final ValueListenable<double> lift;
  final double height;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: lift,
    builder: (_, up, _) => SizedBox(height: height * (1 - up)),
  );
}

/// Where the air is from, and what the official index calls it.
class _TopRow extends StatelessWidget {
  const _TopRow({
    required this.app,
    required this.today,
    required this.width,
    this.isNarrow = false,
    this.isStacked = false,
  });
  final AppSnapshot app;
  final ResolvedDay today;

  /// The room there is for both.
  final double width;

  /// Shows only the number of the air, or neither that nor the city would be
  /// whole. A tap says the rest.
  final bool isNarrow;

  /// The air goes below the place, where neither fits beside the other.
  final bool isStacked;

  static const _gap = 8.0, _icon = 18.0, _iconGap = 4.0;

  /// How wide the place is with its icons, when nothing of it is cut off.
  double _placeWidth(BuildContext context, String name, TextStyle? style) {
    final text = TextPainter(
      text: TextSpan(text: name, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = text.width;
    text.dispose();
    return (width + 2 * (_icon + 2 * _iconGap)).ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final index = aqi(app.aqiScale, today.pm25);
    final air =
        'AQI ${index.value} · ${index.label}'
        '${today.airEstimated ? ' · latest known' : ''}';
    final bold = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
    );
    final name = app.place?.shortLabel ?? 'Set your city';
    final place = InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () => choosePlace(context),
      child: Semantics(
        button: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 14,
            horizontal: _iconGap,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: _iconGap,
            children: [
              Icon(
                Icons.location_on,
                size: _icon,
                color: theme.colorScheme.primary,
              ),
              Flexible(
                child: Text(
                  name,
                  // Never broken in the middle of a word.
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: bold,
                ),
              ),
              const Icon(Icons.keyboard_arrow_down, size: _icon),
            ],
          ),
        ),
      ),
    );
    final pill = today.pm25 == 0
        ? null
        : _Pill(
            child: isNarrow
                ? Tooltip(
                    message: air,
                    triggerMode: TooltipTriggerMode.tap,
                    excludeFromSemantics: true,
                    child: Text(
                      'AQI ${index.value}',
                      semanticsLabel: air,
                      style: bold,
                    ),
                  )
                : Text(air, style: bold),
          );
    if (isStacked) return Column(children: [place, ?pill]);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: _gap,
      children: [
        // The place gets what it needs, up to half. The air can take two lines.
        Flexible(child: place),
        if (pill != null)
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth:
                  width -
                  _gap -
                  min(_placeWidth(context, name, bold), width / 2),
            ),
            child: pill,
          ),
      ],
    );
  }
}

/// Today in cigarettes, and how to put it right.
class _Tally extends StatelessWidget {
  const _Tally({
    required this.app,
    required this.today,
    required this.onSetTotal,
    required this.onUndo,
  });
  final AppSnapshot app;
  final ResolvedDay today;
  final VoidCallback onSetTotal;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final logged = today.logged ?? 0;
    final noAir = today.hasNoAir;
    return Column(
      children: [
        Text(
          // A paused lung breathes nothing, but the user does.
          'Today ${switch (app.lung) {
            final lung? when !app.isPaused => '${lung.name} has',
            _ => 'you have',
          }} breathed',
          style: text.titleMedium,
          textAlign: TextAlign.center,
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: RollingText(
            cigarettes(app.breathedToday),
            style: text.displaySmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Text(
              noAir
                  ? 'No air data yet'
                  : '${count(today.airSoFar)} from the air',
            ),
            Tooltip(
              message: 'Set today’s total',
              child: TextButton.icon(
                style: _small.copyWith(
                  backgroundColor: WidgetStatePropertyAll(
                    Theme.of(
                      context,
                    ).colorScheme.surface.withValues(alpha: 0.8),
                  ),
                ),
                onPressed: onSetTotal,
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: Text('$logged smoked'),
              ),
            ),
            if (logged > 0)
              IconButton(
                tooltip: 'Undo the last one',
                color: Theme.of(context).colorScheme.primary,
                onPressed: onUndo,
                icon: const Icon(Icons.undo, size: 20),
              ),
          ],
        ),
      ],
    );
  }

  static final _small = TextButton.styleFrom(
    minimumSize: const Size(48, 36),
    padding: const EdgeInsets.symmetric(horizontal: 12),
  );
}

class _LungView extends StatelessWidget {
  const _LungView({
    required this.app,
    required this.lung,
    required this.coughs,
    required this.least,
  });
  final AppSnapshot app;
  final Lung lung;
  final int coughs;

  /// The height it asks for, at the least.
  final double least;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final AppSnapshot(:look, :mood) = app;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: least),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            image: true,
            label: lungInWords(app),
            child: Reveal(
              order: 1,
              from: const Offset(0, 30),
              scale: 0.82,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                switchInCurve: Curves.easeOutBack,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (lung, turn) =>
                    ScaleTransition(scale: turn, child: lung),
                child: LungCharacter(
                  key: ValueKey(look),
                  look: look,
                  health: lung.state.health,
                  mood: mood,
                  coughs: coughs,
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topRight,
            child: Builder(
              builder: (context) => IconButton.filledTonal(
                tooltip: 'Explore in 3D',
                style: IconButton.styleFrom(
                  backgroundColor: colors.surface.withValues(alpha: 0.8),
                  foregroundColor: colors.primary,
                ),
                onPressed: () =>
                    context.push('/explore', extra: openFrom(context)),
                icon: const Icon(Icons.threed_rotation),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How the lung feels, or why it feels nothing.
class _LungWords extends StatelessWidget {
  const _LungWords({required this.app, required this.lung, this.quiet = false});
  final AppSnapshot app;
  final Lung lung;

  /// Leaves out how it feels, unless that is urgent.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme, mood = app.mood;
    if (quiet && !app.isPaused && mood != Mood.critical) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: app.isPaused
          ? _LungCard(
              title: '${lung.name} is paused',
              text: 'It does not age, get sick or die. All you log is kept.',
              button: 'See options',
            )
          : mood == Mood.critical
          ? _Pill(
              color: colors.errorContainer,
              child: Text(
                moodLine(lung.name, mood),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.onErrorContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          : Text(moodLine(lung.name, mood), textAlign: TextAlign.center),
    );
  }
}

/// In place of the lung while there is none.
/// Something about lungs, the air or smoking, a new one every day. A tap brings the next.
class _LungFact extends StatefulWidget {
  const _LungFact({required this.app, required this.today});
  final AppSnapshot app;
  final ResolvedDay today;

  @override
  State<_LungFact> createState() => _LungFactState();
}

class _LungFactState extends State<_LungFact> {
  var _further = 0;

  @override
  Widget build(BuildContext context) {
    final app = widget.app, theme = Theme.of(context);
    // Not the moment for it.
    if (app.lung == null || app.isPaused || app.mood == Mood.critical) {
      return const SizedBox.shrink();
    }
    final fact = homeFact(
      widget.today.day,
      smokes: app.habits.smokes,
      further: _further,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Semantics(
        button: true,
        hint: 'Shows another fact',
        child: Material(
          color: theme.colorScheme.surface.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _further++),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Icon(
                    Icons.lightbulb_outline,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  Flexible(
                    child: AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 250),
                      child: Text(
                        fact.text,
                        key: ValueKey(fact.text),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoLung extends StatelessWidget {
  const _NoLung();

  @override
  Widget build(BuildContext context) => const Center(
    child: SingleChildScrollView(
      child: _LungCard(
        title: 'No lung for now',
        text: 'You can still log, see today’s air and get help with a craving.',
        button: 'New lung',
      ),
    ),
  );
}

/// Says calmly why there is no lung that breathes, and leads to one.
class _LungCard extends StatelessWidget {
  const _LungCard({
    required this.title,
    required this.text,
    required this.button,
  });
  final String title;
  final String text;
  final String button;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        Text(text, style: theme.bodySmall),
      ],
    );
    final options = TextButton(
      onPressed: () => context.push('/new-lung'),
      child: Text(button),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          // Beside a large button there is no room for the words.
          child: _grown(context) > 1.2
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    words,
                    Align(alignment: Alignment.centerRight, child: options),
                  ],
                )
              : Row(
                  spacing: 8,
                  children: [
                    Expanded(child: words),
                    options,
                  ],
                ),
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.app,
    required this.worn,
    required this.quiet,
    required this.onLog,
    required this.onShort,
    required this.onN95,
  });
  final AppSnapshot app;
  final bool worn;
  final bool quiet;
  final VoidCallback onLog;
  final VoidCallback onShort;
  final VoidCallback onN95;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            flex: 4,
            child: _RoundAction(
              icon: worn ? Icons.check : Icons.masks,
              label: worn ? 'N95 on' : 'Wore N95',
              on: worn,
              onTap: onN95,
            ),
          ),
          Expanded(
            flex: 5,
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: HoldToLog(
                    onDone: onLog,
                    onShort: onShort,
                    quiet: quiet,
                  ),
                ),
                const SizedBox(height: 6),
                const ExcludeSemantics(child: _ActionLabel('Hold to log one')),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: _RoundAction(
              icon: Icons.checklist,
              label: switch (app.plan?.today) {
                null || [] => 'Plan',
                final steps =>
                  'Plan '
                      '${steps.where((s) => s.state == PlanStepState.done).length} '
                      'of ${steps.length}',
              },
              onTap: () => context.go('/plan'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.on,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// For buttons that switch something on and off.
  final bool? on;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final lit = on ?? false;
    return MergeSemantics(
      child: Semantics(
        button: true,
        toggled: on,
        child: Column(
          children: [
            Springy(
              child: Material(
                color: lit ? colors.primary : colors.surface,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onTap,
                  child: SizedBox.square(
                    dimension: 58,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      switchInCurve: Curves.easeOutBack,
                      transitionBuilder: (icon, turn) =>
                          ScaleTransition(scale: turn, child: icon),
                      child: Icon(
                        icon,
                        key: ValueKey(icon),
                        color: lit ? colors.onPrimary : colors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            _ActionLabel(label),
          ],
        ),
      ),
    );
  }
}

class _ActionLabel extends StatelessWidget {
  const _ActionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.child, this.color});
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color:
          color ?? Theme.of(context).colorScheme.surface.withValues(alpha: 0.8),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: child,
    ),
  );
}

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.scroll,
    required this.handle,
    required this.children,
  });
  final ScrollController scroll;
  final Widget handle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    elevation: 12,
    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
    clipBehavior: Clip.antiAlias,
    // A mouse can pull it up too.
    child: ScrollConfiguration(
      behavior: ScrollConfiguration.of(
        context,
      ).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
      child: ListView(
        controller: scroll,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          SizedBox(height: _handleHeight, child: handle),
          ...children,
        ],
      ),
    ),
  );
}

class _EveningCard extends StatelessWidget {
  const _EveningCard({required this.onYes, required this.onNo});
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Smoke-free today?',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Text('Without an answer, today counts as a usual day.'),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: onNo,
                  child: const Text('No, enter how many'),
                ),
                FilledButton(
                  onPressed: onYes,
                  child: const Text('Yes, smoke-free'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Asks what set off the cigarette that was just logged. Nothing waits for it.
class _TriggerCard extends StatelessWidget {
  const _TriggerCard({
    required this.picked,
    required this.onPick,
    required this.onClose,
  });
  final Trigger? picked;
  final ValueChanged<Trigger?> onPick;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      triggerQuestion,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClose,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            TriggerChips(picked: picked, onPick: onPick),
          ],
        ),
      ),
    ),
  );
}

/// Asks quietly about a craving that nobody has answered for. The answers are on
/// its own screen, so that no tap here logs a cigarette.
class _CravingCard extends StatelessWidget {
  const _CravingCard({required this.craving, required this.onClose});
  final Craving craving;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${wantedToSmokeAt(context, craving.startedAt)} '
                'How did it go?',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            TextButton(
              onPressed: () => openCraving(context, craving),
              child: const Text('Answer'),
            ),
            IconButton(
              tooltip: 'Close',
              onPressed: onClose,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A milestone or the summary of a week, in plain words and without a party.
class _NewsCard extends StatelessWidget {
  const _NewsCard({
    required this.icon,
    required this.title,
    required this.text,
    this.share,
    required this.onOpen,
    required this.onClose,
  });
  final IconData icon;
  final String title;
  final String text;
  final Widget? share;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          text,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Card(
        // Not a ListTile, which asks for too little height once its words wrap.
        // The lung would then pay for it.
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 0, 4),
              child: Row(
                children: [
                  Icon(icon, color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(child: words),
                  ?share,
                  IconButton(
                    tooltip: 'Close',
                    onPressed: onClose,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The one number that says how the lung is doing (ADR-0033).
class _YearsLost extends StatelessWidget {
  const _YearsLost({required this.state, required this.paused, this.onExplain});
  final LungState state;
  final bool paused;

  /// Opens the meaning and the other numbers, where they are not beside it.
  final VoidCallback? onExplain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final explain = onExplain;
    final figures = Column(
      children: [
        MergeSemantics(
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: CountingText(
                  state.projectedYearsLost,
                  (v) => '${timeSpan(v)} lost',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                paused ? 'at the rate before the pause' : 'at this rate',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            Flexible(
              child: Text(
                'Estimate, not medical advice',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
            if (explain != null)
              Icon(Icons.info_outline, size: 16, color: muted),
          ],
        ),
      ],
    );
    if (explain == null) return figures;
    return Tooltip(
      message: 'What this number means',
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: explain,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: figures,
        ),
      ),
    );
  }
}

class _Meanings extends StatelessWidget {
  const _Meanings(this.lung, {required this.paused});
  final Lung lung;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final state = lung.state;
    final fullLife = state.projectedLifespan + state.projectedYearsLost;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('What the numbers mean', style: text.titleMedium),
        for (final (name, value, meaning) in [
          (
            'Years lost',
            null,
            'What smoke and dirty air take off a full life of '
                '${fullLife.round()} years, if the last week’s exposure '
                'continued. ${lung.name} would then reach '
                '${state.projectedLifespan.toStringAsFixed(1)}. Each cigarette, '
                'or as much harm from the air, counts as 20 minutes. '
                '${paused
                    ? 'It stands still while ${lung.name} is paused.'
                    : lung.days.length == 1
                    ? 'For now it goes by your usual day.'
                    : 'Today counts once it is over.'}',
          ),
          (
            'Health',
            '${state.health.round()} of 100',
            'How well the lung is, as you can see on its body. Clean days heal '
                'it, but scars stay.',
          ),
          (
            'Immunity',
            '${state.immunity.round()} of 100',
            'Its defences. When they are low, it can catch an infection.',
          ),
          (
            'Lung age',
            state.lungAge.toStringAsFixed(1),
            'In years. It ages ten days for each of yours.',
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value == null ? name : '$name: $value',
                  style: text.titleSmall,
                ),
                Text(meaning),
              ],
            ),
          ),
      ],
    );
  }
}
