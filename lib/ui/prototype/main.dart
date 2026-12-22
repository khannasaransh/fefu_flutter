// Throwaway UI study: what should come first when you open the app? The lung
// (A), the exposure (B), the daily plan (C), the air (D), a chat (E) or time (F)?
// flutter run -d chrome -t lib/ui/prototype/main.dart    /#/?variant=A|B|C|D|E|F
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../../app_controller.dart';
import '../../data/app_state.dart';
import '../../data/plan.dart';
import '../../lung3d/lung_3d.dart';
import '../explore_screen.dart';
import '../number_dialog.dart';
import '../words.dart';

part 'art.dart';
part 'characters.dart';
part 'gallery.dart';
part 'homes.dart';
part 'more_homes.dart';
part 'pages.dart';

const _designs = ['Meadow', 'Pulse', 'Daybook', 'Open Air', 'Chat', 'Trail'];
const _keys = 'ABCDEF';
const _tabs = [
  (CupertinoIcons.heart, CupertinoIcons.heart_fill, 'Lung'),
  (
    CupertinoIcons.check_mark_circled,
    CupertinoIcons.check_mark_circled_solid,
    'Plan',
  ),
  (CupertinoIcons.chart_bar, CupertinoIcons.chart_bar_fill, 'Trends'),
  (CupertinoIcons.gear_alt, CupertinoIcons.gear_alt_fill, 'Settings'),
];

void main() {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, state) {
          final params = {
            ...Uri.base.queryParameters,
            ...state.uri.queryParameters,
          };
          return Study(
            variant: math.max(0, _keys.indexOf(params['variant'] ?? 'A')),
            showBar: params['preview'] != '1',
            gallery: params['gallery'] == '1',
            character:
                LungDesign.values.asNameMap()[params['lung']] ?? LungDesign.pip,
          );
        },
        routes: [
          GoRoute(
            path: 'explore',
            builder: (_, state) {
              final lung = state.extra as Lung?;
              if (lung == null) return const Study(variant: 0);
              return ProviderScope(
                overrides: [
                  appProvider.overrideWith(() => _ExplorerData(lung)),
                ],
                child: const ExploreScreen(),
              );
            },
          ),
        ],
      ),
    ],
  );
  runApp(
    MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Breathkin · Prototype',
      routerConfig: router,
    ),
  );
}

// The existing explorer can read the sample lung without opening a database.
class _ExplorerData extends AppController {
  _ExplorerData(this.lung);
  final Lung lung;
  @override
  Future<AppSnapshot> build() async =>
      AppSnapshot(phase: AppPhase.alive, lung: lung);
}

class Study extends StatefulWidget {
  const Study({
    super.key,
    required this.variant,
    this.showBar = true,
    this.gallery = false,
    this.character = LungDesign.pip,
  });
  final int variant;
  final bool gallery;
  final LungDesign character;
  final bool showBar;
  @override
  State<Study> createState() => _StudyState();
}

