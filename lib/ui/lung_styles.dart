part of 'lung_character.dart';

typedef _Tones = (Color light, Color mid, Color low, Color edge);
typedef _Extra = void Function(Canvas canvas, _LungPainter lung);

/// What makes one [CharacterLook] different from another: its shape, its colours and
/// what it wears. Health and mood are drawn the same way on all of them.
class _Style {
  const _Style({
    this.top = 59,
    this.bottom = 248,
    this.wide = 65,
    this.round = 0.78,
    this.upper = 0.67,
    this.lower = 0.58,
    this.near = 50,
    this.spread = 29,
    this.flat = 0.81,
    this.twins = false,
    required this.left,
    _Tones? right,
    this.foot,
    this.rim,
    this.glint = 11,
    this.gloss = 0.36,
    this.ink = const Color(0xff462432),
    this.iris = const Color(0xff834255),
    this.grin,
    this.blush = const Color(0xfff33b68),
    this.eye = 14,
    this.eyeAt = 43,
    this.cheekAt = 72,
    this.mouth = 13,
    this.pipe = const (Color(0xffe99583), Color(0xffffdcc1)),
    this.pipeTop = 20,
    this.pipeHalf = 17,
    this.behind,
    this.atop,
    this.front,
    this.skin,
  }) : right = right ?? left;

  final double top, bottom;

  /// Half the width of a slice, how full its curve is, and how that changes
  /// from the top to the bottom.
  final double wide, round, upper, lower;

  /// How far the middle of a slice is from the windpipe.
  final double near, spread;

  /// Thickness compared with width.
  final double flat;

  /// Two characters side by side, each with a face.
  final bool twins;
  final _Tones left, right;

  /// Mixed in towards the bottom.
  final Color? foot;

  /// Light along the edge, when it is not the skin's own.
  final Color? rim;
  final int glint;
  final double gloss;

  final Color ink, iris, blush;

  /// The open mouth, when it is not in [ink].
  final Color? grin;
  final double eye, eyeAt, cheekAt, mouth;
  final (Color dark, Color light) pipe;
  final double pipeTop, pipeHalf;

  /// Drawn behind everything, on top of the windpipe, and over both lobes.
  final _Extra? behind, atop, front;

  /// Drawn on one lobe, under the soot.
  final void Function(Canvas canvas, _LungPainter lung, int side)? skin;

  double tall(int side) => bottom - top - (twins && side == _rights ? 12 : 0);

  /// One lobe is a stack of elliptical slices: [x] is the middle of a slice,
  /// [r] half its width and [depth] half its thickness, [t] of the way down.
  /// The inner wall curves in towards the windpipe, the outer one broadens
  /// below.
  ({double x, double r, double depth}) slice(double t, int side) {
    final z = (2 * t - 1).abs();
    final r =
        wide *
        pow(sqrt(max(0.0, 1 - z * z)), round) *
        (upper + lower * t) *
        (twins && side == _rights ? 0.94 : 1);
    return (x: max(near + spread * t, r + 1.0) * side, r: r, depth: r * flat);
  }
}

