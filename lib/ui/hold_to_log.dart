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

class _HoldToLogState extends State<HoldToLog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fill =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 750),
        // Reduced motion must not shorten the hold into a tap.
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((s) {
        if (s != AnimationStatus.completed) return;
        HapticFeedback.mediumImpact();
        widget.onDone();
        _fill.value = 0;
      });
  var _focused = false;

  static final _keys = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.space,
  };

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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Log one cigarette',
      onTap: widget.onDone,
      excludeSemantics: true,
      child: Focus(
        onKeyEvent: _onKey,
        onFocusChange: (on) {
          if (!on) _release();
          setState(() => _focused = on);
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => _press(),
          onPointerUp: (_) => _letGo(),
          onPointerCancel: (_) => _release(),
          child: AnimatedBuilder(
            animation: _fill,
            builder: (context, icon) => SizedBox.square(
              dimension: 92,
              child: Stack(
                alignment: Alignment.center,
                children: [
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