class _StudyState extends State<Study> {
  int tab = 0, metric = 0, dayIndex = 6;
  int smoked = 1, baseline = 5, hours = 3;
  bool mask = false, purifier = false, reminder = true;
  PlanAction? goal = PlanAction.cutDown;
  String city = 'Bengaluru';
  AqiScale scale = AqiScale.india;
  static const cities = {
    'Bengaluru': 33.0,
    'New Delhi': 88.0,
    'Mumbai': 47.0,
    'Pune': 22.0,
  };
  late Lung lung;
  late LungPlan plan;
  final now = DateTime(2026, 12, 22, 14);
  int get v => widget.variant;
  bool get dark => v == 1;
  Color get bg => [
    const Color(0xfff5f9f6),
    const Color(0xff10131f),
    const Color(0xfffbf8f1),
    const Color(0xffeaf6fb),
    const Color(0xffffffff),
    const Color(0xfffff2c9),
  ][v];
  Color get paper => [
    Colors.white,
    const Color(0xff1b2031),
    const Color(0xfffffefb),
    const Color(0xffffffff),
    const Color(0xffffffff),
    const Color(0xffffffff),
  ][v];
  Color get ink => [
    const Color(0xff113c35),
    const Color(0xfff3f5ff),
    const Color(0xff332b24),
    const Color(0xff12303f),
    const Color(0xff2f1a28),
    const Color(0xff2a2350),
  ][v];
  Color get quiet => [
    const Color(0xff53736d),
    const Color(0xffa7b1ca),
    const Color(0xff73685d),
    const Color(0xff466373),
    const Color(0xff75596a),
    const Color(0xff5f587c),
  ][v];
  Color get primary => [
    const Color(0xff006d58),
    const Color(0xffa9a2ff),
    const Color(0xffa53e21),
    const Color(0xff0b5a78),
    const Color(0xffb3245a),
    const Color(0xff4b3bd1),
  ][v];
  Color get air => [
    const Color(0xff30ac8f),
    const Color(0xff65e6da),
    const Color(0xff648a72),
    const Color(0xff2f93b8),
    const Color(0xff3d8da3),
    const Color(0xff168a6c),
  ][v];
  Color get smoke => [
    const Color(0xffffad7e),
    const Color(0xffaaa2ff),
    const Color(0xffea7951),
    const Color(0xffe0552f),
    const Color(0xffee8350),
    const Color(0xffee6a35),
  ][v];
  Color get line => quiet.withValues(alpha: .17);
  Color get tint => primary.withValues(alpha: dark ? .15 : .09);
  String get name => lung.name;
  int sample = 0;
  final chat = <_Said>[];
  final sheet = DraggableScrollableController();
  ScrollController? trail;
  LungState get state => lung.state;
  double get dose => lung.today.dose;
  Aqi get index => aqi(scale, lung.today.pm25);
  String get mood => moodLine(
    name,
    state.mood,
  ).replaceFirst('$name is ', '').replaceAll('.', '');
  String get status => mood[0].toUpperCase() + mood.substring(1);
  bool get wide => MediaQuery.sizeOf(context).width >= 800;
  void calculate() {
    final today = dayOf(now);
    final birth = dayStart(today - 13);
    const counts = [6, 5, 6, 4, 5, 7, 4, 5, 3, 5, 2, 3, 1];
    const pm = [
      52.0,
      58.0,
      46.0,
      52.0,
      54.0,
      40.0,
      38.0,
      46.0,
      42.0,
      51.0,
      28.0,
      34.0,
      29.0,
    ];
    final days = resolveDays(
      bornAt: birth,
      now: now,
      events: [
        for (final (i, n) in counts.indexed)
          SmokeTotal(dayStart(today - 13 + i), today - 13 + i, n),
        HabitsChanged(
          now,
          today,
          baseline: baseline.toDouble(),
          hoursOutside: hours.toDouble(),
          purifier: purifier,
        ),
        SmokeTotal(now, today, smoked),
        N95Worn(now, today, mask),
      ],
      pm25ByDay: {
        for (final (i, n) in pm.indexed) today - 13 + i: n,
        today: cities[city]!,
      },
    );
    lung = Lung(
      id: 'demo',
      name: widget.character.title,
      startAge: 26,
      bornAt: birth,
      days: days,
      states: simulate(
        lungId: 'demo',
        startAge: 26,
        days: days.map((d) => d.input).toList(),
      ),
    );
    plan = makePlan(
      lung: lung,
      habits: Habits(
        baseline: baseline.toDouble(),
        hoursOutside: hours.toDouble(),
        purifier: purifier,
      ),
      choices: PlanChoices(
        goal: goal,
        startDay: today - 2,
        from: baseline,
        also: const {PlanAction.mask, PlanAction.purifier},
      ),
      airToCome: const {
        14: 40,
        15: 36,
        16: 24,
        17: 21,
        18: 22,
        19: 43,
        20: 46,
        21: 48,
      },
    );
  }

