part of 'main.dart';

// Three more answers to "what should come first?": the air itself (D), a
// conversation (E), and time (F). Each fills the screen in its own way, so
// none of them uses the shared scrolling page.

enum _Card { exposure, meters, plan, ages }

class _Said {
  const _Said(this.text, {this.me = false, this.card});
  final String text;
  final bool me;
  final _Card? card;
}

extension _MoreHomes on _StudyState {
  Widget figure(String title, String value) => Expanded(
    child: Column(
      children: [
        txt(value, 21, bold: true),
        gap(2),
        txt(title, 12, color: quiet, center: true),
      ],
    ),
  );

  Widget disclaimer() =>
      txt('Estimate, not medical advice.', 12, color: quiet, center: true);

  int get done => plan.today.where((s) => s.state == PlanStepState.done).length;

  // D · The air fills the screen. No cards and no tabs; details slide up.
  Widget openAir() {
    final dirt = (lung.today.pm25 / 90).clamp(0.0, 1.0);
    final sky = [
      Color.lerp(const Color(0xff8fd3f4), const Color(0xffcdb184), dirt)!,
      Color.lerp(const Color(0xffe9f8fd), const Color(0xfff0e4cb), dirt)!,
    ];
    final details = [
      Row(
        children: [
          figure('Health', '${state.health.round()}'),
          figure('Immunity', '${state.immunity.round()}'),
          figure('Lung age', state.lungAge.toStringAsFixed(1)),
        ],
      ),
      gap(10),
      disclaimer(),
      gap(20),
      Divider(height: 1, color: line),
      gap(8),
      row(
        CupertinoIcons.hourglass,
        'Projected lifespan ${state.projectedLifespan.toStringAsFixed(1)}',
        'If the last week’s exposure continued',
        const SizedBox.shrink(),
        () => change(() {
          tab = 2;
          metric = 2;
        }),
      ),
      toggle(
        CupertinoIcons.wind,
        'Air purifier',
        'Running indoors',
        purifier,
        () => change(() => purifier = !purifier),
      ),
      for (final (i, title, detail) in [
        (2, 'Trends', 'Your last 7 days'),
        (3, 'Settings', 'City, habits and reminders'),
      ])
        row(
          _tabs[i].$1,
          title,
          detail,
          Icon(Icons.chevron_right, color: quiet),
          () => setTab(i),
        ),
      gap(16),
    ];
    final stage = Padding(
      padding: const EdgeInsets.fromLTRB(20, 9, 20, 0),
      child: Column(
        children: [
          location(),
          gap(14),
          link(
            Column(
              children: [
                txt('$name has breathed', 17, color: ink, center: true),
                gap(4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: txt(
                    '${dose.toStringAsFixed(1)} cigarettes',
                    40,
                    bold: true,
                  ),
                ),
                gap(6),
                txt(
                  'today · ${lung.today.airDose.toStringAsFixed(1)} from the air, $smoked smoked',
                  14,
                  color: ink,
                  center: true,
                ),
              ],
            ),
            showDose,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: avatar(),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              roundAction(
                mask ? 'N95 on' : 'Wore N95',
                Icon(
                  mask ? Icons.check_rounded : Icons.masks_outlined,
                  color: mask ? Colors.white : primary,
                ),
                () => change(() => mask = !mask),
                fill: mask ? primary : Colors.white,
              ),
              Column(
                children: [
                  _HoldToLog(color: primary, onDone: log),
                  gap(8),
                  txt('Hold to log one', 13, bold: true),
                ],
              ),
              roundAction(
                'Plan $done of ${plan.today.length}',
                Icon(CupertinoIcons.list_bullet, color: primary),
                () => setTab(1),
              ),
            ],
          ),
        ],
      ),
    );
    final air = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sky,
        ),
      ),
      child: _Drift(
        count: (lung.today.pm25 * 2.2).round().clamp(10, 220),
        color: Color.lerp(
          const Color(0xff5d7f8d),
          const Color(0xff6e4a1f),
          dirt,
        )!,
      ),
    );
    if (wide) {
      return Row(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                air,
                Padding(
                  padding: const EdgeInsets.only(bottom: 28, top: 12),
                  child: stage,
                ),
              ],
            ),
          ),
          Container(
            width: 340,
            color: paper,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
              children: details,
            ),
          ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        const peek = 122.0;
        final low = peek / box.maxHeight;
        return Stack(
          fit: StackFit.expand,
          children: [
            air,
            Padding(
              padding: const EdgeInsets.only(bottom: peek + 16),
              child: stage,
            ),
            DraggableScrollableSheet(
              controller: sheet,
              initialChildSize: low,
              minChildSize: low,
              maxChildSize: .72,
              snap: true,
              builder: (context, scroll) => Material(
                color: paper,
                elevation: 12,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  children: [
                    IconButton(
                      tooltip: 'More about $name',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minHeight: 36),
                      onPressed: () => sheet.animateTo(
                        sheet.size > low + .05 ? low : .72,
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOut,
                      ),
                      icon: Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                          color: quiet.withValues(alpha: .4),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                    ...details,
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget roundAction(
    String title,
    Widget icon,
    VoidCallback onTap, {
    Color fill = Colors.white,
  }) => SizedBox(
    width: 88,
    child: Column(
      children: [
        Material(
          color: fill,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(dimension: 58, child: Center(child: icon)),
          ),
        ),
        gap(8),
        txt(title, 13, bold: true, center: true),
      ],
    ),
  );

  // E · The lung texts you. Replies are the only controls.
  String get feeling => switch (state.mood) {
    Mood.critical => 'I’m in trouble. I need clean air now.',
    Mood.sick => 'I’m fighting an infection.',
    Mood.happy => 'I’m healing. Whatever you’re doing, it helps.',
    Mood.sad => 'I’m getting worse, honestly.',
    Mood.content => 'I’m breathing easy.',
    Mood.uneasy => 'I’m holding steady, but it’s a strain.',
  };

  String get tally => 'about ${dose.toStringAsFixed(1)} cigarettes today';

  String get left {
    final limit = plan.limitToday;
    if (limit == null) return '';
    if (smoked > limit) {
      return ' That’s past your goal of $limit, but today isn’t lost.';
    }
    if (smoked == limit) return ' That’s your $limit for today.';
    return ' Your goal is $limit, so ${limit - smoked} left.';
  }

  void say(
    String mine,
    String Function() answer, {
    VoidCallback? act,
    _Card? card,
  }) => change(() {
    act?.call();
    calculate();
    chat
      ..add(_Said(mine, me: true))
      ..add(_Said(answer(), card: card));
  });

  Widget chatHome() {
    if (chat.isEmpty) {
      chat.addAll([
        _Said(
          'Hi! It’s AQI ${index.value} here in $city. '
          '${index.label}, by the official scale.',
        ),
        _Said(
          'Air and smoking together, I’ve had $tally.',
          card: _Card.exposure,
        ),
        _Said('$feeling How’s your day going?'),
      ]);
    }
    final replies = <(String, VoidCallback)>[
      (
        'I smoked one',
        () => say(
          'I smoked one',
          () => '*cough* Thanks for telling me. That makes $tally.$left',
          act: () => smoked++,
        ),
      ),
      if (smoked > 1)
        (
          'Take one back',
          () => say(
            'Take one back',
            () => 'Done. We’re at $tally.',
            act: () => smoked--,
          ),
        ),
      mask
          ? (
              'I didn’t wear my N95',
              () => say(
                'I didn’t wear my N95',
                () => 'Okay, I’ve put that right. We’re at $tally.',
                act: () => mask = false,
              ),
            )
          : (
              'I wore my N95',
              () => say(
                'I wore my N95',
                () =>
                    'Thank you! That brings the air down to '
                    '${lung.today.airDose.toStringAsFixed(1)} today.',
                act: () => mask = true,
              ),
            ),
      (
        'How are you?',
        () => say('How are you?', () => feeling, card: _Card.meters),
      ),
      (
        'What would help?',
        () => say(
          'What would help?',
          () => 'These, today. Tick them off as you go.',
          card: _Card.plan,
        ),
      ),
      (
        'How long have you got?',
        () => say(
          'How long have you got?',
          () =>
              'At this pace I’d reach about '
              '${state.projectedLifespan.toStringAsFixed(0)}. Ten days pass '
              'for me every day, so small changes show quickly.',
          card: _Card.ages,
        ),
      ),
    ];
    Widget bubble(int i) {
      final said = chat[i];
      final card = said.card;
      // Cards are live, so only the newest of each kind is shown.
      final fresh =
          card != null && chat.lastIndexWhere((s) => s.card == card) == i;
      final last = i == chat.length - 1 || chat[i + 1].me != said.me;
      return Padding(
        padding: EdgeInsets.only(
          top: 3,
          bottom: last ? 10 : 3,
          left: said.me ? 56 : 0,
          right: said.me
              ? 0
              : fresh
              ? 12
              : 56,
        ),
        child: Align(
          alignment: said.me ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: said.me ? primary : const Color(0xfffbeaf0),
              borderRadius: BorderRadius.circular(22).copyWith(
                bottomRight: said.me && last ? const Radius.circular(5) : null,
                bottomLeft: !said.me && last ? const Radius.circular(5) : null,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                txt(said.text, 16, color: said.me ? Colors.white : ink),
                if (fresh) ...[
                  gap(12),
                  panel(
                    switch (card) {
                      _Card.exposure => exposure(),
                      _Card.meters => meters(),
                      _Card.plan => checklist(),
                      _Card.ages => ages(),
                    },
                    pad: 14,
                    radius: 16,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final thread = Column(
      children: [
        Expanded(
          child: ListView.builder(
            reverse: true,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
            itemCount: chat.length,
            itemBuilder: (_, i) => bubble(chat.length - 1 - i),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (text, send) in replies)
                Material(
                  color: paper,
                  shape: StadiumBorder(
                    side: BorderSide(color: primary, width: 1.4),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: send,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: txt(text, 14, bold: true, color: primary),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(padding: const EdgeInsets.all(6), child: disclaimer()),
      ],
    );
    if (wide) {
      return Row(
        children: [
          Container(
            width: 320,
            color: const Color(0xfffbeaf0),
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                location(),
                Expanded(child: avatar()),
                txt(name, 28, bold: true),
                gap(4),
                txt(status, 15, color: quiet),
                gap(24),
                meters(),
                gap(14),
                cube(),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: thread,
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        Container(
          color: const Color(0xfffbeaf0),
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Row(
            spacing: 12,
            children: [
              SizedBox(width: 92, height: 92, child: avatar()),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    txt(name, 24, bold: true),
                    gap(3),
                    txt(status, 14, color: quiet),
                    gap(7),
                    link(
                      txt(
                        '$city · AQI ${index.value}',
                        13,
                        bold: true,
                        color: primary,
                      ),
                      chooseCity,
                    ),
                  ],
                ),
              ),
              cube(),
            ],
          ),
        ),
        Expanded(child: thread),
      ],
    );
  }

  // F · One winding path: every past day, today, and where this pace leads.
  Color stone(double dose) => dose < 3
      ? const Color(0xff168a6c)
      : dose < 6
      ? const Color(0xffb26a00)
      : const Color(0xffc23a2b);

  Widget trailHome() {
    final today = lung.today.day;
    final withPlan = plan.withPlan?.health.last;
    // From the far future at the top down to the day the lung was born.
    final stops =
        <
          ({
            double height,
            Widget mark,
            String title,
            String detail,
            VoidCallback? tap,
          })
        >[
          (
            height: 128,
            mark: _Stone(
              color: primary,
              size: 72,
              child: const Icon(
                Icons.flag_rounded,
                color: Colors.white,
                size: 36,
              ),
            ),
            title: 'Age ${state.projectedLifespan.toStringAsFixed(1)}',
            detail: 'Where this pace leads',
            tap: () => info(
              'Projected lifespan',
              'The age $name might reach if the last week’s exposure continued.\n\nEstimate, not medical advice.',
            ),
          ),
          (
            height: 132,
            mark: _Stone(
              color: quiet,
              open: true,
              child: txt('30', 17, bold: true),
            ),
            title: shortDate(today + 30),
            detail: withPlan == null
                ? 'Health ${plan.asNow.health.last.round()} as you live now'
                : 'Health ${withPlan.round()} with your plan,\n${plan.asNow.health.last.round()} without',
            tap: () => setTab(1),
          ),
          (
            height: 118,
            mark: _Stone(
              color: quiet,
              open: true,
              child: txt('7', 17, bold: true),
            ),
            title: shortDate(today + 7),
            detail: 'Seventy days older by then',
            tap: null,
          ),
          (
            height: 112,
            mark: _Stone(
              color: quiet,
              open: true,
              child: txt('1', 17, bold: true),
            ),
            title: 'Tomorrow',
            detail: 'Ten days older',
            tap: null,
          ),
          (
            height: 236,
            mark: SizedBox(
              width: 170,
              height: 210,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Container(
                    width: 120,
                    height: 34,
                    margin: const EdgeInsets.only(bottom: 4),
                    decoration: BoxDecoration(
                      color: primary,
                      borderRadius: const BorderRadius.all(
                        Radius.elliptical(60, 17),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: IgnorePointer(child: avatar()),
                  ),
                ],
              ),
            ),
            title: 'Today',
            detail: '$status.\nLung age ${state.lungAge.toStringAsFixed(1)}',
            tap: explore,
          ),
          for (int i = lung.days.length - 2; i >= 0; i--)
            (
              height: 92,
              mark: _Stone(
                color: stone(lung.days[i].dose),
                child: txt(
                  lung.days[i].dose.toStringAsFixed(0),
                  19,
                  bold: true,
                  color: Colors.white,
                ),
              ),
              title: i == 0 ? '$name is born' : shortDate(lung.days[i].day),
              detail: 'Health ${lung.states[i].health.round()}',
              tap: () => info(
                shortDate(lung.days[i].day),
                '${lung.days[i].dose.toStringAsFixed(1)} cigarettes: ${lung.days[i].airDose.toStringAsFixed(1)} from the air and ${lung.days[i].logged ?? 0} smoked.\n\nHealth ${lung.states[i].health.round()}, immunity ${lung.states[i].immunity.round()}, lung age ${lung.states[i].lungAge.toStringAsFixed(1)}.',
              ),
            ),
        ];
    final path = LayoutBuilder(
      builder: (context, box) {
        final w = math.min(box.maxWidth, 520.0);
        final points = <Offset>[];
        var y = 64.0;
        for (final (i, s) in stops.indexed) {
          y += s.height / 2;
          // Stones swing between the two sides; the labels take the free one.
          points.add(Offset(w * (.5 + .2 * math.sin((i - 4) * .95 - .9)), y));
          y += s.height / 2;
        }
        y += 40;
        const now = 4;
        trail ??= ScrollController(
          initialScrollOffset: math.max(
            0,
            points[now].dy - box.maxHeight * .56,
          ),
        );
        return SingleChildScrollView(
          controller: trail,
          child: SizedBox(
            height: y,
            width: box.maxWidth,
            child: CustomPaint(
              painter: _TrailLand(),
              child: Center(
                child: SizedBox(
                  width: w,
                  height: y,
                  child: CustomPaint(
                    painter: _TrailPath(
                      [
                        for (final (i, p) in points.indexed)
                          i == now ? p + const Offset(0, 86) : p,
                      ],
                      now,
                      primary,
                    ),
                    child: Stack(
                      children: [
                        for (final (i, s) in stops.indexed) ...[
                          Positioned(
                            left: points[i].dx - 90,
                            top: points[i].dy - s.height / 2,
                            width: 180,
                            height: s.height,
                            child: Center(
                              child: GestureDetector(
                                onTap: s.tap,
                                child: Semantics(
                                  button: s.tap != null,
                                  label: '${s.title}. ${s.detail}',
                                  child: s.mark,
                                ),
                              ),
                            ),
                          ),
                          trailLabel(
                            points[i],
                            w,
                            reach: i == now ? 86 : 44,
                            title: s.title,
                            detail: s.detail,
                            strong: i <= now,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    final dock = Container(
      width: wide ? 340 : null,
      padding: EdgeInsets.fromLTRB(18, wide ? 32 : 14, 18, 10),
      decoration: BoxDecoration(
        color: paper,
        border: wide
            ? Border(left: BorderSide(color: line))
            : Border(top: BorderSide(color: line)),
      ),
      child: Column(
        mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide) ...[location(), gap(24)],
          Row(
            children: [
              Expanded(
                child: link(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      txt(
                        'Today: ${dose.toStringAsFixed(1)} cigarettes',
                        19,
                        bold: true,
                      ),
                      gap(3),
                      txt(
                        '${lung.today.airDose.toStringAsFixed(1)} from air, $smoked smoked',
                        13,
                        color: quiet,
                      ),
                    ],
                  ),
                  showDose,
                  radius: 0,
                ),
              ),
              if (!wide)
                link(
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: txt(
                      'AQI ${index.value}',
                      14,
                      bold: true,
                      color: primary,
                    ),
                  ),
                  showAir,
                ),
            ],
          ),
          gap(12),
          Row(
            spacing: 10,
            children: [
              step('Smoked one', Icons.add_rounded, false, log),
              step(
                'N95',
                Icons.masks_outlined,
                mask,
                () => change(() => mask = !mask),
              ),
              step(
                'Purifier',
                CupertinoIcons.wind,
                purifier,
                () => change(() => purifier = !purifier),
              ),
            ],
          ),
          if (wide) ...[gap(26), meters(), gap(14), ages(), planLink()],
          gap(10),
          disclaimer(),
        ],
      ),
    );
    return wide
        ? Row(
            children: [
              Expanded(child: path),
              dock,
            ],
          )
        : Column(
            children: [
              Expanded(child: path),
              dock,
            ],
          );
  }

  Widget trailLabel(
    Offset at,
    double w, {
    required double reach,
    required String title,
    required String detail,
    required bool strong,
  }) {
    final right = at.dx < w / 2;
    final room = (right ? w - at.dx : at.dx) - reach - 14;
    return Positioned(
      left: right ? at.dx + reach : 14,
      width: room,
      top: at.dy - 60,
      height: 120,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: right
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.end,
            children: [
              Text(
                title,
                textAlign: right ? TextAlign.left : TextAlign.right,
                style: TextStyle(
                  color: ink,
                  fontSize: strong ? 17 : 15,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              Text(
                detail,
                textAlign: right ? TextAlign.left : TextAlign.right,
                style: TextStyle(color: quiet, fontSize: 13, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A chunky button that sits down when it is on.
  Widget step(String title, IconData icon, bool on, VoidCallback tap) =>
      Expanded(
        child: Semantics(
          button: true,
          toggled: on,
          child: GestureDetector(
            onTap: tap,
            child: Container(
              margin: EdgeInsets.only(top: on ? 4 : 0, bottom: on ? 0 : 4),
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
              decoration: BoxDecoration(
                color: on ? primary : const Color(0xffeeebff),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  if (!on)
                    BoxShadow(
                      color: primary.withValues(alpha: .35),
                      offset: const Offset(0, 4),
                    ),
                ],
              ),
              child: Column(
                children: [
                  Icon(
                    on ? Icons.check_rounded : icon,
                    color: on ? Colors.white : primary,
                    size: 24,
                  ),
                  gap(4),
                  txt(
                    title,
                    13,
                    bold: true,
                    center: true,
                    color: on ? Colors.white : primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _Stone extends StatelessWidget {
  const _Stone({
    required this.color,
    required this.child,
    this.size = 58,
    this.open = false,
  });
  final Color color;
  final Widget child;
  final double size;
  final bool open;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: open ? Colors.white : color,
      shape: BoxShape.circle,
      border: Border.all(
        color: open ? color.withValues(alpha: .5) : Colors.white,
        width: open ? 2 : 4,
      ),
      boxShadow: [
        if (!open)
          BoxShadow(
            color: Color.lerp(color, Colors.black, .35)!,
            offset: const Offset(0, 5),
          ),
      ],
    ),
    child: child,
  );
}

class _TrailPath extends CustomPainter {
  const _TrailPath(this.points, this.now, this.color);
  final List<Offset> points;
  final int now;
  final Color color;
  @override
  void paint(Canvas c, Size size) {
    Path between(int from, int to) {
      final path = Path()..moveTo(points[from].dx, points[from].dy);
      for (int i = from + 1; i <= to; i++) {
        // The days to come set off from above the lung, not behind it.
        final head = to == now && i == now ? const Offset(0, 192) : Offset.zero;
        final a = points[i - 1], b = points[i] - head, mid = (a.dy + b.dy) / 2;
        path.cubicTo(a.dx, mid, b.dx, mid, b.dx, b.dy);
      }
      return path;
    }

    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 22
      ..color = Colors.white;
    c.drawPath(between(now, points.length - 1), pen);
    // The days to come are only sketched in.
    pen
      ..strokeWidth = 7
      ..color = color.withValues(alpha: .45);
    for (final m in between(0, now).computeMetrics()) {
      for (double d = 0; d < m.length; d += 22) {
        c.drawPath(m.extractPath(d, math.min(d + 8, m.length)), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_TrailPath old) => old.points.last != points.last;
}

class _TrailLand extends CustomPainter {
  @override
  void paint(Canvas c, Size size) {
    final all = Offset.zero & size;
    c.drawRect(
      all,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xffc3dcff),
            Color(0xffe6efff),
            Color(0xfffff2c9),
            Color(0xffffe3a0),
          ],
          stops: [0, .22, .42, 1],
        ).createShader(all),
    );
    final rng = math.Random(7);
    final p = Paint();
    for (double y = 60; y < size.height; y += 118) {
      final left = rng.nextBool();
      final x = size.width * (left ? .03 : .97) + rng.nextDouble() * 30 - 15;
      if (y < size.height * .34) {
        p.color = Colors.white.withValues(alpha: .75);
        for (final (dx, dy, r) in [
          (-24.0, 4.0, 15.0),
          (0.0, -5.0, 22.0),
          (25.0, 5.0, 14.0),
        ]) {
          c.drawCircle(Offset(x + dx, y + dy), r, p);
        }
      } else {
        // Rounded trees, so the climb has a sense of height.
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - 3, y, 6, 30),
            const Radius.circular(3),
          ),
          p..color = const Color(0xffa8793f),
        );
        c.drawOval(
          Rect.fromCenter(center: Offset(x, y - 8), width: 40, height: 50),
          p..color = Color(rng.nextBool() ? 0xff8dc26f : 0xff6fb07a),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TrailLand old) => false;
}

/// Specks floating through the air: the more fine particles, the more specks.
class _Drift extends StatefulWidget {
  const _Drift({required this.count, required this.color});
  final int count;
  final Color color;
  @override
  State<_Drift> createState() => _DriftState();
}

class _DriftState extends State<_Drift> with SingleTickerProviderStateMixin {
  late final flow = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? flow.stop() : flow.repeat();
  }

  @override
  void dispose() {
    flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _Specks(flow, widget.count, widget.color)),
  );
}

class _Specks extends CustomPainter {
  _Specks(this.flow, this.count, this.color) : super(repaint: flow);
  final Animation<double> flow;
  final int count;
  final Color color;
  @override
  void paint(Canvas c, Size size) {
    final rng = math.Random(3);
    final p = Paint();
    for (int i = 0; i < count; i++) {
      // Whole laps, so nothing jumps when the loop restarts.
      final laps = 1 + rng.nextInt(3);
      final x = (rng.nextDouble() + flow.value * laps) % 1;
      final y = rng.nextDouble();
      final sway = math.sin((flow.value * 6 + rng.nextDouble()) * math.pi * 2);
      final r = 1.2 + rng.nextDouble() * 3.2;
      c.drawCircle(
        Offset(x * (size.width + 20) - 10, y * size.height + sway * 9),
        r,
        p..color = color.withValues(alpha: .18 + rng.nextDouble() * .34),
      );
    }
  }

  @override
  bool shouldRepaint(_Specks old) => old.count != count || old.color != color;
}

/// Fills while it is held, so a cigarette is never logged by accident.
class _HoldToLog extends StatefulWidget {
  const _HoldToLog({required this.color, required this.onDone});
  final Color color;
  final VoidCallback onDone;
  @override
  State<_HoldToLog> createState() => _HoldToLogState();
}

class _HoldToLogState extends State<_HoldToLog>
    with SingleTickerProviderStateMixin {
  late final AnimationController fill =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 750),
      )..addStatusListener((s) {
        if (s != AnimationStatus.completed) return;
        HapticFeedback.mediumImpact();
        widget.onDone();
        fill.value = 0;
      });

  @override
  void dispose() {
    fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Log one cigarette',
    onTap: widget.onDone,
    child: Listener(
      onPointerDown: (_) => fill.forward(),
      onPointerUp: (_) => fill.reverse(),
      onPointerCancel: (_) => fill.reverse(),
      child: AnimatedBuilder(
        animation: fill,
        builder: (context, _) => SizedBox.square(
          dimension: 92,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.square(
                dimension: 92,
                child: CircularProgressIndicator(
                  value: fill.value,
                  strokeWidth: 7,
                  color: const Color(0xffe0552f),
                  backgroundColor: Colors.white70,
                ),
              ),
              Transform.scale(
                scale: 1 - fill.value * .1,
                child: CircleAvatar(
                  radius: 38,
                  backgroundColor: widget.color,
                  child: const Icon(
                    Icons.smoking_rooms_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
