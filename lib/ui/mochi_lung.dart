import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:lung_model/lung_model.dart';

const _ink = Color(0xff462432);

/// Mochi, the lung as a simple drawn character: it breathes, blinks, coughs,
/// greys and gathers soot as its health falls, and wears its mood on its face.
/// The parts of a real lung are in the 3D one (ADR-0029).
class MochiLung extends StatefulWidget {
  const MochiLung({
    super.key,
    required this.health,
    required this.mood,
    this.coughs = 0,
  });

  /// 0 to 100.
  final double health;
  final Mood mood;

  /// It coughs whenever this goes up.
  final int coughs;

  @override
  State<MochiLung> createState() => _MochiLungState();
}

class _MochiLungState extends State<MochiLung> with TickerProviderStateMixin {
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4600),
  );
  late final _cough = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
  );
  var _yaw = 0.0;
  _Body? _body;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still) {
      _breath.value = 0;
      _cough.value = 0;
    } else if (!_breath.isAnimating) {
      _breath.repeat();
    }
  }

  @override
  void didUpdateWidget(MochiLung old) {
    super.didUpdateWidget(old);
    if (widget.coughs > old.coughs && !_still) {
      _cough.forward(from: 0).then((_) => _cough.value = 0);
    }
  }

  @override
  void dispose() {
    _body?.dispose();
    _breath.dispose();
    _cough.dispose();
    super.dispose();
  }

  /// Shading a new body takes a while, so it is kept until something changes.
  _Body _bodyFor(double harm) {
    final ill = widget.mood == Mood.sick || widget.mood == Mood.critical;
    final old = _body;
    if (old != null && old.harm == harm && old.yaw == _yaw && old.ill == ill) {
      return old;
    }
    old?.dispose();
    return _body = _Body(harm: harm, yaw: _yaw, ill: ill);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    // Up and down still scrolls the page.
    onHorizontalDragUpdate: (d) =>
        setState(() => _yaw += d.delta.dx * 5 / context.size!.width),
    onDoubleTap: () => setState(() => _yaw = 0),
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: 1 - widget.health / 100),
      duration: const Duration(milliseconds: 600),
      builder: (context, harm, _) => RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _MochiPainter(
            _bodyFor(harm.clamp(0.0, 1.0)),
            widget.mood,
            _breath,
            _cough,
          ),
        ),
      ),
    ),
  );
}

const _top = 59.0, _bottom = 248.0, _tall = _bottom - _top;
const _lefts = -1, _rights = 1;

/// One lobe is a stack of elliptical slices: [x] is the middle of a slice,
/// [r] half its width and [depth] half its thickness, [t] of the way down. The
/// inner wall curves in towards the windpipe, the outer one broadens below.
({double x, double r, double depth}) _slice(double t, int side) {
  final z = (2 * t - 1).abs();
  final r = 65 * pow(sqrt(max(0.0, 1 - z * z)), 0.78) * (0.67 + 0.58 * t);
  return (x: max(50 + 29 * t, r + 1.0) * side, r: r, depth: r * 0.81);
}

/// The shaded lobes, seen from one angle.
class _Body {
  _Body({required this.harm, required this.yaw, required this.ill}) {
    for (final side in [_lefts, _rights]) {
      _shade(side);
    }
  }
  final double harm;
  final double yaw;
  final bool ill;
  late final sy = sin(yaw), cy = cos(yaw);
  final skin = <int, ui.Vertices>{};
  final outline = <int, Path>{};

  void dispose() {
    for (final mesh in skin.values) {
      mesh.dispose();
    }
  }

