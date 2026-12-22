part of 'main.dart';

enum LungDesign {
  pip('Pip', 'Original', 0xffe2edfa),
  mochi('Mochi', 'Rosy cheeks', 0xffffe4e3),
  sprout('Sprout', 'Leafy airways', 0xffdcf2e5),
  duo('Duo', 'Two little faces', 0xffffebcc),
  nova('Nova', 'Starry branches', 0xffe5e3ff);

  const LungDesign(this.title, this.feature, this.backdrop);
  final String title, feature;
  final int backdrop;
}

extension _Gallery on _StudyState {
  Widget gallery() {
    const ink = Color(0xff193c35), secondary = Color(0xff546c68);
    final width = MediaQuery.sizeOf(context).width;
    final small = width < 600, cols = width < 940 ? 2 : 4;
    final space = small ? 12.0 : 20.0;
    final (mood, harm) = [
      (Mood.happy, .02),
      (Mood.uneasy, .44),
      (Mood.sick, .72),
    ][sample];
    Widget text(
      String s,
      double size, {
      bool subtle = false,
      bool bold = true,
    }) => Text(
      s,
      style: TextStyle(
        color: subtle ? secondary : ink,
        fontSize: size,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        letterSpacing: size > 20 ? -.7 : 0,
      ),
    );
    Widget card(LungDesign design, double w) {
      final bg = Color(design.backdrop);
      return SizedBox(
        width: w,
        child: Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(small ? 21 : 30),
          child: InkWell(
            onTap: () => selectLung(design),
            child: Column(
              children: [
                Ink(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -.25),
                      radius: .78,
                      colors: [Color.lerp(bg, Colors.white, .65)!, bg],
                    ),
                  ),
                  height: w * 1.03,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      w * .058,
                      w * .057,
                      w * .058,
                      w * .024,
                    ),
                    child: Semantics(
                      image: true,
                      label: '${design.title}, ${mood.name}. Drag to turn.',
                      child: _Companion(
                        character: design,
                        mood: mood,
                        harm: harm,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(small ? 12 : 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            text(design.title, small ? 18 : 24),
                            if (w >= 210) ...[
                              const SizedBox(height: 3),
                              text(
                                design.feature,
                                14,
                                subtle: true,
                                bold: false,
                              ),
                            ],
                          ],
                        ),
                      ),
                      CircleAvatar(
                        backgroundColor: bg,
                        radius: small ? 14 : 19,
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          color: ink,
                          size: small ? 16 : 21,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final controls = Material(
      color: const Color(0xffe2ece7),
      borderRadius: BorderRadius.circular(30),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, s) in ['Happy', 'Strained', 'Sick'].indexed)
            Semantics(
              selected: sample == i,
              child: TextButton(
                onPressed: () => change(() => sample = i),
                style: TextButton.styleFrom(
                  minimumSize: Size(small ? 78 : 98, 44),
                  backgroundColor: sample == i ? ink : null,
                  foregroundColor: sample == i ? Colors.white : ink,
                ),
                child: Text(s),
              ),
            ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: const Color(0xfff3f7f4),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(small ? 16 : 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.air_rounded, color: ink),
                      const SizedBox(width: 9),
                      text(appName, 16),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => selectLung(widget.character),
                        icon: const Icon(Icons.close, size: 17),
                        label: const Text('Close'),
                        style: TextButton.styleFrom(foregroundColor: secondary),
                      ),
                    ],
                  ),
                  SizedBox(height: small ? 12 : 30),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    runSpacing: 16,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: width >= 940 ? 495 : width,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            text('Choose a lung', small ? 31 : 40),
                            const SizedBox(height: 7),
                            text(
                              'Drag to rotate. Tap a character to try it in ${_designs[v]}.',
                              small ? 14 : 16,
                              bold: false,
                              subtle: true,
                            ),
                          ],
                        ),
                      ),
                      controls,
                      if (width >= 940)
                        const SizedBox(width: double.infinity, height: 0),
                    ],
                  ),
                  SizedBox(height: small ? 18 : 16),
                  LayoutBuilder(
                    builder: (context, constraints) => Wrap(
                      spacing: space,
                      runSpacing: space,
                      children: [
                        for (final design in LungDesign.values.skip(1))
                          card(
                            design,
                            (constraints.maxWidth - (cols - 1) * space) / cols,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton.icon(
                      icon: const Icon(Icons.history_rounded, size: 19),
                      label: const Text('Use the original Pip'),
                      onPressed: () => selectLung(LungDesign.pip),
                      style: TextButton.styleFrom(foregroundColor: ink),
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
