part of 'lung_character.dart';

/// Units of the drawing in one length of the anatomy in assets/lung.bin.
const _unit = 54.5;

/// The lungs of the anatomy, from top to bottom.
const _realTop = 1.72, _realTall = 3.47;

/// Across, up and towards the viewer.
typedef Point3 = ({double x, double y, double z});

/// From the drawing's units, where y points down, to the anatomy's.
Point3 _solid(double x, double y, double z) =>
    (x: x / _unit, y: _realTop - (y - 59) / _unit, z: z / _unit);

double _ease(double from, double to, double x) {
  final t = ((x - from) / (to - from)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// Where someone looks at the lung from.
abstract interface class Viewpoint {
  /// Across and down in pixels, and how near it is.
  (double, double, double) project(double x, double y, double z);

  /// How squarely a surface at a point faces the viewer, from -1 to 1.
  double towards(Point3 at, Point3 normal);

  /// Pixels per length.
  double get scale;
}

/// A closed surface with its own points, colours and triangles.
class Surface {
  Surface._(int points)
    : positions = Float32List(points * 3),
      normals = Float32List(points * 3),
      down = Float32List(points),
      forward = Float32List(points),
      across = Float32List(points);
  final Float32List positions, normals;

  /// How far down each point is: for a lobe from 0 to 1, for the pipe in the
  /// units of the drawing.
  final Float32List down;

  /// From -1 at the back to 1 at the front, and from the middle of the slice.
  final Float32List forward, across;
  late final Uint16List triangles;
  int get length => down.length;

  void _set(int i, Point3 p, double nx, double ny, double nz) {
    positions[i * 3] = p.x;
    positions[i * 3 + 1] = p.y;
    positions[i * 3 + 2] = p.z;
    final n = max(1e-6, sqrt(nx * nx + ny * ny + nz * nz));
    normals[i * 3] = nx / n;
    normals[i * 3 + 1] = ny / n;
    normals[i * 3 + 2] = nz / n;
  }

  /// Rows of [around] points each, the first one above the others.
  static Uint16List _rows(int rows, int around) => Uint16List.fromList([
    for (var i = 1; i < rows; i++)
      for (var j = 0; j < around; j++)
        ...() {
          final e = (j + 1) % around;
          final a = (i - 1) * around + j, b = (i - 1) * around + e;
          final c = i * around + j, d = i * around + e;
          return [a, c, b, b, c, d];
        }(),
  ]);
}

/// The drawn character as a solid body, made of the same slices, so that its 3D
/// view matches it from the front and also has sides and a back (ADR-0057).
class CharacterBody {
  CharacterBody(this.look) {
    for (final side in [_lefts, _rights]) {
      lobes[side] = _lobe(side);
    }
    pipe = _turned([
      for (var y = _style.pipeTop - 7; y < _pipeEnd; y += 1.8)
        (y: y, r: _pipeAt(y)),
      (y: _pipeEnd, r: _style.pipeHalf - 7),
    ]);
    if (look == CharacterLook.frost) {
      final y = _style.top - 13;
      scarf = _turned([
        for (var d = 0.0; d <= 19; d += 1)
          (
            y: y + d,
            r: 17 + sqrt(max(0, 100 - pow(max(0, 10 - min(d, 19 - d)), 2))),
          ),
      ]);
    }
  }
  final CharacterLook look;
  late final _style = _styles[look]!;

  /// By side: -1 for the viewer's left, 1 for the right.
  final lobes = <int, Surface>{};
  late final Surface pipe;
  Surface? scarf;

  /// Where the lobes hang from, and the floor below them.
  double get top => _solid(0, _style.top, 0).y;
  double get floor => _solid(0, 256, 0).y;

  /// The open top of the windpipe.
  Point3 get mouth => _solid(0, _style.pipeTop - 6, 0);

  int get _rings =>
      ((_style.top + (_style.twins ? 15 : 27) - _style.pipeTop) / 15).round();
  double get _pipeEnd => _style.pipeTop + _rings * 14 + 11;

  /// The windpipe bulges at each ring.
  double _pipeAt(double y) {
    var most = 0.0;
    for (var i = 0; i <= _rings; i++) {
      final middle = _style.pipeTop + i * 14 + 2;
      final d = 9 - (y - middle).abs();
      if (d < 0) continue;
      most = max(most, d >= 7 ? 7 : sqrt(49 - pow(7 - d, 2)));
    }
    return _style.pipeHalf - 7 + most;
  }

  Surface _lobe(int side) {
    const rings = 60, around = 76;
    final s = _style, tall = s.tall(side);
    final out = Surface._((rings + 1) * around);
    var n = 0;
    for (var i = 0; i <= rings; i++) {
      final t = 0.5 - 0.5 * cos(pi * i / rings);
      final here = s.slice(t, side);
      final above = s.slice(max(0, t - 0.001), side);
      final below = s.slice(min(1, t + 0.001), side);
      final step = tall * (i == 0 || i == rings ? 0.001 : 0.002);
      for (var j = 0; j < around; j++, n++) {
        // Anticlockwise from above, starting at the viewer's right.
        final a = -2 * pi * j / around, u = cos(a), v = sin(a);
        final down = -((below.x - above.x) * u + (below.r - above.r)) / step;
        out._set(
          n,
          _solid(here.x + here.r * u, s.top + tall * t, here.depth * v),
          u,
          -down,
          v / s.flat,
        );
        out.down[n] = t;
        out.forward[n] = v;
        out.across[n] = here.x + here.r * u;
      }
    }
    out.triangles = Surface._rows(rings + 1, around);
    return out;
  }

  /// A shape turned around the middle of the windpipe.
  Surface _turned(List<({double y, double r})> rows) {
    const around = 30;
    final out = Surface._(rows.length * around);
    var n = 0;
    for (final (i, row) in rows.indexed) {
      final above = rows[max(0, i - 1)],
          below = rows[min(rows.length - 1, i + 1)];
      final up = (below.r - above.r) / max(0.1, below.y - above.y);
      for (var j = 0; j < around; j++, n++) {
        final a = -2 * pi * j / around;
        out._set(
          n,
          _solid(row.r * cos(a), row.y, row.r * sin(a)),
          cos(a),
          up.clamp(-3, 3),
          sin(a),
        );
        out.down[n] = row.y;
        out.forward[n] = sin(a);
        out.across[n] = cos(a);
      }
    }
    out.triangles = Surface._rows(rows.length, around);
    return out;
  }

  /// A point on the skin, [t] of the way down and at [angle] around the slice,
  /// and the way it faces.
  ({Point3 at, Point3 normal}) skinAt(int side, double t, double angle) {
    final s = _style.slice(t, side), u = cos(angle), v = sin(angle);
    final n = sqrt(u * u + v * v / (_style.flat * _style.flat));
    return (
      at: _solid(
        s.x + s.r * u * 1.004,
        _style.top + _style.tall(side) * t,
        s.depth * v * 1.004,
      ),
      normal: (x: u / n, y: 0, z: v / _style.flat / n),
    );
  }

  // ------------------------------------------------- making the anatomy fit

  static ({double outer, double depth}) _real(double t) {
    final up = 1 - t;
    final k = up <= 0.12
        ? 1 - pow((0.12 - up) * 3.4, 2)
        : 1 - pow((up - 0.12) / 0.88, 2.1);
    final r = sqrt(max(0.04, k));
    return (outer: 0.9 - 0.2 * up + r, depth: 1.02 * r);
  }

  double _heightFor(double y) {
    final t = (_realTop - y) / _realTall, tall = _style.tall(_lefts) / _unit;
    return switch (t) {
      < 0 => top - t * _realTall,
      > 1 => top - tall - (t - 1) * _realTall,
      _ => top - t * tall,
    };
  }

  /// How far this point of the skin is above the two slanting cuts between the
  /// lobes of a real lung, as in tool/build_lung.dart.
  (double, double) _cuts(int side, int point) {
    final lobe = lobes[side]!, t = lobe.down[point];
    final x = lobe.positions[point * 3], y = _realTop - t * _realTall;
    final z = lobe.forward[point] * _real(t).depth;
    return (
      (y + 0.18 + 0.85 * z - 0.04 * sin(3 * x)) / 1.31,
      y - 0.06 - 0.03 * sin(4 * x),
    );
  }

  /// The lobe of a real lung that this point of the skin would belong to.
  LungPart lobeAt(int side, int point) {
    final (above, high) = _cuts(side, point);
    return switch ((side, above > 0, high > 0)) {
      (_lefts, false, _) => LungPart.rightLowerLobe,
      (_lefts, _, true) => LungPart.rightUpperLobe,
      (_lefts, _, false) => LungPart.rightMiddleLobe,
      (_, false, _) => LungPart.leftLowerLobe,
      (_, _, true) => LungPart.leftUpperLobe,
      _ => LungPart.lingula,
    };
  }

  /// How much this point belongs to [lobe], from 0 to 1, with a soft edge.
  double belongs(int side, int point, LungPart lobe) {
    final right = switch (lobe) {
      LungPart.rightUpperLobe ||
      LungPart.rightMiddleLobe ||
      LungPart.rightLowerLobe => _lefts,
      _ => _rights,
    };
    if (side != right) return 0;
    final (above, high) = _cuts(side, point);
    double past(double d) => _ease(-0.05, 0.05, d);
    return switch (lobe) {
      LungPart.rightLowerLobe || LungPart.leftLowerLobe => past(-above),
      LungPart.rightUpperLobe ||
      LungPart.leftUpperLobe => min(past(above), past(high)),
      _ => min(past(above), past(-high)),
    };
  }

  /// Moves a point of the real lungs to the same place in this body. What is
  /// [within] a lobe stays inside its skin.
  Point3 fit(double x, double y, double z, {bool within = true}) {
    final t = ((_realTop - y) / _realTall).clamp(0.04, 0.96);
    final side = x < 0 ? _lefts : _rights;
    final s = _style.slice(t, side), real = _real(t);
    // The windpipe is a little wider than life, as in the drawing.
    final lung = _ease(0.25, 0.6, x.abs());
    double by(double ratio) => 1.3 + (ratio.clamp(0.4, 1.7) - 1.3) * lung;
    var nx = x * by((s.x.abs() + s.r) / _unit / real.outer);
    var nz = z * by(s.depth / _unit / real.depth);
    final deep = within ? _ease(0.5, 0.85, x.abs()) : 0.0;
    if (deep > 0) {
      final cx = s.x / _unit;
      final u = (nx - cx) / (s.r / _unit), v = nz / (s.depth / _unit);
      final far = sqrt(u * u + v * v);
      const free = 0.62, most = 0.86;
      if (far > free) {
        final kept =
            free + (most - free) * (1 - exp(-(far - free) / (most - free)));
        final k = 1 + (kept / far - 1) * deep;
        nx = cx + (nx - cx) * k;
        nz *= k;
      }
    }
    return (x: nx, y: _heightFor(y), z: nz);
  }

  /// The heart keeps its shape, and only moves up or down.
  double get heartShift => _heightFor(-0.72) + 0.72;

  /// The dome has to stay below lobes that are round underneath.
  Point3 fitDiaphragm(double x, double y, double z) {
    final wide = _style.slice(0.7, _rights);
    return (
      x: x * (wide.x + wide.r) / _unit / 1.9,
      y: _solid(0, _style.bottom, 0).y - 0.08 + (y + 1.37) * 1.1,
      z: z,
    );
  }

  // -------------------------------------------------------------- colours

  /// The skin's colours, as in the drawing, where it faces a given way.
  int Function(int point, double right, double down, double front) skinTones(
    int side, {
    required double harm,
    required Mood mood,
  }) {
    final tone = _SkinTone(
      _style,
      side == _lefts ? _style.left : _style.right,
      harm: harm,
      ill: _looksIll(mood),
    );
    final lobe = lobes[side]!;
    final over = switch (look) {
      CharacterLook.frost => _worn(Colors.white, harm),
      CharacterLook.bumble => _worn(const Color(0xffa3560f), harm),
      _ => null,
    };
    return (i, right, down, front) {
      final t = lobe.down[i], x = lobe.across[i];
      final skin = tone.at(t, x, right, down, front);
      if (over == null) return skin;
      final much = _worn3D(side, t, x);
      if (much == 0) return skin;
      // Snow and stripes get some shade too, or they would look cut out.
      final shaded = Color.lerp(
        over,
        Color(skin),
        (0.5 - front * 0.5).clamp(0, 0.35),
      )!;
      return Color.lerp(Color(skin), shaded, much)!.toARGB32();
    };
  }

  /// How much of the snow or a stripe covers the skin here.
  double _worn3D(int side, double t, double x) {
    final tall = _style.tall(side), y = tall * t;
    if (look == CharacterLook.frost) {
      final along = x - _style.slice(0.12, side).x + 90;
      final p = (along / 22) % 1, drip = (along ~/ 22).isEven ? 15 : 7;
      final edge = tall * 0.125 + 2 * p * (1 - p) * drip;
      return 0.94 * _ease(1.6, -1.6, y - edge);
    }
    var most = 0.0;
    for (final band in const [0.75, 0.92]) {
      final dx = (x - _style.slice(band, side).x) / 95;
      final off = (y - (tall * band + 1 - 8 * dx * dx)).abs();
      most = max(most, 0.6 * _ease(8.6, 5.4, off));
    }
    return most;
  }

  /// The windpipe's colour at a point, by how far it faces to the right.
  int pipeTone(int i, double right, double harm, {bool wrap = false}) {
    if (wrap) {
      final red = _worn(const Color(0xffe8505b), harm);
      final deep = _worn(const Color(0xffb93345), harm);
      return Color.lerp(
        red,
        deep,
        max(_ease(-0.4, -1, right), _ease(0.2, 1, right)),
      )!.toARGB32();
    }
    final (dark, light) = _style.pipe;
    final p = (right + 1) / 2;
    final low = Color.lerp(dark, light, 0.58)!;
    final c = p < 0.32
        ? Color.lerp(dark, light, p / 0.32)!
        : p < 0.64
        ? Color.lerp(light, low, (p - 0.32) / 0.32)!
        : Color.lerp(low, dark, (p - 0.64) / 0.36)!;
    final y = (pipe.down[i] - _style.pipeTop - 9) % 14;
    final groove = _ease(2.4, 0.6, min(y, 14 - y));
    return Color.lerp(c, dark, groove * 0.7)!.toARGB32();
  }

  /// The airways, air sacs and lobes inside go with the skin.
  Color get airway => Color.lerp(_style.pipe.$2, _style.pipe.$1, 0.25)!;
  Color glass(int side, double harm) =>
      _worn((side == _rights ? _style.right : _style.left).$2, harm);
  Color get sac => Color.lerp(_style.left.$1, _style.left.$2, 0.45)!;
}

/// Draws the face of a [CharacterBody], and what it wears, onto its skin.
class CharacterArt with _FaceArt {
  CharacterArt(
    this.canvas,
    this.body,
    this.view, {
    required this.mood,
    required this.harm,
    required this.time,
    required this.open,
    required this.coughing,
  });
  final Canvas canvas;
  final CharacterBody body;
  final Viewpoint view;
  @override
  final Mood mood;
  final double harm;

  /// Goes from 0 to 1 with every breath.
  final double time;

  /// How far the eyes are open.
  final double open;
  final bool coughing;
  @override
  bool get _coughing => coughing;
  @override
  // ignore: library_private_types_in_public_api
  _Style get style => body._style;

  double get _pixel => view.scale / _unit;
  Offset _at(double x, double y, double z) {
    final p = _solid(x, y, z);
    final (a, b, _) = view.project(p.x, p.y, p.z);
    return Offset(a, b);
  }

  /// Draws flat on a small patch of surface. [right] and [down] say how far it
  /// goes back or forward over one unit. Nothing is drawn when it faces the
  /// viewer less than [least].
  void _patch(
    double x,
    double y,
    double z, {
    double right = 0,
    double down = 0,
    bool back = false,
    bool bothSides = false,
    double least = 0.1,
    Rect? fades,
    required VoidCallback draw,
  }) {
    final way = back ? -1.0 : 1.0;
    final n = sqrt(right * right + down * down + 1);
    final facing = view.towards(_solid(x, y, z), (
      x: -right * way / n,
      y: down * way / n,
      z: way / n,
    ));
    if (!bothSides && facing < least) return;
    final o = _at(x, y, z);
    final r = _at(x + 1, y, z + right) - o, d = _at(x, y + 1, z + down) - o;
    // Seen exactly from the side, there is nothing to draw.
    if ((r.dx * d.dy - r.dy * d.dx).abs() < 1e-6) return;
    canvas.save();
    canvas.transform(
      Matrix4(
        r.dx,
        r.dy,
        0,
        0, //
        d.dx,
        d.dy,
        0,
        0, //
        0,
        0,
        1,
        0, //
        o.dx,
        o.dy,
        0,
        1,
      ).storage,
    );
    final seen = ((facing - least) / 0.25).clamp(0.0, 1.0);
    if (fades != null && seen < 1) {
      canvas.saveLayer(fades, Paint()..color = Color.fromRGBO(0, 0, 0, seen));
    }
    draw();
    if (fades != null && seen < 1) canvas.restore();
    canvas.restore();
  }

  /// Draws at [x] from the middle and [y] down, on the front or the back.
  void _onSkin(
    int side,
    double x,
    double y,
    VoidCallback draw, {
    bool back = false,
    Rect? fades,
  }) {
    double depth(double x, double y) {
      final t = ((y - style.top) / style.tall(side)).clamp(0.01, 0.99);
      final s = style.slice(t, side);
      final u = ((x - s.x) / s.r).clamp(-0.985, 0.985);
      return s.depth * sqrt(1 - u * u) * (back ? -1 : 1);
    }

    final t = ((y - style.top) / style.tall(side)).clamp(0.01, 0.99);
    final s = style.slice(t, side);
    final px = s.x + s.r * ((x * side - s.x) / s.r).clamp(-0.93, 0.93);
    _patch(
      px,
      y,
      depth(px, y) + (back ? -0.4 : 0.4),
      right: ((depth(px + 1, y) - depth(px - 1, y)) / 2).clamp(-2.0, 2.0),
      down: ((depth(px, y + 1) - depth(px, y - 1)) / 2).clamp(-1.5, 1.5),
      back: back,
      fades: fades,
      draw: draw,
    );
  }

  /// Everything on one lobe except the face.
  void skin(int side) {
    final tall = style.tall(side), top = style.top;
    switch (body.look) {
      case CharacterLook.sprout:
        final vein = _worn(const Color(0xffdaffa8), harm);
        _branches(side, vein.withValues(alpha: 0.5));
      case CharacterLook.nova:
        _stars(side);
      case CharacterLook.duo:
        _onSkin(
          side,
          77,
          top + 25,
          () => _flowerOrFreckles(canvas, side, time, harm),
        );
      case CharacterLook.frost:
        final snow = _worn(Colors.white, harm).withValues(alpha: 0.8);
        for (final back in [false, true]) {
          for (final (x, t, r) in _flakes) {
            _onSkin(side, x, top + tall * t, back: back, () {
              _flake(canvas, r, snow);
            });
          }
        }
      default:
    }
    if (harm > 0.1) {
      for (final back in [false, true]) {
        final random = Random(side + (back ? 180 : 80));
        for (var i = 0; i < harm * 17; i++) {
          final across = random.nextDouble() * 1.34 - 0.67;
          final t = i.isEven
              ? 0.12 + random.nextDouble() * 0.21
              : 0.72 + random.nextDouble() * 0.19;
          final r = 2 + random.nextDouble() * 7;
          final s = style.slice(t, side);
          _onSkin(
            side,
            s.x.abs() + s.r * across,
            // The back has no face to keep clear of.
            top + tall * (back ? 0.12 + random.nextDouble() * 0.79 : t),
            back: back,
            () => _soot(canvas, r, harm),
          );
        }
      }
    }
    if (style.twins) return;
    _onSkin(side, side == _lefts ? 77 : 45, top + tall * 0.19, () {
      canvas.rotate(side == _lefts ? 0.54 : 0.22);
      _dot(canvas, 0, 0, 6, 14, Colors.white60);
      _dot(canvas, 1, 21, 3, 3, Colors.white54);
    });
  }

  /// The eyes and cheeks on one lobe, or a whole face for one of a pair.
  void face(int side) {
    final tall = style.tall(side), top = style.top;
    if (style.twins) {
      const all = Rect.fromLTRB(-60, -45, 60, 40);
      _onSkin(side, 69, top + tall * 0.556, fades: all, () {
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
      return;
    }
    final eyes = top + tall * 0.53;
    const area = Rect.fromLTRB(-30, -40, 30, 30);
    _onSkin(side, style.eyeAt, eyes, fades: area, () {
      _eye(canvas, side, open);
    });
    if (_joy) {
      _onSkin(
        side,
        style.cheekAt,
        eyes + 21,
        fades: area,
        () => _cheek(canvas),
      );
    }
  }

  /// The mouth floats between the lobes, so it belongs to neither.
  void mouth() {
    if (style.twins) return;
    final t = 0.6, y = style.top + style.tall(_rights) * t;
    final o = _solid(0, y, 0);
    final straight = view.towards(o, (x: 0, y: 0, z: 1));
    if (straight < 0.56) return;
    _patch(
      0,
      y,
      style.slice(t, _rights).depth * 0.9,
      draw: () {
        final seen = ((straight - 0.56) / 0.14).clamp(0.0, 1.0);
        if (seen < 1) {
          canvas.saveLayer(
            const Rect.fromLTRB(-25, -20, 25, 30),
            Paint()..color = Color.fromRGBO(0, 0, 0, seen),
          );
        }
        _mouth(canvas, style.mouth);
        if (seen < 1) canvas.restore();
      },
    );
  }

  /// The heart inside feels the same as the lung around it.
  void heartFace() {
    final y = 59 + (_realTop + 0.78 - body.heartShift) * _unit;
    const area = Rect.fromLTRB(-40, -40, 40, 40);
    _patch(
      14,
      y,
      47,
      down: 0.1,
      // The heart is too round to carry a flat face to its side.
      least: 0.6,
      fades: area,
      draw: () {
        canvas.scale(8 / style.eye * 0.62);
        for (final side in [_lefts, _rights]) {
          canvas.save();
          canvas.translate(side * style.eye * 1.75, -style.eye * 0.4);
          _eye(canvas, side, open);
          canvas.restore();
        }
        canvas.translate(0, style.eye * 0.75);
        _mouth(canvas, style.eye * 0.75);
      },
    );
  }

  /// The two pipes that go into the lobes.
  void forks() {
    final (dark, light) = style.pipe;
    final end = style.top + (style.twins ? 15 : 27);
    for (final side in [_lefts, _rights]) {
      final path = Path();
      for (var i = 0; i <= 10; i++) {
        final k = i / 10, a = (1 - k) * (1 - k), b = 2 * k * (1 - k);
        final p = _at(
          k * k * side * 54,
          a * (end - 15) + b * end + k * k * (end + 19),
          0,
        );
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      _line(canvas, path, 24 * _pixel, dark);
      _line(canvas, path, 15 * _pixel, Color.lerp(light, dark, 0.4)!);
    }
  }

  /// The open end of the windpipe, seen from above.
  void opening() {
    final (dark, light) = style.pipe;
    final y = style.pipeTop - 6, r = style.pipeHalf;
    final up = view.towards(_solid(0, y, 0), (x: 0, y: 1, z: 0));
    if (up < 0.02) return;
    for (final (radius, color) in [(r - 1.0, light), (r * 0.68, dark)]) {
      canvas.drawPath(
        Path()..addPolygon([
          for (var i = 0; i < 28; i++)
            _at(radius * cos(i * pi / 14), y, radius * sin(i * pi / 14)),
        ], true),
        Paint()..color = color,
      );
    }
  }

  /// What sticks out above the lobes.
  void onTop() {
    final wave = sin(time * pi * 2);
    switch (body.look) {
      case CharacterLook.sprout:
        for (final side in [_lefts, _rights]) {
          _patch(
            0,
            44,
            0,
            bothSides: true,
            draw: () {
              canvas.rotate(side * (wave * 0.06 + harm * 0.7));
              canvas.scale(side.toDouble(), 0.93);
              _leaf(canvas, side, harm);
            },
          );
        }
      case CharacterLook.nova:
        for (final (x, y, r, phase) in _orbit) {
          final at = _at(x, y + sin(time * pi * 2 + phase) * 3, 0);
          final size = r * (0.85 + 0.15 * cos(time * pi * 2 + phase));
          final gold = _worn(const Color(0xffffc247), harm);
          _shine(canvas, at.dx, at.dy, size * (1 - harm * 0.5) * _pixel, gold);
        }
      case CharacterLook.bumble:
        final sway = wave * 2.5;
        for (final side in [_lefts, _rights]) {
          final from = _at(side * 6, 30, 0), bend = _at(side * 8, 12, 2);
          final tip = _at(side * (25 + sway), 9 + sway * 0.4, 6);
          final path = Path()
            ..moveTo(from.dx, from.dy)
            ..quadraticBezierTo(bend.dx, bend.dy, tip.dx, tip.dy);
          _line(canvas, path, 3.4 * _pixel, style.ink);
          _dot(canvas, tip.dx, tip.dy, 5 * _pixel, 5 * _pixel, style.ink);
        }
      case CharacterLook.frost:
        // The knitting, and the loose end in front.
        final y = style.top - 4;
        final pale = _worn(const Color(0xffffd9c9), harm);
        for (var i = 0; i < 12; i++) {
          final a = i * pi / 6 + 0.35, x = 27 * cos(a), z = 27 * sin(a);
          final out = (x: cos(a), y: 0.0, z: sin(a));
          if (view.towards(_solid(x, y, z), out) < 0.15) continue;
          final top = _at(x * 0.97, y - 7, z * 0.97), end = _at(x, y + 8, z);
          final middle = _at(27.5 * cos(a + 0.2), y, 27.5 * sin(a + 0.2));
          final knit = Path()
            ..moveTo(top.dx, top.dy)
            ..quadraticBezierTo(middle.dx, middle.dy, end.dx, end.dy);
          _line(canvas, knit, 2 * _pixel, pale.withValues(alpha: 0.55));
        }
        _patch(
          13,
          y + 4,
          28,
          down: 0.05,
          bothSides: true,
          draw: () {
            final front = view.towards(_solid(0, y, 0), (x: 0, y: 0, z: 1));
            if (front < -0.1) return;
            canvas.rotate(-0.16 + wave * 0.09);
            _scarfEnd(canvas, harm);
          },
        );
      default:
    }
  }

  /// Bumble's wings, behind its back.
  void wings() {
    if (body.look != CharacterLook.bumble) return;
    final flap = sin(time * pi * 2 * 6) * 0.1 * (1 - harm);
    for (final side in [_lefts, _rights]) {
      for (final (length, wide, angle) in _wingShapes) {
        _patch(
          side * 62,
          112,
          -26,
          right: -side * 0.35,
          bothSides: true,
          draw: () {
            canvas.rotate(side * (angle + flap + harm * 0.5));
            _wing(canvas, side, length, wide, harm);
          },
        );
      }
    }
  }

  void _branches(int side, Color tone) {
    for (final back in [false, true]) {
      for (final (a, b, d, e, width) in _veins) {
        final path = Path();
        var started = false;
        for (var i = 0; i <= 16; i++) {
          final k = i / 16, t = b + (e - b) * k;
          final u = ((a + (d - a) * k + 0.04 * sin(k * pi)) * side).clamp(
            -1.0,
            1.0,
          );
          final p = body.skinAt(side, t, (back ? -1 : 1) * acos(u));
          if (view.towards(p.at, p.normal) < 0.05) {
            started = false;
            continue;
          }
          final (x, y, _) = view.project(p.at.x, p.at.y, p.at.z);
          started ? path.lineTo(x, y) : path.moveTo(x, y);
          started = true;
        }
        _line(canvas, path, width * _pixel, tone);
      }
    }
  }

  void _stars(int side) {
    final bright = 1 - harm * 0.8;
    _branches(side, const Color(0xffa8f8ff).withValues(alpha: 0.45 * bright));
    for (final back in [false, true]) {
      final random = Random(side + (back ? 14 : 4));
      for (var i = 0; i < 27; i++) {
        final x = 35 + random.nextDouble() * 73;
        final y = style.top + 25 + random.nextDouble() * 151;
        final glow =
            (0.65 + 0.35 * cos(time * pi * 2 * (1 + i % 3) + i)) * bright;
        _onSkin(side, x, y, back: back, () => _skinStar(canvas, i, glow));
      }
    }
  }
}
