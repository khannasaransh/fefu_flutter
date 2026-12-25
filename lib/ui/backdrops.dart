part of 'open_sky.dart';

/// Clean air by day, top and bottom, then by night. Dirty air looks the same
/// everywhere, so the sky always says the same thing about the air.
const _skies = {
  Backdrop.sky: (0xff8fd3f4, 0xffe9f8fd, 0xff0b2433, 0xff1d4351),
  Backdrop.meadow: (0xff93d6f2, 0xfff1fae9, 0xff0b2433, 0xff1f4a4c),
  Backdrop.mountains: (0xff9fc6f3, 0xfffdeee6, 0xff0d1c3a, 0xff304a68),
  Backdrop.coast: (0xff8fdcf0, 0xffffeed6, 0xff0a2338, 0xff28506a),
  Backdrop.city: (0xffb3cdf8, 0xffffe6dc, 0xff12183a, 0xff3f3a66),
  Backdrop.aurora: (0xffc6c9fb, 0xffe9fbf3, 0xff0a1230, 0xff17404a),
};

/// The land under the sky, drawn from far to near. All of it stays light by
/// day and dark by night, because words stand in front of it.
class _Land extends CustomPainter {
  _Land(
    this.backdrop,
    this.flow,
    this.lift, {
    required this.dirt,
    required this.night,
    required this.haze,
    required this.hasSun,
  }) : super(repaint: Listenable.merge([flow, lift]));
  final Backdrop backdrop;
  final Animation<double> flow;
  final ValueListenable<double>? lift;
  final double dirt;
  final bool night;
  final Color haze;
  final bool hasSun;

  late Canvas _canvas;
  late double _w, _h;

  /// Things are drawn in the app's own units, a little larger on big screens.
  late double _unit;