const _styles = <CharacterLook, _Style>{
  CharacterLook.fefu: _Style(
    left: (
      Color(0xffffd4cb),
      Color(0xffff8597),
      Color(0xffec537c),
      Color(0xffac315d),
    ),
  ),
  CharacterLook.sprout: _Style(
    top: 64,
    wide: 67,
    round: 0.86,
    upper: 0.53,
    lower: 0.78,
    near: 38,
    spread: 52,
    flat: 0.64,
    left: (
      Color(0xffcbffad),
      Color(0xff52d4a1),
      Color(0xff158d81),
      Color(0xff075956),
    ),
    ink: Color(0xff113f39),
    iris: Color(0xff2f7a63),
    blush: Color(0xffff8f78),
    eye: 11,
    eyeAt: 46,
    cheekAt: 69,
    pipe: (Color(0xff43a780), Color(0xffc7f59d)),
    pipeTop: 49,
    pipeHalf: 12,
    atop: _leaves,
    skin: _leafVeins,
  ),
  CharacterLook.duo: _Style(
    top: 94,
    bottom: 245,
    wide: 64,
    round: 0.77,
    upper: 0.89,
    lower: 0.18,
    near: 67,
    spread: 6,
    twins: true,
    left: (
      Color(0xffffeb97),
      Color(0xffffad4a),
      Color(0xffef732c),
      Color(0xffa73723),
    ),
    right: (
      Color(0xffffc4ae),
      Color(0xffff7865),
      Color(0xffed5051),
      Color(0xffb1243c),
    ),
    gloss: 0.18,
    eye: 7,
    mouth: 8,
    pipeTop: 48,
    skin: _flowerAndFreckles,
  ),
  CharacterLook.nova: _Style(
    top: 48,
    wide: 64,
    round: 0.66,
    upper: 0.57,
    lower: 0.78,
    near: 45,
    spread: 39,
    left: (
      Color(0xff9bf9ff),
      Color(0xff8875f3),
      Color(0xff4645bb),
      Color(0xff261d75),
    ),
    foot: Color(0xff4c309c),
    rim: Color(0xff87edff),
    glint: 18,
    ink: Color(0xfffff5fc),
    iris: Color(0xff37276e),
    grin: Color(0xff2b1d63),
    blush: Color(0xffffa6ea),
    eye: 12,
    eyeAt: 48,
    mouth: 11,
    pipe: (Color(0xff7977d6), Color(0xffcbf2ff)),
    atop: _orbitingStars,
    skin: _starsOnSkin,
  ),
  CharacterLook.frost: _Style(
    top: 60,
    wide: 66,
    round: 0.72,
    upper: 0.62,
    lower: 0.62,
    near: 48,
    spread: 32,
    left: (
      Color(0xfff0fcff),
      Color(0xffa4dcf7),
      Color(0xff5aa6de),
      Color(0xff2b62a6),
    ),
    rim: Color(0xffffffff),
    glint: 20,
    gloss: 0.5,
    ink: Color(0xff17335c),
    iris: Color(0xff4a83bd),
    blush: Color(0xffff8fb0),
    eye: 13,
    eyeAt: 45,
    pipe: (Color(0xff7fb9e3), Color(0xffeefaff)),
    front: _scarf,
    skin: _snow,
  ),
  CharacterLook.bumble: _Style(
    top: 62,
    bottom: 246,
    wide: 67,
    round: 0.7,
    upper: 0.76,
    lower: 0.4,
    near: 54,
    spread: 22,
    left: (
      Color(0xfffff3a8),
      Color(0xffffd04a),
      Color(0xfff3a01f),
      Color(0xffa85a10),
    ),
    ink: Color(0xff3d2410),
    iris: Color(0xff8a5520),
    blush: Color(0xffff7a4d),
    pipe: (Color(0xffc98a35), Color(0xffffe7a6)),
    pipeTop: 34,
    pipeHalf: 15,
    behind: _wings,
    atop: _feelers,
    skin: _stripes,
  ),
};

/// Greys with the lung, so that nothing it wears hides how it is doing.
Color _worn(Color c, double harm) =>
    Color.lerp(c, const Color(0xff7d757c), harm * harm * 0.7)!;

void _leaves(Canvas canvas, _LungPainter lung) {
  final sway = sin(lung.breath.value * pi * 2) * 0.06;
  final harm = lung.body.harm;
  for (final side in [_lefts, _rights]) {
    canvas.save();
    canvas.translate(0, 44);
    // Droops as its health falls.
    canvas.rotate(side * (sway + harm * 0.7));
    canvas.scale(side * lung.body.cy, 0.93);
    _leaf(canvas, side, harm);
    canvas.restore();
  }
}

