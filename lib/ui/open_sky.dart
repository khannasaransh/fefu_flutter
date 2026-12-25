import 'dart:math';
import 'dart:ui' show VertexMode, Vertices;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/app_state.dart' show Backdrop;

part 'backdrops.dart';

/// The air around the lung, and the land it stands in. Fine particles turn the
/// sky from blue to brown, hide what is far away and fill the air with specks.
/// A picture of the PM2.5, not a measurement.
class OpenSky extends StatefulWidget {
  const OpenSky({
    super.key,
    required this.pm25,
    this.backdrop = Backdrop.sky,
    this.lift,
    this.still = false,
    this.hasSun = true,
  });

  /// µg/m³. Zero, as when there is no air data, shows a clear sky.
  final double pm25;
  final Backdrop backdrop;

  /// From 0 to 1, as something slides up in front. Near land moves more than
  /// far land.
  final ValueListenable<double>? lift;

  /// For small pictures of it, which need not move and have no room for specks.
  final bool still;

  /// Off where words stand where the sun or the moon would be.
  final bool hasSun;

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
    widget.still || MediaQuery.disableAnimationsOf(context)
        ? _flow.stop()
        : _flow.repeat();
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
    final (dayHigh, dayLow, nightHigh, nightLow) = _skies[widget.backdrop]!;
    final high = night ? mix(nightHigh, 0xff2a2014) : mix(dayHigh, 0xffcdb184);
    final low = night ? mix(nightLow, 0xff4a3a20) : mix(dayLow, 0xfff0e4cb);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [high, low],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.backdrop != Backdrop.sky)
            RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _Land(
                  widget.backdrop,
                  _flow,
                  widget.lift,
                  dirt: dirt,
                  night: night,
                  haze: low,
                  hasSun: widget.hasSun,
                ),
              ),
            ),
          if (!widget.still)
            RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _Specks(
                  _flow,
                  (widget.pm25 * 2.2).round().clamp(0, 220),
                  night
                      ? mix(0xffa9ccd9, 0xffd9b98a)
                      : mix(0xff5d7f8d, 0xff6e4a1f),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// An [OpenSky] that fades over when its backdrop changes.
class ChangingSky extends StatelessWidget {
  const ChangingSky({
    super.key,
    required this.pm25,
    required this.backdrop,
    this.lift,
  });
  final double pm25;
  final Backdrop backdrop;
  final ValueListenable<double>? lift;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 500),
    layoutBuilder: (now, before) =>
        Stack(fit: StackFit.expand, children: [...before, ?now]),
    child: OpenSky(
      key: ValueKey(backdrop),
      pm25: pm25,
      backdrop: backdrop,
      lift: lift,
    ),
  );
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
