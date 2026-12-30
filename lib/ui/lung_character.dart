import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:lung_model/lung_model.dart';

import '../data/app_state.dart' show CharacterLook;
import '../lung3d/parts.dart';

part 'character_body.dart';
part 'lung_styles.dart';

/// The lung as a simple drawn character: it breathes, blinks, coughs, greys and
/// gathers soot as its health falls, and wears its mood on its face. Every
/// [CharacterLook] follows the same rules (ADR-0029, ADR-0031). The parts of a real
/// lung are in the 3D one.
class LungCharacter extends StatefulWidget {
  const LungCharacter({
    super.key,
    this.look = CharacterLook.fefu,
    required this.health,
    required this.mood,
    this.coughs = 0,
    this.playful = true,
    this.lungful,
  });
  final CharacterLook look;

  /// 0 to 100.
  final double health;
  final Mood mood;

  /// It coughs whenever this goes up.
  final int coughs;

  /// Can be poked and turned. Off where a swipe means something else.
  final bool playful;

  /// How full of air it is, 0 to 1, to breathe along with. Then it breathes
  /// deeply whatever its health. Null lets it breathe by itself.
  final Animation<double>? lungful;

  @override
  State<LungCharacter> createState() => _LungCharacterState();
}

class _LungCharacterState extends State<LungCharacter>
    with TickerProviderStateMixin {
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4600),
  );
  late final _cough = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
  );
  late final _poke = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  );

  /// How far it is turned. It keeps turning for a moment when let go.
  late final _yaw = AnimationController.unbounded(vsync: this, value: 0)
    ..addListener(() => setState(() {}));
  _Body? _body;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still) {
      _breath.value = 0;
      _cough.value = 0;
      _poke.value = 0;
    } else if (!_breath.isAnimating) {
      _breath.repeat();
    }
  }

  @override
  void didUpdateWidget(LungCharacter old) {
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
    _poke.dispose();
    _yaw.dispose();
    super.dispose();
  }

  void _squash() {
    if (!_still) _poke.forward(from: 0);
  }

  void _letGo(DragEndDetails d) {
    if (_still) return;
    final speed = d.velocity.pixelsPerSecond.dx * 5 / context.size!.width;
    _yaw.animateWith(FrictionSimulation(0.04, _yaw.value, speed.clamp(-9, 9)));
  }

  void _faceFront() {
    // The nearest way round.
    final front = (_yaw.value / (2 * pi)).round() * 2 * pi;
    if (_still) {
      _yaw.value = 0;
    } else {
      _yaw.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 120, damping: 15),
          _yaw.value,
          front,
          0,
        ),
      );
    }
  }

  /// Shading a new body takes a while, so it is kept until something changes.
  _Body _bodyFor(double harm) {
    final ill = _looksIll(widget.mood);
    final yaw = _yaw.value, style = _styles[widget.look]!;
    final old = _body;
    if (old != null &&
        old.style == style &&
        old.harm == harm &&
        old.yaw == yaw &&
        old.ill == ill) {
      return old;
    }
    old?.dispose();
    return _body = _Body(style: style, harm: harm, yaw: yaw, ill: ill);
  }

  @override
  Widget build(BuildContext context) {
    final lung = TweenAnimationBuilder<double>(
      tween: Tween(end: 1 - widget.health / 100),
      duration: const Duration(milliseconds: 600),
      builder: (context, harm, _) => RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _LungPainter(
            _bodyFor(harm.clamp(0.0, 1.0)),
            widget.mood,
            _breath,
            _cough,
            _poke,
            _still ? null : widget.lungful,
          ),
        ),
      ),
    );
    if (!widget.playful) return lung;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _squash(),
      // Up and down still scrolls the page.
      onHorizontalDragStart: (_) => _yaw.stop(),
      onHorizontalDragUpdate: (d) =>
          _yaw.value += d.delta.dx * 5 / context.size!.width,
      onHorizontalDragEnd: _letGo,
      onDoubleTap: _faceFront,
      child: lung,
    );
  }
}

/// How wide the drawing is for its height. In any other shape there is room left
/// around it.
const lungShape = 305 / 282;

