import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// How things move (ADR-0031). Everything here stands still, or is there at
/// once, when the device asks for less motion.
const _ease = Curves.easeOutCubic;

bool _still(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// Rises into place the first time it is shown. A higher [order] comes later.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    this.order = 0,
    this.from = const Offset(0, 18),
    this.scale = 1,
    required this.child,
  });
  final double order;
  final Offset from;

  /// How large it starts.
  final double scale;
  final Widget child;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  static const _step = 55, _length = 460;
  late final int _wait = (widget.order * _step).round();
  late final _run = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _wait + _length),
  );
  late final _in = CurvedAnimation(
    parent: _run,
    curve: Interval(_wait / (_wait + _length), 1, curve: _ease),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still(context)) {
      _run.value = 1;
    } else if (_run.isDismissed) {
      _run.forward();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _in,
    child: AnimatedBuilder(
      animation: _in,
      builder: (context, child) => Transform.translate(
        offset: widget.from * (1 - _in.value),
        child: Transform.scale(
          scale: widget.scale + (1 - widget.scale) * _in.value,
          child: child,
        ),
      ),
      child: widget.child,
    ),
  );
}

/// Gives a little under the finger.
class Springy extends StatefulWidget {
  const Springy({super.key, required this.child});
  final Widget child;

  @override
  State<Springy> createState() => _SpringyState();
}

class _SpringyState extends State<Springy> {
  var _down = false;
  void _set(bool down) => setState(() => _down = down);

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down ? 0.92 : 1,
      duration: Duration(milliseconds: _down ? 90 : 320),
      curve: _down ? Curves.easeOut : Curves.easeOutBack,
      child: widget.child,
    ),
  );
}

/// Text that rolls over to its new wording.
class RollingText extends StatelessWidget {
  const RollingText(this.text, {super.key, this.style, this.textAlign});
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedSwitcher(
      duration: _still(context)
          ? Duration.zero
          : const Duration(milliseconds: 380),
      switchInCurve: _ease,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, turn) => FadeTransition(
        // The old words are gone before the new ones show.
        opacity: turn.drive(CurveTween(curve: const Interval(0.45, 1))),
        child: SlideTransition(
          // The old words leave upwards, the new ones follow.
          position: Tween(
            begin: Offset(0, child.key == ValueKey(text) ? 0.6 : -0.6),
            end: Offset.zero,
          ).animate(turn),
          child: child,
        ),
      ),
      child: Text(
        text,
        key: ValueKey(text),
        style: style,
        textAlign: textAlign,
      ),
    ),
  );
}

/// A number that counts up or down to its new value.
class CountingText extends StatelessWidget {
  const CountingText(this.value, this.words, {super.key, this.style});
  final double value;
  final String Function(double value) words;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: value),
    duration: _still(context)
        ? Duration.zero
        : const Duration(milliseconds: 700),
    curve: _ease,
    builder: (_, now, _) => Text(words(now), style: style),
  );
}

/// Draws a chart from left to right.
class DrawnIn extends StatelessWidget {
  const DrawnIn({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: _still(context)
        ? Duration.zero
        : const Duration(milliseconds: 1100),
    curve: Curves.easeInOutCubic,
    builder: (_, shown, child) =>
        ClipRect(clipper: _FromLeft(shown), child: child),
    child: child,
  );
}

class _FromLeft extends CustomClipper<Rect> {
  const _FromLeft(this.shown);
  final double shown;

  @override
  // Marks at the very end of a line may stick out a little, and labels in large
  // text by more, above and below.
  Rect getClip(Size size) => Rect.fromLTRB(
    -8,
    -size.height,
    (size.width + 16) * shown - 8,
    size.height * 2,
  );

  @override
  bool shouldReclip(_FromLeft old) => old.shown != shown;
}

/// The screens behind the tabs. One fades out before the next comes in.
class TabSwitch extends StatefulWidget {
  const TabSwitch({super.key, required this.index, required this.children});
  final int index;
  final List<Widget> children;

  @override
  State<TabSwitch> createState() => _TabSwitchState();
}

class _TabSwitchState extends State<TabSwitch>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    value: 1,
  );
  late int _last = widget.index;

  @override
  void didUpdateWidget(TabSwitch old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _last = old.index;
    _still(context) ? _turn.value = 1 : _turn.forward(from: 0);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _turn,
    builder: (context, _) {
      final t = _turn.value;
      final out = 1 - (t / 0.3).clamp(0.0, 1.0);
      final into = _ease.transform(((t - 0.25) / 0.75).clamp(0.0, 1.0));
      // Towards the tab that was picked.
      final way = widget.index >= _last ? 1 : -1;
      return Stack(
        fit: StackFit.expand,
        children: [
          for (final (i, child) in widget.children.indexed)
            () {
              final here = i == widget.index;
              final seen = here || i == _last && out > 0;
              return Offstage(
                offstage: !seen,
                child: TickerMode(
                  enabled: seen,
                  child: IgnorePointer(
                    ignoring: !here,
                    child: ExcludeSemantics(
                      excluding: !here,
                      child: Opacity(
                        opacity: here ? into : out,
                        child: Transform.translate(
                          offset: Offset(here ? way * 28 * (1 - into) : 0, 0),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }(),
        ],
      );
    },
  );
}

/// A screen that fades in over the last one.
Page<void> fadePage(GoRouterState state, Widget child) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: const Duration(milliseconds: 450),
  transitionsBuilder: (_, turn, _, child) => FadeTransition(
    opacity: CurvedAnimation(parent: turn, curve: _ease),
    child: child,
  ),
  child: child,
);

/// Where a screen opens from: the middle of the button that [context] is in.
List<double> openFrom(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;
  final at = box.localToGlobal(box.size.center(Offset.zero));
  return [at.dx, at.dy];
}

/// A screen that opens as a circle growing out of the button for it.
Page<void> circlePage(GoRouterState state, Widget child) {
  // iPhones go back with a swipe from the edge, which needs their own page.
  if (defaultTargetPlatform == TargetPlatform.iOS && !kIsWeb) {
    return MaterialPage(key: state.pageKey, child: child);
  }
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 620),
    reverseTransitionDuration: const Duration(milliseconds: 420),
    transitionsBuilder: (context, turn, _, child) {
      if (_still(context)) return child;
      final size = MediaQuery.sizeOf(context);
      final from = switch (state.extra) {
        [final num x, final num y] => Offset(x.toDouble(), y.toDouble()),
        _ => size.center(Offset.zero),
      };
      return AnimatedBuilder(
        animation: turn,
        builder: (_, child) => ClipPath(
          clipper: turn.isCompleted
              ? null
              : _Circle(from, Curves.easeInOutCubic.transform(turn.value)),
          clipBehavior: turn.isCompleted ? Clip.none : Clip.antiAlias,
          child: child,
        ),
        child: child,
      );
    },
    child: child,
  );
}

class _Circle extends CustomClipper<Path> {
  const _Circle(this.from, this.open);
  final Offset from;
  final double open;

  @override
  Path getClip(Size size) {
    // Reaches the corner that is furthest away.
    final far = Offset(
      max(from.dx, size.width - from.dx),
      max(from.dy, size.height - from.dy),
    ).distance;
    return Path()..addOval(Rect.fromCircle(center: from, radius: far * open));
  }

  @override
  bool shouldReclip(_Circle old) => old.open != open || old.from != from;
}