void _leaf(Canvas canvas, int side, double harm) {
  final leaf = Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(
      -1,
      -32,
      side == _rights ? 43 : 32,
      side == _rights ? -32 : -24,
    )
    ..quadraticBezierTo(39, 1, 0, 0);
  canvas.drawPath(
    leaf,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [
          _worn(const Color(0xff0c9368), harm),
          _worn(const Color(0xff97de53), harm),
        ],
      ).createShader(const Rect.fromLTRB(0, -30, 37, 0)),
  );
  _line(
    canvas,
    Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(9, -14, 26, -18),
    2,
    _worn(const Color(0xffb7ea89), harm),
  );
}

/// Short branches along the lobe, as in the leaf of a plant: from [a] across
/// and [b] down, to [d] across and [e] down.
const _veins = [
  (-0.95, 0.25, 0.39, 0.44, 5.0),
  (-0.35, 0.335, -0.18, 0.17, 3.0),
  (-0.24, 0.22, 0.11, 0.13, 2.0),
  (0.02, 0.388, 0.55, 0.27, 3.0),
  (0.35, 0.31, 0.36, 0.2, 1.9),
  (0.39, 0.44, 0.62, 0.76, 4.0),
  (0.50, 0.58, 0.85, 0.5, 2.6),
  (0.62, 0.76, 0.44, 0.88, 2.7),
  (0.62, 0.76, 0.84, 0.83, 2.4),
  (0.55, 0.67, 0.03, 0.81, 3.4),
  (0.24, 0.76, 0.04, 0.68, 1.8),
  (0.03, 0.81, -0.08, 0.91, 2.0),
  (0.03, 0.81, -0.42, 0.83, 2.0),
];

void _branches(Canvas canvas, _LungPainter lung, int side, Color tone) {
  final style = lung.style, body = lung.body;
  for (final (a, b, d, e, width) in _veins) {
    final path = Path();
    var started = false;
    for (var i = 0; i <= 16; i++) {
      final k = i / 16, t = b + (e - b) * k;
      final s = style.slice(t, side);
      final u = (a + (d - a) * k + 0.04 * sin(k * pi)) * side;
      final v = sqrt(max(0, 1 - u * u));
      // Round the back.
      if (body.cy * v - body.sy * u * s.depth / s.r < 0) {
        started = false;
        continue;
      }
      final x = body.cy * (s.x + s.r * u) + body.sy * s.depth * v;
      final y = style.top + style.tall(side) * t;
      started ? path.lineTo(x, y) : path.moveTo(x, y);
      started = true;
    }
    _line(canvas, path, width, tone);
  }
}

void _leafVeins(Canvas canvas, _LungPainter lung, int side) => _branches(
  canvas,
  lung,
  side,
  _worn(const Color(0xffdaffa8), lung.body.harm).withValues(alpha: 0.5),
);

void _flowerAndFreckles(Canvas canvas, _LungPainter lung, int side) =>
    lung._onSkin(canvas, side, 77, lung.style.top + 25, () {
      _flowerOrFreckles(canvas, side, lung.breath.value, lung.body.harm);
    });

void _flowerOrFreckles(Canvas canvas, int side, double time, double harm) {
  if (side == _rights) {
    canvas.rotate(sin(time * pi * 2) * 0.12);
    for (var i = 0; i < 5; i++) {
      final petal = _worn(const Color(0xfffff9dd), harm);
      _dot(canvas, 0, -11, 7, 9, petal);
      canvas.rotate(2 * pi / 5);
    }
    final heart = _worn(const Color(0xffffbd47), harm);
    _dot(canvas, 0, 0, 7, 7, heart);
  } else {
    for (var i = -1; i <= 1; i++) {
      final y = sin((i + 1) * 1.5) * 4;
      const pale = Color(0x99fffbd2);
      _dot(canvas, i * 10, y, 3, 3, pale);
    }
  }
}