/// The same lung as a PNG file, standing still on nothing, for places where
/// Flutter cannot draw.
Future<Uint8List> lungPicture({
  required CharacterLook look,
  required double health,
  required Mood mood,
}) async {
  // Twice the size that it is drawn in: sharp on a phone, and well below what
  // Android accepts in a widget.
  const width = 610, height = 564;
  final body = _Body(
    style: _styles[look]!,
    harm: 1 - health / 100,
    yaw: 0,
    ill: _looksIll(mood),
  );
  const still = AlwaysStoppedAnimation(0.0);
  final recorder = ui.PictureRecorder();
  _LungPainter(
    body,
    mood,
    still,
    still,
    still,
    null,
  ).paint(Canvas(recorder), Size(width.toDouble(), height.toDouble()));
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  body.dispose();
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}

const _lefts = -1, _rights = 1;

bool _looksIll(Mood mood) => mood == Mood.sick || mood == Mood.critical;

/// The colour of the skin where it faces a given way.
class _SkinTone {
  _SkinTone(this.style, this.tones, {required double harm, required this.ill})
    : grey = harm * harm * 0.88;
  final _Style style;
  final _Tones tones;
  final double grey;
  final bool ill;

  // Plain numbers instead of colours: this runs thousands of times a turn.
  var _r = 0.0, _g = 0.0, _b = 0.0;
  void _blend(Color c, double t) {
    final k = t.clamp(0.0, 1.0);
    _r += (c.r - _r) * k;
    _g += (c.g - _g) * k;
    _b += (c.b - _b) * k;
  }

  /// [t] of the way down and [x] from the middle of the slice. The last three
  /// say how far the skin faces to the right, down and towards the viewer.
  int at(double t, double x, double right, double down, double front) {
    final (light, mid, low, edge) = tones;
    final lit = (-0.42 * right - 0.66 * down + 0.62 * front).clamp(-1.0, 1.0);
    final glow = pow(
      max(0.0, -0.35 * right - 0.45 * down + 0.82 * front),
      style.glint,
    );
    final rim = pow(1 - front.clamp(0.0, 1.0), 3);
    _r = low.r;
    _g = low.g;
    _b = low.b;
    _blend(mid, 0.36 + lit * 0.86);
    _blend(light, 0.39 + lit * 0.45 - t * 0.52);
    _blend(edge, (0.25 - lit) * 0.37 + max(0, 18 - x.abs()) * 0.021);
    if (style.foot case final foot?) _blend(foot, t * t * 0.8);
    _blend(const Color(0xfffff7ee), glow * style.gloss);
    _blend(style.rim ?? light, rim * (style.rim == null ? 0.44 : 0.84));
    _blend(const Color(0xff655964), grey);
    if (ill) _blend(const Color(0xffa68b82), 0.25);
    return Color.from(alpha: 1, red: _r, green: _g, blue: _b).toARGB32();
  }
}

