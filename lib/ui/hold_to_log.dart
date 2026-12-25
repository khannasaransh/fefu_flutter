import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Fills while it is held, so a cigarette is never logged by accident.
class HoldToLog extends StatefulWidget {
  const HoldToLog({
    super.key,
    required this.onDone,
    required this.onShort,
    this.quiet = false,
  });
  final VoidCallback onDone;

  /// Let go too soon, so nothing was logged.
  final VoidCallback onShort;

  /// Drawn less boldly, for people who do not smoke.
  final bool quiet;

  @override
  State<HoldToLog> createState() => _HoldToLogState();
}

class _HoldToLogState extends State<HoldToLog> with TickerProviderStateMixin {
  late final AnimationController _fill =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 750),
        // Reduced motion must not shorten the hold into a tap.
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((s) {
        if (s != AnimationStatus.completed) return;
        HapticFeedback.mediumImpact();
        _logged();
        _fill.value = 0;
      });

  /// Smoke, going up from the button to the lung.
  late final _smoke = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  var _focused = false;

  /// Where the finger came down. Null once it has moved off, as in a scroll
  /// that starts here.
  Offset? _downAt;

  static final _keys = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.space,
  };

  void _logged() {
    widget.onDone();
    if (!MediaQuery.disableAnimationsOf(context)) _smoke.forward(from: 0);
  }

  void _press() => _fill.forward();

  // Also when nothing has filled yet: a quick tap ends before the first frame.
  void _release() => _fill.reverse();

  void _letGo() {
    // Still filling, so it was not held for long enough.
    if (_fill.status == AnimationStatus.forward) widget.onShort();
    _release();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (!_keys.contains(e.logicalKey)) return KeyEventResult.ignored;
    if (e is KeyDownEvent) _press();
    if (e is KeyUpEvent) _letGo();
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _fill.dispose();
    _smoke.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Log one cigarette',
      onTap: _logged,
      excludeSemantics: true,
      child: Focus(
        onKeyEvent: _onKey,
        onFocusChange: (on) {
          if (!on) _release();
          setState(() => _focused = on);
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            _downAt = e.position;
            _press();
          },
          onPointerMove: (e) {
            final start = _downAt;
            // As far as a page waits before it scrolls. A thumb that holds
            // still wobbles by less.
            if (start == null || (e.position - start).distance < kTouchSlop) {
              return;
            }
            _downAt = null;
            _release();
          },
          onPointerUp: (_) {
            if (_downAt != null) _letGo();
          },
          onPointerCancel: (_) => _release(),
          child: AnimatedBuilder(
            animation: _fill,
            builder: (context, icon) => SizedBox.square(
              dimension: 92,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(painter: _Smoke(_smoke)),
                    ),
                  ),
                  SizedBox.square(
                    dimension: 85,
                    child: CircularProgressIndicator(
                      value: _fill.value,
                      strokeWidth: 7,
                      color: const Color(0xffe0552f),
                      backgroundColor: _focused
                          ? colors.onSurface
                          : colors.surface.withValues(alpha: 0.7),
                    ),
                  ),
                  Transform.scale(scale: 1 - _fill.value * 0.1, child: icon),
                ],
              ),
            ),
            child: CircleAvatar(
              radius: 38,
              backgroundColor: widget.quiet ? colors.surface : colors.primary,
              child: Icon(
                Icons.smoking_rooms,
                color: widget.quiet ? colors.primary : colors.onPrimary,
                size: 32,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Smoke extends CustomPainter {
  _Smoke(this.rise) : super(repaint: rise);
  final Animation<double> rise;

  @override
  void paint(Canvas canvas, Size size) {
    if (!rise.isAnimating) return;
    final random = Random(6);
    for (var i = 0; i < 11; i++) {
      final start = i * 0.035;
      final t = ((rise.value - start) / (1 - 0.35)).clamp(0.0, 1.0);
      final side = random.nextDouble() * 2 - 1, wide = random.nextDouble();
      if (t == 0 || t == 1) continue;
      final up = Curves.easeOutCubic.transform(t);
      final at = Offset(
        size.width / 2 + side * 34 * up + sin(t * 5 + i) * 7,
        size.height * 0.3 - up * (120 + wide * 70),
      );
      canvas.drawCircle(
        at,
        5 + (9 + wide * 13) * up,
        Paint()
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5)
          ..color = const Color(0xff77797f).withValues(alpha: 0.42 * (1 - t)),
      );
    }
  }

  @override
  bool shouldRepaint(_Smoke old) => old.rise != rise;
}
