import 'dart:math';

import 'package:flutter/material.dart';

/// The air around the lung. Fine particles turn the sky from blue to brown and
/// fill it with specks. A picture of the PM2.5, not a measurement.
class OpenSky extends StatefulWidget {
  const OpenSky({super.key, required this.pm25});

  /// µg/m³. Zero, as when there is no air data, shows a clear sky.
  final double pm25;

  @override
  State<OpenSky> createState() => _OpenSkyState();
}

class _OpenSkyState extends State<OpenSky> with SingleTickerProviderStateMixin {
  late final _flow = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _flow.stop() : _flow.repeat();
  }

  @override
  void dispose() {
    _flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    // Only the air fades. Day and night switch along with the text on them.
    tween: Tween(end: (widget.pm25 / 90).clamp(0.0, 1.0)),
    duration: const Duration(milliseconds: 600),
    builder: _air,
  );

  Widget _air(BuildContext context, double dirt, Widget? _) {
    Color mix(int clean, int dirty) =>
        Color.lerp(Color(clean), Color(dirty), dirt)!;
    final night = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: night
              ? [mix(0xff0b2433, 0xff2a2014), mix(0xff1d4351, 0xff4a3a20)]
              : [mix(0xff8fd3f4, 0xffcdb184), mix(0xffe9f8fd, 0xfff0e4cb)],
        ),
      ),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _Specks(
            _flow,
            (widget.pm25 * 2.2).round().clamp(0, 220),
            night ? mix(0xffa9ccd9, 0xffd9b98a) : mix(0xff5d7f8d, 0xff6e4a1f),
          ),
        ),
      ),
    );
  }
}

class _Specks extends CustomPainter {
  _Specks(this.flow, this.count, this.color) : super(repaint: flow);
  final Animation<double> flow;
  final int count;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Specks cross the edges, and must not land on what is beside the sky.
    canvas.clipRect(Offset.zero & size);
    final random = Random(3);
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      // Whole laps, so nothing jumps when the loop restarts.
      final laps = 1 + random.nextInt(3);
      final x = (random.nextDouble() + flow.value * laps) % 1;
      final y = random.nextDouble();
      final sway = sin((flow.value * 6 + random.nextDouble()) * pi * 2);
      final radius = 1.2 + random.nextDouble() * 3.2;
      canvas.drawCircle(
        Offset(x * (size.width + 20) - 10, y * size.height + sway * 9),
        radius,
        paint
          ..color = color.withValues(
            alpha: (0.18 + random.nextDouble() * 0.34) * _strength(y),
          ),
      );
    }
  }

  /// Full around the lung, faint behind the words above and below it.
  static double _strength(double y) =>
      0.35 + 0.65 * (1 - ((y - 0.48).abs() / 0.28 - 0.5).clamp(0.0, 1.0));

  @override
  bool shouldRepaint(_Specks old) => old.count != count || old.color != color;
}