/// The shaded lobes, seen from one angle.
class _Body {
  _Body({
    required this.style,
    required this.harm,
    required this.yaw,
    required this.ill,
  }) {
    for (final side in [_lefts, _rights]) {
      _shade(side);
    }
  }
  final _Style style;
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
    final s = style, top = s.top, tall = s.tall(side);
    final tones = side == _lefts ? s.left : s.right;
    final points = Float32List((rings + 1) * (segments + 1) * 2);
    final colors = Int32List((rings + 1) * (segments + 1));
    final corners = Uint16List(6 * rings * segments);
    final skinTone = _SkinTone(s, tones, harm: harm, ill: ill);
    var n = 0, k = 0;
    for (var i = 0; i <= rings; i++) {
      final t = 0.5 - 0.5 * cos(pi * i / rings);
      final here = s.slice(t, side);
      final above = s.slice(max(0, t - 0.001), side);
      final below = s.slice(min(1, t + 0.001), side);
      // From one edge of what can be seen of the slice to the other.
      final start = atan2(sy * here.depth, cy * here.r);
      for (var j = 0; j <= segments; j++) {
        final angle = start + pi * j / segments;
        final u = cos(angle), v = sin(angle);
        final x = here.x + here.r * u;
        points[n * 2] = x * cy + here.depth * v * sy;
        points[n * 2 + 1] = top + tall * t;

        // The way the skin faces: to the right, down, and towards the viewer.
        final ny =
            -((below.x - above.x) * u + (below.r - above.r)) /
            (tall * (i == 0 || i == rings ? 0.001 : 0.002));
        final nz = v / s.flat, length = sqrt(u * u + ny * ny + nz * nz);
        final right = (u * cy + nz * sy) / length;
        final down = ny / length;
        final front = (nz * cy - u * sy) / length;

        colors[n] = skinTone.at(t, x, right, down, front);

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

/// Draws the face, flat, around the origin.
mixin _FaceArt {
  _Style get style;
  Mood get mood;
  bool get _coughing;
  bool get _joy => mood == Mood.happy || mood == Mood.content;

  void _cheek(Canvas canvas, [double size = 1]) {
    final blush = style.blush;
    canvas.scale(size);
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

  void _eye(Canvas canvas, int side, double open, {bool wink = false}) {
    final r = style.eye, ink = style.ink;
    if (mood == Mood.critical) {
      // Squeezed shut: > <
      _line(
        canvas,
        Path()
          ..moveTo(side * r * 0.75, -r * 0.8)
          ..lineTo(-side * r * 0.75, 0)
          ..lineTo(side * r * 0.75, r * 0.8),
        r / 2,
        ink,
      );
      return;
    }
    if (mood == Mood.sick || _coughing || wink) {
      _line(canvas, _arc(r, 1, _joy ? -r * 1.5 : r), r * 7.8 / 14, ink);
      return;
    }
    canvas.save();
    canvas.scale(1, open);
    _dot(canvas, 0, 0, r, r * 1.22, ink);
    _dot(canvas, 0, r * 0.51, r * 0.65, r * 0.39, style.iris);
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
    _line(canvas, _arc(r, 1, -r * 0.6), r * 4.3 / 14, ink);
    canvas.restore();
  }

  void _mouth(Canvas canvas, double r) {
    final ink = style.ink, thick = r * 5 / 13;
    if (_coughing || mood == Mood.sick || mood == Mood.critical) {
      _dot(canvas, 0, 1, r * 0.58, r * 0.68, ink);
      return;
    }
    switch (mood) {
      case Mood.sad:
        _line(canvas, _arc(r, 4, -r * 7 / 13), thick, ink);
      case Mood.uneasy:
        _line(
          canvas,
          Path()
            ..moveTo(-r, 1)
            ..quadraticBezierTo(-r / 2, 1 - r * 8 / 13, 0, 1)
            ..quadraticBezierTo(r / 2, 1 + r * 8 / 13, r, 1),
          thick,
          ink,
        );
      case Mood.content:
        _line(canvas, _arc(r, 0, r * 1.45), thick, ink);
      default:
        final smile = Path()
          ..moveTo(-r, -2)
          ..quadraticBezierTo(0, 0, r, -2)
          ..cubicTo(r * 0.95, r * 1.65, -r * 0.95, r * 1.65, -r, -2);
        canvas.drawPath(smile, Paint()..color = style.grin ?? ink);
        canvas.save();
        canvas.clipPath(smile);
        _dot(canvas, 0, r * 1.15, r * 0.79, r * 0.65, const Color(0xffff7185));
        canvas.restore();
    }
  }
}

void _soot(Canvas canvas, double r, double harm) {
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
}

/// A curve from side to side at [y], pulled towards [bend].
Path _arc(double r, double y, double bend) => Path()
  ..moveTo(-r, y)
  ..quadraticBezierTo(0, bend, r, y);

void _dot(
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

void _line(Canvas canvas, Path path, double width, Color color) =>
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );

class _LungPainter extends CustomPainter with _FaceArt {
  _LungPainter(
    this.body,
    this.mood,
    this.breath,
    this.cough,
    this.poke,
    this.lungful,
  ) : super(repaint: Listenable.merge([breath, cough, poke, lungful]));
  final _Body body;
  @override
  final Mood mood;
  final Animation<double> breath;
  final Animation<double> cough;
  final Animation<double> poke;
  final Animation<double>? lungful;

  @override
  _Style get style => body.style;
  @override
  bool get _coughing => cough.value > 0 && cough.value < 0.8;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final time = breath.value;
    final shake = sin(cough.value * pi * 8) * (1 - cough.value);
    // A damaged lung breathes less deeply. One to breathe along with moves
    // enough to follow it.
    final air = switch (lungful?.value) {
      final full? => full * 3.2,
      null =>
        (0.5 - 0.5 * cos(time * pi * 2)) * (1 - body.harm * 0.76) -
            shake.abs() * 0.3,
    };
    final poked = poke.value > 0 && poke.value < 1;
    final open = poked && poke.value < 0.3
        ? 0.1
        : max(0.1, min(1.0, (time - 0.72).abs() * 32));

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
    if (poked) {
      // Squashed against the floor, then wobbling back.
      final squash = sin(poke.value * pi * 4) * pow(1 - poke.value, 2);
      canvas.translate(0, 256);
      canvas.scale(1 + 0.09 * squash, 1 - 0.11 * squash);
      canvas.translate(0, -256);
    }
    style.behind?.call(canvas, this);
    _windpipe(canvas);
    style.atop?.call(canvas, this);
    // Both lobes swell from the top, where they hang from the windpipe.
    canvas.translate(0, style.top);
    canvas.scale(1 + 0.044 * air, 1 + 0.031 * air);
    canvas.translate(0, -style.top);
    final near = sy > 0 ? _lefts : _rights;
    _lobe(canvas, -near, open);
    _lobe(canvas, near, open);
    style.front?.call(canvas, this);
    if (!style.twins && cy > 0.56) {
      // Fades as it turns away, because it has no skin of its own to sit on.
      final seen = ((cy - 0.56) / 0.14).clamp(0.0, 1.0);
      canvas.translate(sy * 50, style.top + style.tall(_rights) * 0.6);
      canvas.scale(cy, 1);
      if (seen < 1) {
        canvas.saveLayer(
          const Rect.fromLTRB(-20, -15, 20, 25),
          Paint()..color = Colors.white.withValues(alpha: seen),
        );
      }
      _mouth(canvas, style.mouth);
      if (seen < 1) canvas.restore();
    }
    canvas.restore();
  }

  void _lobe(Canvas canvas, int side, double open) {
    final top = style.top, tall = style.tall(side);
    canvas.save();
    canvas.drawVertices(body.skin[side]!, BlendMode.src, Paint());
    canvas.clipPath(body.outline[side]!);

    void onSkin(double x, double y, VoidCallback draw) =>
        _onSkin(canvas, side, x, y, draw);
    style.skin?.call(canvas, this, side);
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
        final s = style.slice(t, side);
        onSkin(s.x.abs() + s.r * across, top + tall * t, () {
          _soot(canvas, r, harm);
        });
      }
    }
    if (style.twins) {
      // Each half has a whole face of its own.
      onSkin(69, top + tall * 0.556, () {
        for (final eye in [_lefts, _rights]) {
          canvas.save();
          canvas.translate(eye * 22, -4);
          if (_joy) {
            canvas.save();
            canvas.translate(eye * 11, 14);
            _cheek(canvas, 0.5);
            canvas.restore();
          }
          final wink = mood == Mood.happy && side == _rights && eye == _rights;
          _eye(canvas, eye, open, wink: wink);
          canvas.restore();
        }
        canvas.translate(0, 7);
        _mouth(canvas, style.mouth);
      });
    } else {
      onSkin(side == _lefts ? 77 : 45, top + tall * 0.19, () {
        canvas.rotate(side == _lefts ? 0.54 : 0.22);
        _dot(canvas, 0, 0, 6, 14, Colors.white60);
        _dot(canvas, 1, 21, 3, 3, Colors.white54);
      });
      final eyes = top + tall * 0.53;
      onSkin(style.eyeAt, eyes, () => _eye(canvas, side, open));
      if (_joy) onSkin(style.cheekAt, eyes + 21, () => _cheek(canvas));
    }
    canvas.restore();
  }

  /// Draws at [x] from the middle and [y] down, turned along with the skin.
  void _onSkin(Canvas canvas, int side, double x, double y, VoidCallback draw) {
    final t = (y - style.top) / style.tall(side);
    final s = style.slice(t.clamp(0.01, 0.99), side);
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

  void _windpipe(Canvas canvas) {
    final (dark, light) = style.pipe;
    final high = style.pipeTop, r = style.pipeHalf;
    final end = style.top + (style.twins ? 15 : 27);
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
    ).createShader(Rect.fromLTRB(-r, 0, r, end));
    for (var i = ((end - high) / 15).round(); i >= 0; i--) {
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

  @override
  bool shouldRepaint(_LungPainter old) =>
      old.body != body || old.mood != mood || old.lungful != lungful;
}