  void _shade(int side) {
    const rings = 58, segments = 62;
    const light = Color(0xffffd4cb), mid = Color(0xffff8597);
    const low = Color(0xffec537c), edge = Color(0xffac315d);
    final points = Float32List((rings + 1) * (segments + 1) * 2);
    final colors = Int32List((rings + 1) * (segments + 1));
    final corners = Uint16List(6 * rings * segments);
    Color blend(Color a, Color b, double t) =>
        Color.lerp(a, b, t.clamp(0.0, 1.0))!;
    var n = 0, k = 0;
    for (var i = 0; i <= rings; i++) {
      final t = 0.5 - 0.5 * cos(pi * i / rings);
      final here = _slice(t, side);
      final above = _slice(max(0, t - 0.001), side);
      final below = _slice(min(1, t + 0.001), side);
      // From one edge of what can be seen of the slice to the other.
      final start = atan2(sy * here.depth, cy * here.r);
      for (var j = 0; j <= segments; j++) {
        final angle = start + pi * j / segments;
        final u = cos(angle), v = sin(angle);
        final x = here.x + here.r * u;
        points[n * 2] = x * cy + here.depth * v * sy;
        points[n * 2 + 1] = _top + _tall * t;

        // The way the skin faces: to the right, down, and towards the viewer.
        final ny =
            -((below.x - above.x) * u + (below.r - above.r)) /
            (_tall * (i == 0 || i == rings ? 0.001 : 0.002));
        final nz = v / 0.81, length = sqrt(u * u + ny * ny + nz * nz);
        final right = (u * cy + nz * sy) / length;
        final down = ny / length;
        final front = (nz * cy - u * sy) / length;

        final lit = (-0.42 * right - 0.66 * down + 0.62 * front).clamp(
          -1.0,
          1.0,
        );
        final glow = pow(
          max(0.0, -0.35 * right - 0.45 * down + 0.82 * front),
          11,
        );
        final rim = pow(1 - front.clamp(0.0, 1.0), 3);
        var color = blend(low, mid, 0.36 + lit * 0.86);
        color = blend(color, light, 0.39 + lit * 0.45 - t * 0.52);
        color = blend(
          color,
          edge,
          (0.25 - lit) * 0.37 + max(0, 18 - x.abs()) * 0.021,
        );
        color = blend(color, const Color(0xfffff7ee), glow * 0.36);
        color = blend(color, light, rim * 0.44);
        color = blend(color, const Color(0xff655964), harm * harm * 0.88);
        if (ill) color = blend(color, const Color(0xffa68b82), 0.25);
        colors[n] = color.toARGB32();

        if (i > 0 && j > 0) {
          final up = n - segments - 1;
          for (final corner in [up - 1, up, n, n, n - 1, up - 1]) {
            corners[k++] = corner;
          }
        }
        n++;
      }
    }
    Offset at(int i, int j) {
      final p = 2 * (i * (segments + 1) + j);
      return Offset(points[p], points[p + 1]);
    }

    outline[side] = Path()
      ..addPolygon([
        for (var i = 0; i <= rings; i++) at(i, 0),
        for (var i = rings; i >= 0; i--) at(i, segments),
      ], true);
    skin[side] = ui.Vertices.raw(
      VertexMode.triangles,
      points,
      colors: colors,
      indices: corners,
    );
  }
}

class _MochiPainter extends CustomPainter {
  _MochiPainter(this.body, this.mood, this.breath, this.cough)
    : super(repaint: Listenable.merge([breath, cough]));
  final _Body body;
  final Mood mood;
  final Animation<double> breath;
  final Animation<double> cough;

