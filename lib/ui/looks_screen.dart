import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lung_model/lung_model.dart';

import '../app_controller.dart';
import '../data/app_state.dart';
import 'lung_character.dart';
import 'motion.dart';
import 'open_sky.dart';

(String, String) lookWords(CharacterLook look) => switch (look) {
  CharacterLook.fefu => ('FeFu', 'Soft and rosy. The first of them.'),
  CharacterLook.sprout => ('Sprout', 'Grown from a seed, leaves and all.'),
  CharacterLook.duo => ('Duo', 'Two halves, two faces.'),
  CharacterLook.nova => ('Nova', 'Made of night sky.'),
  CharacterLook.frost => ('Frost', 'Cool air, warm scarf.'),
  CharacterLook.bumble => ('Bumble', 'Small wings, big breaths.'),
};

String backdropName(Backdrop b) => switch (b) {
  Backdrop.sky => 'Open sky',
  Backdrop.meadow => 'Meadow',
  Backdrop.mountains => 'Mountains',
  Backdrop.coast => 'Coast',
  Backdrop.city => 'City',
  Backdrop.aurora => 'Aurora',
};

/// What is chosen, with null for the one that suits the place, which is [auto].
String backdropChoice(Backdrop? picked, Backdrop auto) =>
    picked == null ? 'Auto: ${backdropName(auto)}' : backdropName(picked);

/// Picks how the lung looks and what it stands in. Shown with the lung's real
/// health and today's real air (ADR-0031).
class LooksScreen extends ConsumerStatefulWidget {
  const LooksScreen({super.key});
  @override
  ConsumerState<LooksScreen> createState() => _LooksScreenState();
}

class _LooksScreenState extends ConsumerState<LooksScreen> {
  late var _look = ref.read(appProvider).value?.look ?? CharacterLook.fefu;

  /// Null for auto.
  late var _backdrop = ref.read(appProvider).value?.pickedBackdrop;

  /// Moves the lungs along when the phone is turned: two rows of them cannot
  /// share [_pages].
  final _carousel = GlobalKey();
  late final _pages = PageController(
    viewportFraction: 0.64,
    initialPage: _look.index,
  );

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _turnTo(int page) => MediaQuery.disableAnimationsOf(context)
      ? _pages.jumpToPage(page)
      : _pages.animateToPage(
          page,
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
        );

  Future<void> _save() async {
    final app = ref.read(appProvider).value;
    if (app?.look != _look || app?.pickedBackdrop != _backdrop) {
      await ref
          .read(appProvider.notifier)
          .run(
            (s) => s.updatePrefs(
              look: _look,
              backdrop: _backdrop,
              autoBackdrop: _backdrop == null,
            ),
          );
    }
    if (mounted) _close();
  }