/// A star with four points.
void _shine(Canvas canvas, double x, double y, double r, Color color) {
  final path = Path()..moveTo(x, y - r);
  for (var i = 0; i < 4; i++) {
    final a = (i - 1) * pi / 2, b = i * pi / 2;
    path.quadraticBezierTo(
      x + (cos(a) + cos(b)) * r * 0.12,
      y + (sin(a) + sin(b)) * r * 0.12,
      x + r * cos(b),
      y + r * sin(b),
    );
  }
  canvas.drawPath(path, Paint()..color = color);
}

const _orbit = [
  (38.0, 33.0, 10.0, 0.0),
  (-44.0, 25.0, 6.5, 2.1),
  (58.0, 14.0, 4.5, 4.2),
];

void _orbitingStars(Canvas canvas, _LungPainter lung) {
  final time = lung.breath.value * pi * 2, harm = lung.body.harm;
  for (final (x, y, r, phase) in _orbit) {
    final size = r * (0.85 + 0.15 * cos(time + phase)) * (1 - harm * 0.5);
    final gold = _worn(const Color(0xffffc247), harm);
    _shine(canvas, x, y + sin(time + phase) * 3, size, gold);
  }
}

void _starsOnSkin(Canvas canvas, _LungPainter lung, int side) {
  final time = lung.breath.value * pi * 2;
  final bright = 1 - lung.body.harm * 0.8;
  _branches(
    canvas,
    lung,
    side,
    const Color(0xffa8f8ff).withValues(alpha: 0.45 * bright),
  );
  final random = Random(side + 4);
  for (var i = 0; i < 27; i++) {
    final x = 35 + random.nextDouble() * 73;
    final y = lung.style.top + 25 + random.nextDouble() * 151;
    final glow = (0.65 + 0.35 * cos(time * (1 + i % 3) + i)) * bright;
    lung._onSkin(canvas, side, x, y, () {
      _skinStar(canvas, i, glow);
    });
  }
}

void _skinStar(Canvas canvas, int i, double glow) {
  if (i % 7 == 0) {
    const pale = Color(0xffffefad);
    _shine(canvas, 0, 0, 5.4, pale.withValues(alpha: glow));
  } else {
    final speck = Colors.white.withValues(alpha: 0.7 * glow);
    _dot(canvas, 0, 0, 1.2, 1.2, speck);
  }
}

/// Snow on its shoulders, and a few flakes.
void _snow(Canvas canvas, _LungPainter lung, int side) {
  final style = lung.style, harm = lung.body.harm;
  final snow = _worn(Colors.white, harm);
  final middle = style.slice(0.12, side).x * lung.body.cy;
  final edge = style.top + style.tall(side) * 0.125;
  final cap = Path()..moveTo(middle - 90, style.top - 12);
  cap.lineTo(middle - 90, edge);
  for (var x = -90.0; x < 90; x += 22) {
    final drip = (x ~/ 22).isEven ? 15.0 : 7.0;
    cap.quadraticBezierTo(middle + x + 11, edge + drip, middle + x + 22, edge);
  }
  cap
    ..lineTo(middle + 92, style.top - 12)
    ..close();
  canvas.drawPath(cap, Paint()..color = snow.withValues(alpha: 0.94));
  for (final (x, t, r) in _flakes) {
    lung._onSkin(canvas, side, x, style.top + style.tall(side) * t, () {
      _flake(canvas, r, snow.withValues(alpha: 0.8));
    });
  }
}

const _flakes = [(101.0, 0.34, 7.0), (98.0, 0.79, 9.0), (52.0, 0.86, 6.0)];

void _flake(Canvas canvas, double r, Color color) {
  for (var i = 0; i < 3; i++) {
    final arm = Offset(cos(i * pi / 3), sin(i * pi / 3)) * r;
    final line = Path()
      ..moveTo(-arm.dx, -arm.dy)
      ..lineTo(arm.dx, arm.dy);
    _line(canvas, line, 2, color);
  }
}