  void change(VoidCallback fn) => setState(fn);
  void setTab(int n) => setState(() {
    tab = n;
    dayIndex = 6;
  });
  void cycle(int delta) {
    if (FocusManager.instance.primaryFocus?.context?.widget is EditableText ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final key = _keys[(v + delta) % _keys.length];
    context.replace('/?variant=$key&lung=${widget.character.name}');
  }

  void selectLung(LungDesign choice) {
    setTab(0);
    context.replace('/?variant=${_keys[v]}&lung=${choice.name}');
  }

  void showGallery() => context.replace(
    '/?variant=${_keys[v]}&lung=${widget.character.name}&gallery=1',
  );

  void explore() => context.push('/explore', extra: lung);

  @override
  Widget build(BuildContext context) {
    calculate();
    if (widget.gallery) return gallery();
    final theme = ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: dark ? Brightness.dark : Brightness.light,
        surface: paper,
        primary: primary,
      ),
      scaffoldBackgroundColor: bg,
      dividerColor: line,
    );
    final screen = switch (tab) {
      1 => planPage(),
      2 => trendPage(),
      3 => settingsPage(),
      _ => switch (v) {
        0 => meadow(),
        1 => pulse(),
        2 => daybook(),
        3 => openAir(),
        4 => chatHome(),
        _ => trailHome(),
      },
    };
    final whole = tab == 0 && v >= 3;
    final content = whole
        ? screen
        : SingleChildScrollView(
            key: ValueKey((v, tab)),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: tab == 0 && wide ? 1120 : 640,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    screen,
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 16, 12, 18),
                      child: txt(
                        'Estimate, not medical advice.',
                        12,
                        color: quiet,
                        center: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
    return Theme(
      data: theme,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () => cycle(-1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () => cycle(1),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: bg,
            body: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        if (wide) navigation(),
                        Expanded(
                          child: Column(
                            children: [
                              Expanded(child: content),
                              if (!wide && !(whole && v == 3)) navigation(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.showBar)
                    _Switcher(variant: v, cycle: cycle, pick: showGallery),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget navigation() {
    final items = [
      for (final (i, t) in _tabs.indexed)
        InkWell(
          onTap: () => setTab(i),
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: wide ? 76 : 64,
            width: wide ? 92 : null,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  tab == i ? t.$2 : t.$1,
                  color: tab == i ? primary : quiet,
                  size: 23,
                ),
                gap(5),
                txt(
                  t.$3,
                  12,
                  bold: tab == i,
                  color: tab == i ? primary : quiet,
                ),
              ],
            ),
          ),
        ),
    ];
    return Material(
      color: paper,
      child: Container(
        decoration: BoxDecoration(
          border: wide
              ? Border(right: BorderSide(color: line))
              : Border(top: BorderSide(color: line)),
        ),
        child: wide
            ? Column(
                children: [
                  gap(28),
                  Icon(Icons.air_rounded, size: 36, color: primary),
                  gap(34),
                  ...items,
                ],
              )
            : Row(children: items.map((e) => Expanded(child: e)).toList()),
      ),
    );
  }

  Widget txt(
    String text,
    double size, {
    bool bold = false,
    Color? color,
    bool center = false,
    double? spacing,
  }) => Text(
    text,
    textAlign: center ? TextAlign.center : null,
    style: TextStyle(
      color: color ?? ink,
      fontSize: size,
      height: 1.22,
      letterSpacing: spacing ?? (size >= 24 ? -size * .035 : 0),
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
    ),
  );
  Widget gap(double h) => SizedBox(height: h);
  Widget panel(
    Widget child, {
    Color? fill,
    double pad = 18,
    double radius = 22,
  }) => Container(
    decoration: BoxDecoration(
      color: fill ?? paper,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: line.withValues(alpha: dark ? .12 : .09)),
      boxShadow: dark
          ? null
          : const [
              BoxShadow(
                color: Color(0x060b3026),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
    ),
    padding: EdgeInsets.all(pad),
    child: child,
  );
  Widget link(
    Widget child,
    VoidCallback action, {
    Color? fill,
    double radius = 16,
  }) => Material(
    color: fill ?? Colors.transparent,
    borderRadius: BorderRadius.circular(radius),
    clipBehavior: Clip.antiAlias,
    child: InkWell(onTap: action, child: child),
  );
  Widget action(
    String label,
    IconData icon,
    VoidCallback onTap, {
    bool solid = true,
  }) {
    final c = solid ? (dark ? bg : Colors.white) : primary;
    return link(
      Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        constraints: const BoxConstraints(minHeight: 50),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 7,
          children: [
            Icon(icon, color: c, size: 20),
            Flexible(child: txt(label, 15, bold: true, color: c, center: true)),
          ],
        ),
      ),
      onTap,
      fill: solid ? primary : tint,
      radius: v == 0 ? 28 : 15,
    );
  }

  Widget split(Widget a, Widget b, {double space = 14}) => Row(
    children: [
      Expanded(child: a),
      SizedBox(width: space),
      Expanded(child: b),
    ],
  );
  Widget columns(Widget a, Widget b) => wide
      ? Padding(
          padding: const EdgeInsets.fromLTRB(32, 40, 32, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: a),
              const SizedBox(width: 26),
              Expanded(child: b),
            ],
          ),
        )
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [a, b],
        );

  Widget label(String s) =>
      txt(s.toUpperCase(), 11.5, bold: true, spacing: 1.5, color: quiet);
  Widget heading(String text, {VoidCallback? more}) => Row(
    children: [
      Expanded(child: txt(text, 20, bold: true)),
      if (more != null)
        IconButton(
          onPressed: more,
          icon: Icon(CupertinoIcons.info_circle, color: quiet, size: 20),
          tooltip: 'How it works',
        ),
    ],
  );
  void info(String title, String text) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: paper,
        title: txt(title, 22, bold: true),
        content: txt(text, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: txt('Got it', 16, color: primary, bold: true),
          ),
        ],
      ),
    );
  }

  void showDose() => info(
    'Today’s exposure',
    '$smoked smoked + ${lung.today.airDose.toStringAsFixed(1)} from air.\n\nThe simulation converts fine particles in your air into cigarette-equivalents so you can compare the two sources. Your time outside, mask and purifier affect the air estimate.\n\nEstimate, not medical advice.',
  );
  void showAir() => info(
    '$city · AQI ${index.value}',
    '${index.label} on the ${scale.name.toUpperCase()} scale.\n\nSample daily PM2.5 is ${lung.today.pm25.round()} µg/m³. Choose another city or scale in Settings.',
  );
  void log() {
    final old = smoked;
    setState(() => smoked++);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('$smoked logged today'),
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => setState(() => smoked = old),
          ),
        ),
      );
  }

  Future<void> editTotal() async {
    final result = await askNumber(
      context,
      title: 'Cigarettes smoked today',
      label: 'Total so far',
    );
    if (mounted && result != null) setState(() => smoked = result);
  }
}

class _Switcher extends StatelessWidget {
  const _Switcher({
    required this.variant,
    required this.cycle,
    required this.pick,
  });
  final int variant;
  final VoidCallback pick;
  final ValueChanged<int> cycle;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: const Color(0xffe8ebef),
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Material(
      elevation: 3,
      color: const Color(0xff232631),
      borderRadius: BorderRadius.circular(40),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Previous design',
            color: Colors.white,
            onPressed: () => cycle(-1),
            icon: const Icon(Icons.chevron_left),
          ),
          SizedBox(
            width: 108,
            child: Text(
              '${_keys[variant]}  ·  ${_designs[variant]}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next design',
            color: Colors.white,
            onPressed: () => cycle(1),
            icon: const Icon(Icons.chevron_right),
          ),
          Container(height: 20, width: 1, color: Colors.white24),
          TextButton.icon(
            onPressed: pick,
            icon: const Icon(CupertinoIcons.sparkles, size: 16),
            label: const Text('Lungs'),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
          ),
        ],
      ),
    ),
  );
}