  bool get _joy => mood == Mood.happy || mood == Mood.content;
  bool get _coughing => cough.value > 0 && cough.value < 0.8;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final time = breath.value;
    final shake = sin(cough.value * pi * 8) * (1 - cough.value);
    // A damaged lung breathes less deeply.
    final air =
        (0.5 - 0.5 * cos(time * pi * 2)) * (1 - body.harm * 0.76) -
        shake.abs() * 0.3;
    final open = max(0.1, min(1.0, (time - 0.72).abs() * 32));

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(min(size.width / 305, size.height / 282));
    canvas.translate(shake * 6, -141 + shake.abs() * 4);
    final cy = body.cy, sy = body.sy;
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 260),
        width: 216 * sqrt(cy * cy + sy * sy * 0.31),
        height: 11,
      ),
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
        ..color = const Color(0x29382c35),
    );
    _windpipe(canvas);
    // Both lobes swell from the top, where they hang from the windpipe.
    canvas.translate(0, _top);
    canvas.scale(1 + 0.044 * air, 1 + 0.031 * air);
    canvas.translate(0, -_top);
    final near = sy > 0 ? _lefts : _rights;
    _lobe(canvas, -near, open);
    _lobe(canvas, near, open);
    if (cy > 0.56) {
      // Fades as it turns away, because it has no skin of its own to sit on.
      final seen = ((cy - 0.56) / 0.14).clamp(0.0, 1.0);
      canvas.translate(sy * 50, _top + _tall * 0.6);
      canvas.scale(cy, 1);
      if (seen < 1) {
        canvas.saveLayer(
          const Rect.fromLTRB(-20, -15, 20, 25),
          Paint()..color = Colors.white.withValues(alpha: seen),
        );
      }
      _mouth(canvas);
      if (seen < 1) canvas.restore();
    }
    canvas.restore();
  }

  void _lobe(Canvas canvas, int side, double open) {
    canvas.save();
    canvas.drawVertices(body.skin[side]!, BlendMode.src, Paint());
    canvas.clipPath(body.outline[side]!);

    /// Draws at [x] from the middle and [y] down, turned along with the skin.
    void onSkin(double x, double y, VoidCallback draw) {
      final s = _slice(((y - _top) / _tall).clamp(0.01, 0.99), side);
      final u = ((x * side - s.x) / s.r).clamp(-0.999, 0.999);
      final v = sqrt(1 - u * u);
      final facing = body.cy * v - body.sy * u * s.depth / s.r;
      if (facing < 0.08) return;
      canvas.save();
      canvas.translate((s.x + s.r * u) * body.cy + s.depth * v * body.sy, y);
      canvas.scale(min(1.04, facing / v), 1);
      draw();
      canvas.restore();
    }

    final harm = body.harm;
    if (harm > 0.1) {
      final random = Random(side + 80);
      for (var i = 0; i < harm * 17; i++) {
        // Above and below the face, never on it.
        final across = random.nextDouble() * 1.34 - 0.67;
        final t = i.isEven
            ? 0.12 + random.nextDouble() * 0.21
            : 0.72 + random.nextDouble() * 0.19;
        final r = 2 + random.nextDouble() * 7;
        final s = _slice(t, side);
        onSkin(s.x.abs() + s.r * across, _top + _tall * t, () {
          canvas.drawCircle(
            Offset.zero,
            r,
            Paint()
              ..color = Color.fromRGBO(54, 42, 54, 0.14 + 0.53 * harm)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
          );
          _dot(
            canvas,
            r * 0.92,
            -r * 0.85,
            r * 0.33,
            r * 0.33,
            const Color(0x60332839),
          );
        });
      }
    }
    onSkin(side == _lefts ? 77 : 45, _top + _tall * 0.19, () {
      canvas.rotate(side == _lefts ? 0.54 : 0.22);
      _dot(canvas, 0, 0, 6, 14, Colors.white60);
      _dot(canvas, 1, 21, 3, 3, Colors.white54);
    });
    const eyes = _top + _tall * 0.53;
    onSkin(43, eyes, () => _eye(canvas, side, open));
    if (_joy) onSkin(72, eyes + 21, () => _cheek(canvas));
    canvas.restore();
  }

  void _cheek(Canvas canvas) {
    const blush = Color(0xfff33b68);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 41.6, height: 24),
      Paint()
        ..color = blush.withValues(alpha: 0.44)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    _dot(canvas, 0, 0, 16, 8.2, blush.withValues(alpha: 0.56));
    for (final x in [-5.0, 2.0]) {
      _line(
        canvas,
        Path()
          ..moveTo(x + 2, -3)
          ..lineTo(x, 2),
        2.6,
        Colors.white60,
      );
    }
  }

  void _eye(Canvas canvas, int side, double open) {
    const r = 14.0;
    if (mood == Mood.critical) {
      // Squeezed shut: > <
      _line(
        canvas,
        Path()
          ..moveTo(side * r * 0.75, -r * 0.8)
          ..lineTo(-side * r * 0.75, 0)
          ..lineTo(side * r * 0.75, r * 0.8),
        7,
      );
      return;
    }
    if (mood == Mood.sick || _coughing) {
      _line(canvas, _arc(r, 1, _joy ? -r * 1.5 : r), 7.8);
      return;
    }
    canvas.save();
    canvas.scale(1, open);
    _dot(canvas, 0, 0, r, r * 1.22, _ink);
    _dot(canvas, 0, r * 0.51, r * 0.65, r * 0.39, const Color(0xff834255));
    _dot(canvas, -r * 0.3, -r * 0.48, r * 0.33, r * 0.34, Colors.white);
    _dot(
      canvas,
      r * 0.36,
      r * 0.24,
      r * 0.16,
      r * 0.16,
      const Color(0xffffe7db),
    );
    canvas.restore();
    if (_joy) return;
    canvas.save();
    canvas.translate(0, -r * 1.8);
    // Sad brows rise towards the middle; uneasy ones are level.
    if (mood == Mood.sad) canvas.rotate(side * 0.38);
    _line(canvas, _arc(r, 1, -r * 0.6), 4.3);
    canvas.restore();
  }

  void _mouth(Canvas canvas) {
    const r = 13.0;
    if (_coughing || mood == Mood.sick || mood == Mood.critical) {
      _dot(canvas, 0, 1, r * 0.58, r * 0.68, _ink);
      return;
    }
    switch (mood) {
      case Mood.sad:
        _line(canvas, _arc(r, 4, -7), 5);
      case Mood.uneasy:
        _line(
          canvas,
          Path()
            ..moveTo(-r, 1)
            ..quadraticBezierTo(-r / 2, -7, 0, 1)
            ..quadraticBezierTo(r / 2, 9, r, 1),
          5,
        );
      case Mood.content:
        _line(canvas, _arc(r, 0, r * 1.45), 5);
      default:
        final smile = Path()
          ..moveTo(-r, -2)
          ..quadraticBezierTo(0, 0, r, -2)
          ..cubicTo(r * 0.95, r * 1.65, -r * 0.95, r * 1.65, -r, -2);
        canvas.drawPath(smile, Paint()..color = _ink);
        canvas.save();
        canvas.clipPath(smile);
        _dot(canvas, 0, r * 1.15, r * 0.79, r * 0.65, const Color(0xffff7185));
        canvas.restore();
    }
  }

  void _windpipe(Canvas canvas) {
    const dark = Color(0xffe99583), light = Color(0xffffdcc1);
    const high = 20.0, end = _top + 27, r = 17.0;
    for (final side in [_lefts, _rights]) {
      final branch = Path()
        ..moveTo(0, end - 15)
        ..quadraticBezierTo(0, end, side * body.cy * 54, end + 19);
      _line(canvas, branch, 24, dark);
      _line(canvas, branch, 15, Color.lerp(light, dark, 0.4)!);
    }
    final round = LinearGradient(
      colors: [dark, light, Color.lerp(dark, light, 0.58)!, dark],
      stops: const [0, 0.32, 0.64, 1],
    ).createShader(const Rect.fromLTRB(-r, 0, r, end));
    for (var i = 4; i >= 0; i--) {
      final y = high + i * 14;
      canvas.drawRRect(
        RRect.fromLTRBR(-r, y - 7, r, y + 11, const Radius.circular(7)),
        Paint()..shader = round,
      );
      _line(
        canvas,
        Path()
          ..moveTo(-r + 3, y + 7)
          ..quadraticBezierTo(0, y + 11, r - 3, y + 7),
        2,
        dark.withValues(alpha: 0.7),
      );
    }
    _dot(canvas, 0, high - 4, r, 6, light);
    _dot(canvas, 0, high - 4, r * 0.68, 3.5, dark);
  }

  /// A curve from side to side at [y], pulled towards [bend].
  static Path _arc(double r, double y, double bend) => Path()
    ..moveTo(-r, y)
    ..quadraticBezierTo(0, bend, r, y);

  static void _dot(
    Canvas canvas,
    double x,
    double y,
    double rx,
    double ry,
    Color color,
  ) => canvas.drawOval(
    Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
    Paint()..color = color,
  );

  static void _line(
    Canvas canvas,
    Path path,
    double width, [
    Color color = _ink,
  ]) => canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color,
  );

  @override
  bool shouldRepaint(_MochiPainter old) => old.body != body || old.mood != mood;
}
