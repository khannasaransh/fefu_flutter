part of 'main.dart';

extension _Pages on _StudyState {
  Widget row(
    IconData icon,
    String title,
    String detail,
    Widget trailing,
    VoidCallback tap,
  ) => link(
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 1),
      child: Row(
        spacing: 12,
        children: [
          Icon(icon, size: 23, color: primary),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                txt(title, 15, bold: true),
                if (detail.isNotEmpty) ...[
                  gap(4),
                  txt(detail, 13, color: quiet),
                ],
              ],
            ),
          ),
          trailing,
        ],
      ),
    ),
    tap,
  );

  Widget toggle(
    IconData icon,
    String title,
    String detail,
    bool value,
    VoidCallback tap,
  ) => row(
    icon,
    title,
    detail,
    Switch(
      value: value,
      activeThumbColor: paper,
      activeTrackColor: primary,
      onChanged: (_) => tap(),
    ),
    tap,
  );

  Widget checklist() {
    final limit = plan.limitToday;
    return Column(
      children: [
        row(
          Icons.smoking_rooms_rounded,
          '$smoked smoked',
          limit == null
              ? 'Edit today’s total'
              : smoked > limit
              ? 'Over today’s goal. Keep going.'
              : limit == 0
              ? 'Smoke-free today'
              : 'Daily limit · $limit',
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Undo one',
                onPressed: smoked > 0 ? () => change(() => smoked--) : null,
                icon: const Icon(Icons.remove),
              ),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: dark ? bg : paper,
                ),
                onPressed: log,
                tooltip: 'Log cigarette',
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          editTotal,
        ),
        Divider(height: 1, color: line),
        toggle(
          Icons.masks_outlined,
          'Wore an N95',
          'Outside today',
          mask,
          () => change(() => mask = !mask),
        ),
        Divider(height: 1, color: line),
        toggle(
          CupertinoIcons.wind,
          'Air purifier',
          'Running indoors',
          purifier,
          () => change(() => purifier = !purifier),
        ),
      ],
    );
  }

  Widget cleanAir() => panel(
    Row(
      spacing: 14,
      children: [
        Icon(CupertinoIcons.sun_max, size: 32, color: primary),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              txt('Cleanest air today', 15, bold: true),
              gap(4),
              txt('4 PM – 7 PM · Sample forecast', 13, color: quiet),
            ],
          ),
        ),
      ],
    ),
    fill: tint,
  );

  Widget page(String title, String subtitle, List<Widget> children) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        txt(title, 32, bold: true),
        gap(7),
        txt(subtitle, 15, color: quiet),
        gap(24),
        ...children,
      ],
    ),
  );

  Widget planPage() {
    final gain = plan.withPlan!.health.last - plan.asNow.health.last;
    return page(
      'Your plan',
      '${plan.today.where((s) => s.state == PlanStepState.done).length} of ${plan.today.length} steps done today',
      [
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              label('In 30 days'),
              gap(9),
              txt(
                '${gain >= 0 ? '+' : ''}${gain.toStringAsFixed(1)} health points',
                26,
                bold: true,
                color: primary,
              ),
              gap(5),
              txt(
                'For $name with this plan compared with keeping your previous habits. Infections are excluded.',
                14,
                color: quiet,
              ),
            ],
          ),
          fill: tint,
        ),
        gap(22),
        heading('Today'),
        checklist(),
        gap(14),
        cleanAir(),
        gap(24),
        heading('Smoking goal'),
        gap(4),
        txt(
          'Choose either approach. Tap again to remove a goal.',
          14,
          color: quiet,
        ),
        gap(12),
        for (final option in plan.options.where((o) => o.action.isSmoking))
          row(
            option.action == goal
                ? CupertinoIcons.check_mark_circled_solid
                : CupertinoIcons.circle,
            option.action == PlanAction.quit
                ? 'Stop now'
                : 'Cut down over 4 weeks',
            '+${option.healthGain.toStringAsFixed(1)} points in 30 days on its own',
            const SizedBox.shrink(),
            () => change(
              () => goal = goal == option.action ? null : option.action,
            ),
          ),
        gap(12),
        heading('Air protection'),
        gap(8),
        for (final option in plan.options.where((o) => !o.action.isSmoking))
          row(
            option.action == PlanAction.mask
                ? Icons.masks_outlined
                : CupertinoIcons.wind,
            option.action == PlanAction.mask ? 'Wear an N95' : 'Run a purifier',
            '+${option.healthGain.toStringAsFixed(1)} points in 30 days on its own',
            Icon(Icons.arrow_upward, color: primary),
            () => info(
              'Air protection',
              'Both steps are in your daily checklist. Toggle them there to see their effect on today’s exposure.',
            ),
          ),
      ],
    );
  }

  List<double> values(int m) => [
    for (int i = 7; i < 14; i++)
      switch (m) {
        0 => lung.days[i].dose,
        1 => lung.states[i].health,
        _ => lung.states[i].projectedLifespan,
      },
  ];
  Widget plot(int m, int selected, double height, ValueChanged<int> select) =>
      LayoutBuilder(
        builder: (context, box) {
          void pick(double x) =>
              select(((x - 14) / (box.maxWidth - 28) * 6).round().clamp(0, 6));
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (e) => pick(e.localPosition.dx),
            onHorizontalDragUpdate: (e) => pick(e.localPosition.dx),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: CustomPaint(
                    size: Size(double.infinity, height),
                    painter: _Chart(
                      values(m),
                      selected,
                      dark ? air : primary,
                      dark ? bg : paper,
                      line,
                    ),
                  ),
                ),
                gap(9),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (int i = 0; i < 7; i++)
                      SizedBox(
                        width: 28,
                        child: txt(
                          ['Wed', 'Thu', 'Fri', 'Sat', 'Sun', 'Mon', 'Tue'][i],
                          12,
                          bold: i == selected,
                          center: true,
                          color: i == selected ? primary : quiet,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      );

  Widget trendPage() {
    final data = values(metric),
        day = lung.days[7 + dayIndex],
        s = lung.states[7 + dayIndex];
    final unit = ['cigarette-equivalents', 'out of 100', 'years'][metric];
    return page('Trends', '16 – 22 December  ·  7 days', [
      Row(
        children: [
          for (final (i, title) in ['Exposure', 'Health', 'Lifespan'].indexed)
            Expanded(
              child: link(
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: txt(
                    title,
                    14,
                    bold: true,
                    color: i == metric ? primary : quiet,
                    center: true,
                  ),
                ),
                () => change(() => metric = i),
                fill: i == metric ? tint : null,
              ),
            ),
        ],
      ),
      gap(16),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            label(shortDate(day.day)),
            gap(8),
            txt('${data[dayIndex].toStringAsFixed(1)} $unit', 22, bold: true),
            gap(20),
            plot(metric, dayIndex, 174, (i) => change(() => dayIndex = i)),
            gap(20),
            txt(
              'Tap or drag to inspect a day.',
              13,
              color: quiet,
              center: true,
            ),
          ],
        ),
      ),
      gap(24),
      heading('${shortDate(day.day)} · Summary'),
      gap(14),
      metersForDay(s),
      gap(12),
      txt(
        '${day.airDose.toStringAsFixed(1)} from air  ·  ${day.logged} smoked',
        15,
      ),
      gap(12),
      txt(
        'Lung age ${s.lungAge.toStringAsFixed(1)}  ·  Projected lifespan ${s.projectedLifespan.toStringAsFixed(1)}',
        14,
        color: quiet,
      ),
      gap(20),
      Divider(color: line),
      row(
        CupertinoIcons.heart,
        'Memorial wall',
        'No past lungs',
        Icon(Icons.chevron_right, color: quiet),
        () => info(
          'Memorial wall',
          'When a digital lung’s life ends, its story will appear here.',
        ),
      ),
    ]);
  }

  Widget metersForDay(LungState s) => split(
    meter('Health', s.health, CupertinoIcons.heart_fill, smoke),
    meter('Immunity', s.immunity, CupertinoIcons.shield_fill, air),
  );

  Future<void> choose<T>(
    String title,
    Map<T, String> options,
    T current,
    ValueChanged<T> update,
  ) async {
    final answer = await showDialog<T>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: paper,
        title: txt(title, 21, bold: true),
        children: [
          for (final e in options.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, e.key),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(child: txt(e.value, 16)),
                    if (e.key == current) Icon(Icons.check, color: primary),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (mounted && answer != null) change(() => update(answer));
  }

  void chooseCity() => choose(
    'Sample city',
    {for (final c in _StudyState.cities.keys) c: c},
    city,
    (c) => city = c,
  );

  Widget settingsPage() {
    final arrow = Icon(Icons.chevron_right, color: quiet);
    return page('Settings', 'Sample data · Changes reset on reload.', [
      label('Local air'),
      gap(8),
      row(CupertinoIcons.location, 'City', city, arrow, chooseCity),
      row(
        Icons.air,
        'AQI scale',
        scale.name.toUpperCase(),
        arrow,
        () => choose(
          'AQI scale',
          const {
            AqiScale.india: 'India',
            AqiScale.us: 'US',
            AqiScale.europe: 'European',
          },
          scale,
          (s) => scale = s,
        ),
      ),
      gap(16),
      label('Habits'),
      gap(8),
      row(
        Icons.smoking_rooms_outlined,
        'Usual cigarettes per day',
        '$baseline',
        arrow,
        () async {
          final n = await askNumber(
            context,
            title: 'Usual cigarettes per day',
            label: 'Daily baseline',
          );
          if (mounted && n != null) {
            change(() {
              baseline = n;
              if (n == 0) goal = null;
            });
          }
        },
      ),
      row(
        CupertinoIcons.sun_max,
        'Time outdoors',
        '$hours hours a day',
        arrow,
        () async {
          final n = await askNumber(
            context,
            title: 'Hours outside',
            label: 'Hours per day',
            max: 24,
          );
          if (mounted && n != null) change(() => hours = n);
        },
      ),
      toggle(
        CupertinoIcons.wind,
        'Air purifier',
        'Running indoors',
        purifier,
        () => change(() => purifier = !purifier),
      ),
      gap(16),
      label('Notifications'),
      gap(8),
      toggle(
        CupertinoIcons.bell,
        'Evening check-in',
        'Preview only',
        reminder,
        () => change(() => reminder = !reminder),
      ),
      gap(18),
      panel(
        txt(
          '$name is a simulation. One day for you is ten for $name. All figures describe the digital lung and cannot predict your own health.',
          14,
          color: quiet,
        ),
      ),
    ]);
  }
}