  double get _turn => flow.value * pi * 2;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _canvas = canvas;
    _w = size.width;
    _h = size.height;
    _unit = (min(_w, _h) / 390).clamp(0.2, 1.5);
    if (night) _stars();
    switch (backdrop) {
      case Backdrop.sky:
        break;
      case Backdrop.meadow:
        _meadow();
      case Backdrop.mountains:
        _mountains();
      case Backdrop.coast:
        _coast();
      case Backdrop.city:
        _city();
      case Backdrop.aurora:
        _aurora();
    }
    canvas.restore();
  }

  /// Dirty air hides far things first. [far] goes from 0 to 1.
  Color _through(int day, int dark, double far) =>
      Color.lerp(Color(night ? dark : day), haze, dirt * (0.42 + 0.5 * far))!;

  /// Draws something at a distance, which moves up as a sheet covers it.
  void _at(double far, VoidCallback draw) {
    final up = (lift?.value ?? 0) * _h * 0.22 * (1 - far * 0.8);
    _canvas.save();
    _canvas.translate(0, -up);
    draw();
    _canvas.restore();
  }

  void _fill(Path path, Color color) =>
      _canvas.drawPath(path, Paint()..color = color);

  /// Ground whose edge is at [edge] for every x. It reaches far enough down to
  /// move up without a gap.
  Path _ground(double Function(double x) edge) {
    final path = Path()..moveTo(-4, _h * 1.3);
    for (var x = -4.0; x <= _w + 8; x += 6) {
      path.lineTo(x, edge(x));
    }
    return path
      ..lineTo(_w + 8, _h * 1.3)
      ..close();
  }

  /// Rolling hills with their edge around [y] of the way down.
  double Function(double x) _hills(double y, double height, double seed) =>
      (x) {
        final at = x / _unit;
        return _h * y -
            _unit *
                height *
                (0.62 * sin(at / 88 + seed) + 0.38 * sin(at / 41 + seed * 2.3));
      };

  void _stars() {
    final random = Random(11);
    final paint = Paint();
    for (var i = 0; i < 70; i++) {
      final spot = Offset(
        random.nextDouble() * _w,
        random.nextDouble() * _h * 0.55,
      );
      // Whole laps here too.
      final glow = 0.5 + 0.5 * sin(_turn * (6 + i % 7) + i);
      _dot(
        spot,
        (0.6 + random.nextDouble() * 0.9) * _unit,
        paint
          ..color = Colors.white.withValues(
            alpha: (0.2 + 0.45 * glow) * (1 - dirt * 0.9),
          ),
      );
    }
  }

  void _dot(Offset at, double r, Paint paint) =>
      _canvas.drawCircle(at, r, paint);

  /// The sun by day, the moon by night. Both grow dull in dirty air.
  void _sun(double x, double y, double r) {
    if (!hasSun) return;
    final at = Offset(_w * x, _h * y), size = r * _unit;
    final color = night
        ? Color.lerp(const Color(0xfff3f1dc), const Color(0xffa98a5a), dirt)!
        : Color.lerp(const Color(0xffffe08a), const Color(0xffd98a4a), dirt)!;
    final glow = size * (3 + 0.25 * sin(_turn * 6));
    _canvas.drawCircle(
      at,
      glow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: 0.5 * (1 - dirt * 0.4)),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: at, radius: glow)),
    );
    _dot(at, size, Paint()..color = color);
  }

  /// One shape, so that the see-through puffs do not add up.
  static final _cloud =
      const [
        (-0.75, -0.35, 0.62),
        (0.15, -0.65, 0.85),
        (1.0, -0.25, 0.55),
      ].fold(
        Path()..addRRect(
          RRect.fromLTRBR(-1.7, -0.45, 1.8, 0.45, const Radius.circular(0.45)),
        ),
        (cloud, puff) => Path.combine(
          PathOperation.union,
          cloud,
          Path()..addOval(
            Rect.fromCircle(center: Offset(puff.$1, puff.$2), radius: puff.$3),
          ),
        ),
      );

  void _clouds(List<(double x, double y, double size)> clouds) {
    final color = (night ? const Color(0xff9fb6c8) : Colors.white).withValues(
      alpha: (night ? 0.1 : 0.72) * (1 - dirt * 0.7),
    );
    for (final (x, y, size) in clouds) {
      final s = size * _unit, room = _w + s * 5;
      final left = (x * room + flow.value * room) % room - s * 2.5;
      _canvas.save();
      _canvas.translate(left, _h * y);
      _canvas.scale(s);
      _fill(_cloud, color);
      _canvas.restore();
    }
  }

  void _meadow() {
    _sun(0.13, 0.36, 24);
    _at(1, () => _clouds(const [(0.2, 0.3, 17), (0.72, 0.42, 22)]));
    _at(
      0.8,
      () => _fill(
        _ground(_hills(0.585, 20, 0.6)),
        _through(0xffc9e8d2, 0xff1d4748, 0.8),
      ),
    );
    _at(
      0.45,
      () => _fill(
        _ground(_hills(0.65, 17, 3.1)),
        _through(0xffaedfb9, 0xff183c3c, 0.45),
      ),
    );
    _at(0, () {
      final near = _hills(0.745, 13, 5.2);
      _fill(_ground(near), _through(0xff98d3a6, 0xff122f2f, 0.1));
      _flowers(near);
    });
  }

  void _flowers(double Function(double x) ground) {
    final random = Random(8);
    const petals = [0xffffffff, 0xffffd1dc, 0xfffff0a8, 0xffd9ccff];
    for (var i = 0; i < (_w / _unit / 24).ceil(); i++) {
      final x = (i + random.nextDouble()) * 24 * _unit;
      final tall = (9 + random.nextDouble() * 8) * _unit;
      final bend = sin(_turn * 9 + i * 0.9) * 2.4 * _unit;
      final foot = ground(x) + 5 * _unit;
      final head = Offset(x + bend, foot - tall);
      _canvas.drawPath(
        Path()
          ..moveTo(x, foot)
          ..quadraticBezierTo(x, foot - tall * 0.6, head.dx, head.dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * _unit
          ..color = _through(0xff62ad78, 0xff2f6a58, 0.1),
      );
      final petal = petals[random.nextInt(petals.length)];
      final paint = Paint()
        ..color = _through(
          petal,
          petal,
          0.2,
        ).withValues(alpha: night ? 0.6 : 1);
      for (var p = 0; p < 5; p++) {
        final angle = p * pi * 2 / 5;
        _dot(
          head + Offset(cos(angle), sin(angle)) * 2.3 * _unit,
          1.9 * _unit,
          paint,
        );
      }
      _dot(head, 1.6 * _unit, Paint()..color = const Color(0xffffc247));
    }
  }

  void _mountains() {
    _sun(0.7, 0.26, 20);
    _at(
      0.95,
      () => _peaks(
        0.6,
        const [(0.06, 0.29, 0.36), (0.48, 0.17, 0.3), (0.95, 0.33, 0.44)],
        _through(0xffc3d2ec, 0xff2c4463, 0.95),
        snow: true,
      ),
    );
    _at(1, () => _clouds(const [(0.55, 0.5, 15), (0.08, 0.44, 13)]));
    _at(
      0.6,
      () => _peaks(0.66, const [
        (0.24, 0.15, 0.32),
        (0.62, 0.09, 0.3),
        (0.98, 0.17, 0.28),
      ], _through(0xffb0c6e2, 0xff213752, 0.6)),
    );
    _birds();
    _at(0.1, () {
      final near = _hills(0.72, 14, 1.4);
      _fill(_ground(near), _through(0xffa5cdc3, 0xff152c35, 0.15));
      _pines(near, _through(0xff83b9ab, 0xff1f4247, 0.15));
    });
  }

  /// Each peak has its place, its height and half its width.
  void _peaks(
    double foot,
    List<(double x, double tall, double wide)> peaks,
    Color color, {
    bool snow = false,
  }) {
    // Not so wide that they turn into hills.
    final span = min(_w, _h * 0.75);
    final count = (_w / span).ceil();
    for (var i = 0; i < count; i++) {
      for (final (x, tall, wide) in peaks) {
        final top = Offset((x + i) * span, _h * (foot - tall));
        final half = wide * span, low = _h * foot + 1;
        _fill(
          Path()
            ..moveTo(top.dx - half, low)
            ..lineTo(top.dx - half * 0.42, top.dy + (low - top.dy) * 0.5)
            ..lineTo(top.dx, top.dy)
            ..lineTo(top.dx + half * 0.38, top.dy + (low - top.dy) * 0.42)
            ..lineTo(top.dx + half, low)
            ..close(),
          color,
        );
        if (!snow) continue;
        final cap = (low - top.dy) * 0.26;
        Offset side(double way, double down) =>
            top + Offset(way * half * 0.84 * down * 0.26, cap * down);
        _fill(
          Path()..addPolygon([
            top,
            side(1, 1.05),
            side(0.45, 0.75),
            side(0.1, 1.15),
            side(-0.4, 0.72),
            side(-1, 1),
          ], true),
          Color.lerp(
            night ? const Color(0xff8ea6c4) : Colors.white,
            color,
            dirt * 0.8,
          )!,
        );
      }
    }
    _canvas.drawRect(
      Rect.fromLTRB(0, _h * foot, _w, _h * 1.3),
      Paint()..color = color,
    );
  }

  void _pines(double Function(double x) ground, Color color) {
    final random = Random(5);
    for (
      var x = -6.0;
      x < _w + 10;
      x += (13 + random.nextDouble() * 17) * _unit
    ) {
      final tall = (15 + random.nextDouble() * 16) * _unit;
      final foot = ground(x) + 3;
      final tree = Path();
      for (var tier = 0; tier < 3; tier++) {
        final top = foot - tall * (1 - tier * 0.26);
        final half = tall * (0.15 + tier * 0.07);
        tree
          ..moveTo(x, top)
          ..lineTo(x + half, top + tall * 0.46)
          ..lineTo(x - half, top + tall * 0.46)
          ..close();
      }
      _fill(tree, color);
    }
  }

  void _birds() {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6 * _unit
      ..color = _through(0xff5c7796, 0xff9db4cc, 0.8);
    for (final (behind, y) in const [
      (0.0, 0.34),
      (22.0, 0.352),
      (40.0, 0.335),
    ]) {
      final x = flow.value * (_w + 160) - 60 - behind * _unit;
      final wing = 6.5 * _unit, flap = sin(_turn * 50 + behind) * 3 * _unit;
      _canvas.drawPath(
        Path()
          ..moveTo(x - wing, _h * y - 2 * _unit - flap)
          ..quadraticBezierTo(x - wing * 0.4, _h * y - 3 * _unit, x, _h * y)
          ..quadraticBezierTo(
            x + wing * 0.4,
            _h * y - 3 * _unit,
            x + wing,
            _h * y - 2 * _unit - flap,
          ),
        paint,
      );
    }
  }

  void _coast() {
    const shore = 0.6;
    _at(1, () => _clouds(const [(0.75, 0.36, 18), (0.3, 0.29, 14)]));
    _at(1, () => _sun(0.13, 0.33, 24));
    final sea = [
      (shore, 1.6, 120.0, 2, _through(0xffb5e4ef, 0xff1c4a60, 0.85)),
      (shore + 0.055, 2.6, 70.0, -3, _through(0xffa3dcec, 0xff184257, 0.6)),
      (shore + 0.115, 3.6, 52.0, 4, _through(0xff93d2e6, 0xff143a4e, 0.35)),
    ];
    for (final (i, (y, tall, long, laps, color)) in sea.indexed) {
      _at(0.85 - i * 0.3, () {
        // The far sea is flat.
        _fill(
          _ground(
            (x) =>
                _h * y +
                sin(x / _unit / long * 2 + _turn * laps * 3) * tall * _unit,
          ),
          color,
        );
        if (i == 1) _boat(y + 0.004);
      });
    }
    _at(0, () {
      double edge(double x) =>
          _h * 0.79 +
          sin(x / _unit / 95 + 1) * 7 * _unit +
          sin(_turn * 8) * 3 * _unit;
      // The last of the wave, then the sand.
      _fill(
        _ground((x) => edge(x) - 5 * _unit),
        Colors.white.withValues(alpha: night ? 0.18 : 0.75),
      );
      _fill(_ground(edge), _through(0xfff6e6c6, 0xff33372f, 0));
    });
  }

  void _boat(double y) {
    _canvas.save();
    _canvas.translate(_w * 0.87, _h * y + sin(_turn * 10) * 1.5 * _unit);
    _canvas.rotate(sin(_turn * 10 + 1) * 0.05);
    _canvas.scale(_unit);
    final sail = _through(0xffffffff, 0xffc9d6df, 0.6);
    _fill(
      Path()
        ..moveTo(1, -30)
        ..quadraticBezierTo(17, -16, 15, -5)
        ..lineTo(1, -5)
        ..close(),
      sail,
    );
    _fill(
      Path()
        ..moveTo(-2, -25)
        ..quadraticBezierTo(-11, -14, -11, -5)
        ..lineTo(-2, -5)
        ..close(),
      _through(0xffff9c8a, 0xffb0655a, 0.6),
    );
    _fill(
      Path()
        ..moveTo(-16, -3)
        ..lineTo(19, -3)
        ..lineTo(13, 5)
        ..lineTo(-11, 5)
        ..close(),
      _through(0xff7a6a78, 0xff8c97a4, 0.6),
    );
    _canvas.restore();
  }

  void _city() {
    _sun(0.13, 0.31, 20);
    _at(1, () => _clouds(const [(0.3, 0.36, 15), (0.78, 0.31, 19)]));
    _at(
      0.9,
      () => _blocks(0.34, 0.16, 3, _through(0xffd3d4ee, 0xff2c3155, 0.9)),
    );
    _at(
      0.55,
      () => _blocks(
        0.45,
        0.14,
        9,
        _through(0xffc2c4e6, 0xff222746, 0.55),
        windows: true,
      ),
    );
    _at(
      0.1,
      () => _blocks(0.655, 0.05, 21, _through(0xffb3b8df, 0xff191d38, 0.15)),
    );
  }

  /// A row of buildings whose roofs are between [high] and [range] lower.
  void _blocks(
    double high,
    double range,
    int seed,
    Color color, {
    bool windows = false,
  }) {
    final random = Random(seed);
    final paint = Paint()..color = color;
    final lit = night ? const Color(0xffffd98a) : Colors.white;
    var x = -8.0 * _unit, n = 0;
    while (x < _w) {
      final wide = (24 + random.nextDouble() * 24) * _unit;
      final roof = _h * (high + random.nextDouble() * range);
      _canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          x,
          roof,
          x + wide,
          _h * 1.3,
          topLeft: Radius.circular(3 * _unit),
          topRight: Radius.circular(3 * _unit),
        ),
        paint,
      );
      if (random.nextInt(4) == 0) {
        final mast = Rect.fromLTWH(
          x + wide * 0.5 - _unit * 0.8,
          roof - 15 * _unit,
          1.6 * _unit,
          16 * _unit,
        );
        _canvas.drawRect(mast, paint);
      }
      if (windows) {
        for (var row = 0; row < 16; row++) {
          for (var col = 0; col < 3; col++) {
            final on = random.nextDouble() < 0.5;
            // A few go on and off.
            final glow = n++ % 9 == 0 ? 0.5 + 0.5 * sin(_turn * 4 + n) : 1.0;
            final top = roof + (8 + row * 10) * _unit;
            if (!on || top > _h * 0.65) continue;
            _canvas.drawRect(
              Rect.fromLTWH(
                x + wide * (0.2 + col * 0.24),
                top,
                3 * _unit,
                4.5 * _unit,
              ),
              Paint()
                ..color = lit.withValues(
                  alpha: (night ? 0.75 : 0.6) * glow * (1 - dirt * 0.6),
                ),
            );
          }
        }
      }
      x += wide + (random.nextInt(3) == 0 ? 5 * _unit : 0);
    }
  }

  void _aurora() {
    final ribbons = night
        ? const [0xff39e6a8, 0xff6a8bff, 0xffb06bff]
        : const [0xff8ff0c8, 0xffa9b8ff, 0xffffb3e2];
    for (final (i, tint) in ribbons.indexed) {
      _at(1, () => _ribbon(i, Color(tint)));
    }
    _at(
      0.8,
      () => _peaks(
        0.625,
        const [(0.08, 0.16, 0.36), (0.55, 0.07, 0.3), (0.94, 0.2, 0.38)],
        _through(0xffd5dcf6, 0xff20365a, 0.8),
        snow: true,
      ),
    );
    _at(0.1, () {
      final near = _hills(0.7, 12, 2.2);
      _fill(_ground(near), _through(0xffe3ebfa, 0xff172a45, 0.15));
      _pines(near, _through(0xffb4c6e6, 0xff274468, 0.15));
    });
  }

  /// A curtain of light, brightest near its lower edge.
  void _ribbon(int i, Color color) {
    double edge(double x) {
      final at = x / _w * pi * 2;
      return _h *
          (0.36 +
              i * 0.075 +
              0.045 * sin(at * 0.8 + _turn * 2 + i * 2.1) +
              0.022 * sin(at * 2.1 - _turn * 3 + i));
    }

    const folds = 60;
    final tall = _h * (0.27 - i * 0.02);
    final strength = (night ? 0.33 : 0.62) * (1 - dirt * 0.85);
    final points = <Offset>[], colors = <Color>[], corners = <int>[];
    for (var f = 0; f <= folds; f++) {
      final x = _w * f / folds, low = edge(x);
      final glow =
          0.62 + 0.38 * sin(f * 0.44 + _turn * (4 + i) + sin(f * 0.17) * 2);
      points.addAll([
        Offset(x, low - tall),
        Offset(x, low - tall * 0.2),
        Offset(x, low),
      ]);
      colors.addAll([
        color.withValues(alpha: 0),
        color.withValues(alpha: strength * glow),
        color.withValues(alpha: 0),
      ]);
      if (f == folds) break;
      final at = f * 3;
      for (final row in [at, at + 1]) {
        corners.addAll([row, row + 1, row + 3, row + 1, row + 3, row + 4]);
      }
    }
    // One mesh for the whole curtain: smooth, and cheap to draw every frame.
    final mesh = Vertices(
      VertexMode.triangles,
      points,
      colors: colors,
      indices: corners,
    );
    _canvas.drawVertices(mesh, BlendMode.dst, Paint());
    mesh.dispose();
  }

  @override
  bool shouldRepaint(_Land old) =>
      old.backdrop != backdrop ||
      old.dirt != dirt ||
      old.night != night ||
      old.lift != lift ||
      old.haze != haze;
}