  /// A web page can be opened here directly, with nothing to go back to.
  void _close() => context.canPop() ? context.pop() : context.go('/');

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value, lung = app?.lung;
    if (app == null || lung == null) return const Scaffold();
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          ChangingSky(
            pm25: lung.today.pm25,
            backdrop: _backdrop ?? app.autoBackdrop,
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final carousel = _Carousel(
                  key: _carousel,
                  pages: _pages,
                  onPage: (i) =>
                      setState(() => _look = CharacterLook.values[i]),
                  onTap: _turnTo,
                  lung: lung,
                  mood: app.mood,
                );
                final close = Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: 'Close without changing',
                    onPressed: _close,
                    icon: const Icon(Icons.close),
                  ),
                );
                final name = _Name(look: _look, onTurn: _turnTo);
                final backdrops = _Backdrops(
                  chosen: _backdrop,
                  auto: app.autoBackdrop,
                  pm25: lung.today.pm25,
                  onChoose: (b) => setState(() => _backdrop = b),
                );
                final use = Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _save,
                        child: const Text('Use this look'),
                      ),
                    ),
                  ),
                );
                // Low and wide, such as a phone on its side.
                if (box.maxHeight < 520 && box.maxWidth >= 480) {
                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            close,
                            // Lungs beside this one stay in this half.
                            Expanded(child: ClipRect(child: carousel)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            child: Column(children: [name, backdrops, use]),
                          ),
                        ),
                      ),
                    ],
                  );
                }
                return Column(
                  children: [
                    close,
                    Reveal(order: 3, child: name),
                    Expanded(
                      child: Reveal(order: 2, scale: 0.86, child: carousel),
                    ),
                    Reveal(order: 5, child: backdrops),
                    Reveal(order: 7, child: use),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Name extends StatelessWidget {
  const _Name({required this.look, required this.onTurn});
  final CharacterLook look;
  final ValueChanged<int> onTurn;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (name, about) = lookWords(look);
    final i = look.index, last = CharacterLook.values.length - 1;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous lung',
                  onPressed: i == 0 ? null : () => onTurn(i - 1),
                  icon: const Icon(Icons.arrow_back),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: RollingText(
                      name,
                      style: text.displayLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -2,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next lung',
                  onPressed: i == last ? null : () => onTurn(i + 1),
                  icon: const Icon(Icons.arrow_forward),
                ),
              ],
            ),
          ),
          RollingText(about, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// The lungs in a row that turns away at both ends.
class _Carousel extends StatelessWidget {
  const _Carousel({
    super.key,
    required this.pages,
    required this.onPage,
    required this.onTap,
    required this.lung,
    required this.mood,
  });
  final PageController pages;
  final ValueChanged<int> onPage;
  final ValueChanged<int> onTap;
  final Lung lung;
  final Mood mood;

  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: pages,
    onPageChanged: onPage,
    itemCount: CharacterLook.values.length,
    clipBehavior: Clip.none,
    itemBuilder: (context, i) => AnimatedBuilder(
      animation: pages,
      builder: (context, child) {
        final ready = pages.hasClients && pages.position.hasContentDimensions;
        final page = ready ? pages.page! : pages.initialPage.toDouble();
        final away = (i - page).clamp(-1.0, 1.0);
        return Opacity(
          opacity: 1 - away.abs() * 0.45,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0014)
              ..rotateY(away * -0.75)
              ..scaleByDouble(
                1 - away.abs() * 0.38,
                1 - away.abs() * 0.38,
                1,
                1,
              ),
            child: child,
          ),
        );
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(i),
        child: Semantics(
          image: true,
          label:
              '${lookWords(CharacterLook.values[i]).$1}, '
              '${i + 1} of ${CharacterLook.values.length}',
          child: LungCharacter(
            look: CharacterLook.values[i],
            health: lung.state.health,
            mood: mood,
            playful: false,
          ),
        ),
      ),
    ),
  );
}

class _Backdrops extends StatelessWidget {
  const _Backdrops({
    required this.chosen,
    required this.auto,
    required this.pm25,
    required this.onChoose,
  });

  /// Null for auto.
  final Backdrop? chosen;

  /// The one that auto stands for now.
  final Backdrop auto;
  final double pm25;
  final ValueChanged<Backdrop?> onChoose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    return Column(
      children: [
        RollingText(
          backdropChoice(chosen, auto),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) {
            const gap = 8.0;
            const choices = [null, ...Backdrop.values];
            final count = choices.length;
            // All of them side by side: nothing is hidden past an edge.
            final wide = min(
              64.0,
              (box.maxWidth - 32 - gap * (count - 1)) / count,
            );
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: gap,
              children: [
                for (final b in choices)
                  Semantics(
                    button: true,
                    selected: b == chosen,
                    label: b == null
                        ? 'Auto background, now ${backdropName(auto)}'
                        : '${backdropName(b)} background',
                    excludeSemantics: true,
                    onTap: () => onChoose(b),
                    child: Tooltip(
                      message: b == null ? 'Auto' : backdropName(b),
                      child: Springy(
                        child: InkWell(
                          onTap: () => onChoose(b),
                          borderRadius: BorderRadius.circular(18),
                          child: SizedBox(
                            width: wide,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              height: 84,
                              padding: EdgeInsets.all(b == chosen ? 4 : 0),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  width: 2.5,
                                  color: b == chosen
                                      ? scheme.primary
                                      : scheme.surface.withValues(alpha: 0.8),
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  b == chosen ? 11 : 15,
                                ),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    OpenSky(
                                      // In very dirty air they would all look
                                      // the same.
                                      pm25: min(pm25, 25),
                                      backdrop: b ?? auto,
                                      still: true,
                                    ),
                                    if (b == null)
                                      Icon(
                                        Icons.near_me,
                                        size: 20,
                                        color: scheme.onSurface,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