void _scarf(Canvas canvas, _LungPainter lung) {
  final harm = lung.body.harm;
  final red = _worn(const Color(0xffe8505b), harm);
  final deep = _worn(const Color(0xffb93345), harm);
  final pale = _worn(const Color(0xffffd9c9), harm);
  final y = lung.style.top - 4;
  final sway = sin(lung.breath.value * pi * 2) * 0.09;
  canvas.save();
  canvas.translate(13 * lung.body.cy, y + 4);
  canvas.rotate(-0.16 + sway);
  _scarfEnd(canvas, harm);
  canvas.restore();
  canvas.drawRRect(
    RRect.fromLTRBR(-27, y - 9, 27, y + 10, const Radius.circular(10)),
    Paint()
      ..shader = LinearGradient(
        colors: [deep, red, red, deep],
        stops: const [0, 0.3, 0.6, 1],
      ).createShader(Rect.fromLTRB(-27, y, 27, y + 1)),
  );
  for (final x in [-15.0, 1.0, 17.0]) {
    final knit = Path()
      ..moveTo(x, y - 7)
      ..quadraticBezierTo(x - 5, y, x, y + 8);
    _line(canvas, knit, 2, pale.withValues(alpha: 0.55));
  }
}

void _scarfEnd(Canvas canvas, double harm) {
  final deep = _worn(const Color(0xffb93345), harm);
  final pale = _worn(const Color(0xffffd9c9), harm);
  final tail = RRect.fromLTRBR(-9, 0, 9, 42, const Radius.circular(5));
  canvas.drawRRect(tail, Paint()..color = deep);
  canvas.drawRect(
    const Rect.fromLTRB(-9, 28, 9, 33),
    Paint()..color = pale.withValues(alpha: 0.9),
  );
}

void _wings(Canvas canvas, _LungPainter lung) {
  final harm = lung.body.harm;
  final flap = sin(lung.breath.value * pi * 2 * 6) * 0.1 * (1 - harm);
  for (final side in [_lefts, _rights]) {
    for (final (length, wide, angle) in _wingShapes) {
      canvas.save();
      canvas.translate(side * lung.body.cy * 62, 112);
      canvas.rotate(side * (angle + flap + harm * 0.5));
      _wing(canvas, side, length, wide, harm);
      canvas.restore();
    }
  }
}

const _wingShapes = [(74.0, 25.0, -0.72), (54.0, 19.0, -0.12)];

void _wing(Canvas canvas, int side, double length, double wide, double harm) {
  final wing = Rect.fromCenter(
    center: Offset(side * length * 0.62, 0),
    width: length * 1.2,
    height: wide * 2,
  );
  canvas.drawOval(
    wing,
    Paint()
      ..color = _worn(const Color(0xffe4f6ff), harm).withValues(alpha: 0.8),
  );
  canvas.drawOval(
    wing,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = _worn(const Color(0xff8fbfd8), harm).withValues(alpha: 0.7),
  );
}

void _feelers(Canvas canvas, _LungPainter lung) {
  final sway = sin(lung.breath.value * pi * 2) * 2.5;
  for (final side in [_lefts, _rights]) {
    final tip = Offset(side * (25 + sway) * lung.body.cy, 9 + sway * 0.4);
    final path = Path()
      ..moveTo(side * 6, 30)
      ..quadraticBezierTo(side * 8, 12, tip.dx, tip.dy);
    _line(canvas, path, 3.4, lung.style.ink);
    _dot(canvas, tip.dx, tip.dy, 5, 5, lung.style.ink);
  }
}

/// Light enough for soot to show on them.
void _stripes(Canvas canvas, _LungPainter lung, int side) {
  final style = lung.style, body = lung.body;
  final color = _worn(const Color(0xffa3560f), body.harm);
  for (final t in const [0.75, 0.92]) {
    final s = style.slice(t, side);
    final x = s.x * body.cy, y = style.top + style.tall(side) * t;
    final band = Path()
      ..moveTo(x - 95, y - 7)
      ..quadraticBezierTo(x, y + 9, x + 95, y - 7);
    canvas.drawPath(
      band,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..color = color.withValues(alpha: 0.6),
    );
  }
}
