part of 'main.dart';

extension _Homes on _StudyState {
  Widget location() => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(
        child: link(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 5,
              children: [
                Icon(CupertinoIcons.location_solid, size: 16, color: primary),
                Flexible(child: txt(city, 14, bold: true)),
                Icon(Icons.keyboard_arrow_down, size: 16, color: quiet),
              ],
            ),
          ),
          chooseCity,
        ),
      ),
      Flexible(
        child: link(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 11),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Icon(
                  Icons.circle,
                  size: 9,
                  color: index.value <= 50
                      ? const Color(0xff30ad77)
                      : index.value <= 100
                      ? const Color(0xffeba735)
                      : const Color(0xffed705e),
                ),
                Flexible(
                  child: txt(
                    'AQI ${index.value} · ${index.label}',
                    12,
                    bold: true,
                  ),
                ),
              ],
            ),
          ),
          showAir,
          fill: dark ? paper : Colors.white.withValues(alpha: .8),
          radius: 30,
        ),
      ),
    ],
  );
  Widget avatar() => Semantics(
    label: '$name, $mood. Drag to turn.',
    image: true,
    child: widget.character == LungDesign.pip
        ? Lung3D(state: state, coughs: smoked)
        : _Companion(
            character: widget.character,
            mood: state.mood,
            harm: 1 - state.health / 100,
            coughs: smoked,
          ),
  );
  Widget cube() => link(
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(CupertinoIcons.cube, size: 17, color: ink),
          txt('3D', 13, bold: true),
        ],
      ),
    ),
    explore,
    fill: dark ? tint : const Color(0xf5ffffff),
    radius: 30,
  );
  Widget meters() => split(
    meter(
      'Health',
      state.health,
      CupertinoIcons.heart_fill,
      const Color(0xffed7783),
    ),
    meter(
      'Immunity',
      state.immunity,
      CupertinoIcons.shield_fill,
      dark ? air : const Color(0xff419f95),
    ),
    space: 24,
  );
  Widget meter(String title, double number, IconData icon, Color c) => Column(
    children: [
      Row(
        spacing: 5,
        children: [
          Icon(icon, color: c, size: 17),
          Expanded(child: txt(title, 13, bold: true)),
          txt('${number.round()}', 15, bold: true),
        ],
      ),
      gap(9),
      LinearProgressIndicator(
        value: number / 100,
        minHeight: 6,
        borderRadius: BorderRadius.circular(10),
        backgroundColor: c.withValues(alpha: .17),
        color: c,
      ),
    ],
  );
  Widget ages() => link(
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: txt(
              'Lung age  ${state.lungAge.toStringAsFixed(1)}',
              13,
              color: quiet,
            ),
          ),
          txt(
            'Projected lifespan  ${state.projectedLifespan.toStringAsFixed(1)}',
            13,
            color: quiet,
          ),
          Icon(Icons.chevron_right, size: 18, color: quiet),
        ],
      ),
    ),
    () => info(
      'Lung age',
      'One day here equals ten days for $name. Projected lifespan is the simulated age $name might reach if the last week’s exposure continued.\n\nEstimate, not medical advice.',
    ),
  );
  Widget source(IconData icon, String text, Color c, {VoidCallback? onTap}) {
    final body = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Icon(icon, color: c, size: 20),
        txt(text, 14, bold: true, color: ink),
        if (onTap != null) Icon(Icons.edit_outlined, color: quiet, size: 14),
      ],
    );
    return onTap == null
        ? body
        : link(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: body,
            ),
            onTap,
          );
  }

  Widget sources() => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 10,
    children: [
      source(
        Icons.air_rounded,
        '${lung.today.airDose.toStringAsFixed(1)} from air',
        air,
      ),
      source(
        Icons.smoking_rooms_rounded,
        '$smoked smoked',
        smoke,
        onTap: editTotal,
      ),
    ],
  );
  Widget exposure() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          label('Today’s exposure'),
          link(
            Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(CupertinoIcons.info_circle, size: 18, color: quiet),
            ),
            showDose,
          ),
        ],
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            txt('≈ ${dose.toStringAsFixed(1)}', 39, bold: true),
            txt('  cigarettes', 22, bold: true),
          ],
        ),
      ),
      gap(14),
      Row(
        children: [
          Expanded(
            flex: (lung.today.airDose * 100).round(),
            child: Container(
              height: 9,
              decoration: BoxDecoration(
                color: air,
                borderRadius: BorderRadius.circular(9),
              ),
            ),
          ),
          if (smoked > 0) ...[
            const SizedBox(width: 4),
            Expanded(
              flex: smoked * 100,
              child: Container(
                height: 9,
                decoration: BoxDecoration(
                  color: smoke,
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
          ],
        ],
      ),
      gap(5),
      sources(),
    ],
  );
  Widget shortcuts() => split(
    action('Log cigarette', Icons.add_rounded, log),
    action(
      mask ? 'N95 worn' : 'Wore N95',
      mask ? Icons.check_rounded : Icons.masks_outlined,
      () => change(() => mask = !mask),
      solid: mask,
    ),
    space: 10,
  );

  Widget planLink() {
    final done = plan.today.where((s) => s.state == PlanStepState.done).length;
    return link(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          spacing: 12,
          children: [
            SizedBox.square(
              dimension: 25,
              child: CircularProgressIndicator(
                value: done / plan.today.length,
                backgroundColor: line,
                color: primary,
                strokeCap: StrokeCap.round,
                strokeWidth: 4,
              ),
            ),
            Expanded(child: txt('Today’s plan', 16, bold: true)),
            txt('$done of ${plan.today.length} done', 13, color: quiet),
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: quiet),
          ],
        ),
      ),
      () => setTab(1),
    );
  }

  // A · A home for the lung, with watercolour hills behind the real mesh.
  Widget meadow() {
    final h = wide
        ? 444.0
        : (MediaQuery.sizeOf(context).height * .408).clamp(292.0, 425.0);
    final scene = ClipRRect(
      borderRadius: BorderRadius.circular(wide ? 32 : 0),
      child: SizedBox(
        height: h,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const RepaintBoundary(child: CustomPaint(painter: _Meadow())),
            Positioned(top: 9, left: 17, right: 17, child: location()),
            Positioned(
              top: 56,
              left: 20,
              right: 20,
              child: Column(
                children: [
                  txt(name, 32, bold: true),
                  txt(status, 14, color: quiet, center: true),
                ],
              ),
            ),
            Positioned(
              top: 105,
              left: 50,
              right: 50,
              bottom: wide ? 33 : 37,
              child: avatar(),
            ),
            Positioned(right: 18, bottom: wide ? 18 : 40, child: cube()),
          ],
        ),
      ),
    );
    final stats = Column(children: [meters(), ages()]);
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!wide) ...[
          meters(),
          gap(15),
          Divider(height: 1, color: line),
          gap(10),
        ],
        exposure(),
        gap(11),
        shortcuts(),
        gap(14),
        planLink(),
        if (!wide) ages(),
      ],
    );
    if (wide) {
      return columns(
        Column(
          children: [
            scene,
            gap(22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: stats,
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            gap(8),
            label('Tuesday  ·  22 December'),
            gap(8),
            txt('Today', 36, bold: true),
            gap(22),
            panel(summary, pad: 22),
            gap(18),
            cleanAir(),
          ],
        ),
      );
    }
    return ColoredBox(
      color: paper,
      child: Stack(
        children: [
          scene,
          Padding(
            padding: EdgeInsets.only(top: h - 25),
            child: Container(
              padding: const EdgeInsets.fromLTRB(21, 20, 21, 0),
              decoration: BoxDecoration(
                color: paper,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              child: summary,
            ),
          ),
        ],
      ),
    );
  }

  // B · A data-first, low-light dashboard.
  Widget pulse() {
    final chart = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        location(),
        gap(22),
        Row(
          children: [
            label('Exposure today'),
            const Spacer(),
            link(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  txt('7 days', 13, bold: true, color: primary),
                  Icon(Icons.chevron_right, color: primary, size: 18),
                ],
              ),
              () => setTab(2),
            ),
          ],
        ),
        gap(4),
        link(
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              txt('≈ ${dose.toStringAsFixed(1)}', 54, bold: true),
              txt('  cigarettes', 18, color: quiet),
            ],
          ),
          showDose,
        ),
        gap(10),
        sources(),
        gap(10),
        link(
          plot(0, 6, wide ? 205 : 115, (i) {
            change(() {
              metric = 0;
              tab = 2;
              dayIndex = i;
            });
          }),
          () => setTab(2),
        ),
        if (wide) ...[gap(24), shortcuts()],
      ],
    );
    final health = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        gap(20),
        panel(
          Column(
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: link(
                      SizedBox(
                        height: wide ? 208 : 142,
                        child: CustomPaint(
                          painter: _Orbit(primary),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: avatar(),
                          ),
                        ),
                      ),
                      explore,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: txt(name, 23, bold: true)),
                            cube(),
                          ],
                        ),
                        txt(status, 13, color: quiet),
                        gap(16),
                        meter(
                          'Health',
                          state.health,
                          CupertinoIcons.heart_fill,
                          smoke,
                        ),
                        gap(13),
                        meter(
                          'Immunity',
                          state.immunity,
                          CupertinoIcons.shield_fill,
                          air,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (wide) ages(),
            ],
          ),
          pad: 16,
        ),
        gap(18),
        if (!wide) shortcuts(),
        gap(12),
        planLink(),
        if (!wide) ages(),
        if (wide) cleanAir(),
      ],
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: wide ? 0 : 19, vertical: 10),
      child: columns(chart, health),
    );
  }

  // C · A daily journal with the plan directly on the home screen.
  Widget daybook() {
    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  label('Tuesday, 22 December'),
                  gap(6),
                  txt('Today', 38, bold: true),
                ],
              ),
            ),
            const CustomPaint(size: Size(78, 56), painter: _Sun()),
          ],
        ),
        gap(17),
        Row(
          children: [
            for (int i = 0; i < 7; i++)
              Expanded(
                child: link(
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      children: [
                        txt(
                          ['W', 'T', 'F', 'S', 'S', 'M', 'T'][i],
                          11,
                          color: i == 6 ? paper : quiet,
                          bold: true,
                        ),
                        gap(7),
                        txt(
                          '${16 + i}',
                          16,
                          bold: true,
                          color: i == 6 ? paper : ink,
                        ),
                      ],
                    ),
                  ),
                  () => change(() {
                    dayIndex = i;
                    tab = 2;
                    metric = 0;
                  }),
                  fill: i == 6 ? primary : null,
                  radius: 24,
                ),
              ),
          ],
        ),
        gap(20),
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        label('Daily exposure'),
                        gap(4),
                        txt('≈ ${dose.toStringAsFixed(1)}', 38, bold: true),
                        txt('cigarettes', 17, bold: true),
                        gap(9),
                        link(
                          txt(
                            '${lung.today.airDose.toStringAsFixed(1)} air  +  $smoked smoked',
                            13,
                            color: ink,
                          ),
                          showDose,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: link(
                      SizedBox(
                        height: wide ? 190 : 128,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            avatar(),
                            Positioned(
                              right: 0,
                              top: 0,
                              child: Icon(
                                CupertinoIcons.arrow_up_right,
                                size: 18,
                                color: primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      explore,
                    ),
                  ),
                ],
              ),
              gap(12),
              Divider(height: 1, color: line),
              gap(12),
              Row(
                children: [
                  Expanded(
                    child: txt(moodLine(name, state.mood), 14, bold: true),
                  ),
                  cube(),
                ],
              ),
            ],
          ),
          fill: const Color(0xffffe7d5),
        ),
        gap(6),
        location(),
        if (wide) ...[gap(12), meters(), ages()],
      ],
    );
    final tasks = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        gap(18),
        Row(
          children: [
            Expanded(child: txt('Daily check-in', 22, bold: true)),
            link(
              txt('Edit plan', 14, bold: true, color: primary),
              () => setTab(1),
            ),
          ],
        ),
        gap(8),
        checklist(),
        gap(18),
        cleanAir(),
        if (!wide) ...[gap(24), meters(), ages()],
      ],
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 0 : 20, 22, wide ? 0 : 20, 0),
      child: columns(head, tasks),
    );
  }
}
