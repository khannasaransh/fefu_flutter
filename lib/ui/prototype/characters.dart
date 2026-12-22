part of 'main.dart';

// Lightweight exterior studies. The anatomy viewer still uses the 21-part model.
class _Companion extends StatefulWidget {
  const _Companion({
    required this.character,
    required this.mood,
    required this.harm,
    this.coughs = 0,
  });
  final LungDesign character;
  final Mood mood;
  final double harm;
  final int coughs;
  @override
  State<_Companion> createState() => _CompanionState();
}

class _CompanionState extends State<_Companion> with TickerProviderStateMixin {
  late final breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4600),
  );
  late final cough = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
  );
  double yaw = 0;
  _Portrait? portrait;
  void releaseMeshes() {
    for (final mesh in portrait?.meshes.values ?? const <ui.Vertices>[]) {
      mesh.dispose();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      breath.stop();
      cough.stop();
    } else if (!breath.isAnimating) {
      breath.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _Companion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.character != widget.character) yaw = 0;
    if (widget.coughs > oldWidget.coughs && breath.isAnimating) {
      cough.forward(from: 0);
    }
  }

  @override
  void dispose() {
    releaseMeshes();
    breath.dispose();
    cough.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final next = _Portrait(
      widget.character,
      widget.mood,
      widget.harm,
      yaw,
      breath,
      cough,
    );
    if (portrait == null || next.shouldRepaint(portrait!)) {
      releaseMeshes();
      portrait = next;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: (d) =>
          setState(() => yaw += d.delta.dx * 5 / context.size!.width),
      onDoubleTap: () => setState(() => yaw = 0),
      child: RepaintBoundary(
        child: CustomPaint(size: Size.infinite, painter: portrait),
      ),
    );
  }
}

class _Portrait extends CustomPainter {
  _Portrait(
    this.design,
    this.mood,
    this.harm,
    this.yaw,
    this.breath,
    this.cough,
  ) : sy = math.sin(yaw),
      cy = math.cos(yaw),
      super(repaint: Listenable.merge([breath, cough]));

  final LungDesign design;
  final Mood mood;
  final double harm, yaw, sy, cy;
  final AnimationController breath, cough;
  bool get twins => design == LungDesign.duo;
  bool get plant => design == LungDesign.sprout;
  bool get night => design == LungDesign.nova;
  bool get joy => mood == Mood.happy || mood == Mood.content;
  bool get sick => mood == Mood.sick || mood == Mood.critical;
  Color get ink => night
      ? const Color(0xfffff5fc)
      : plant
      ? const Color(0xff113f39)
      : const Color(0xff462432);
  late Canvas c;
  late double air;
  late double blink;
  double get top => plant
      ? 64
      : twins
      ? 78
      : night
      ? 48
      : 59;
  double get base => twins ? 229 : 248;
  double height(int side) => base - (twins && side > 0 ? 12 : 0) - top;
  double get sizeX => 1 + .044 * air;
  double get sizeY => 1 + .031 * air;
  void ellipse(double x, double y, double rx, double ry, Color col) {
    c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
      Paint()..color = col,
    );
  }

  void line(Path path, double width, Color color) {
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  void shine(double x, double y, double r, Color col) {
    final path = Path()..moveTo(x, y - r);
    for (int i = 0; i < 4; i++) {
      final a = (i - 1) * math.pi / 2, b = i * math.pi / 2;
      path.quadraticBezierTo(
        x + (math.cos(a) + math.cos(b)) * r * .12,
        y + (math.sin(a) + math.sin(b)) * r * .12,
        x + r * math.cos(b),
        y + r * math.sin(b),
      );
    }
    c.drawPath(path, Paint()..color = col);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    c = canvas;
    final time = breath.value;
    final shake = math.sin(cough.value * math.pi * 8) * (1 - cough.value);
    air =
        (.5 - .5 * math.cos(time * math.pi * 2)) * (1 - harm * .76) -
        shake.abs() * .3;
    blink = math.min(1, ((time - .72).abs() * 32)).toDouble();
    c.save();
    final scale = math.min(size.width / 305, size.height / 282);
    c.translate(size.width / 2, size.height / 2);
    c.scale(scale);
    c.translate(shake * 6, -141 + shake.abs() * 4);
    final wide = math.sqrt(cy * cy + sy * sy * .31);
    c.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 260),
        width: 216 * wide,
        height: 11,
      ),
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
        ..color = const Color(0x29382c35),
    );
    final front = sy > 0 ? -1 : 1;
    stem();
    lobe(-front);
    lobe(front);
    if (!twins && cy > .56) {
      c.save();
      c.translate(sy * 50, top + height(1) * .60 * sizeY);
      c.scale(cy, 1);
      if (cy < .7) {
        c.saveLayer(
          const Rect.fromLTRB(-20, -15, 20, 25),
          Paint()..color = Colors.white.withValues(alpha: (cy - .56) / .14),
        );
      }
      mouth(night ? 10 : 13);
      if (cy < .7) c.restore();
      c.restore();
    }
    c.restore();
  }

  // A lung is a stack of elliptical cross-sections. The inner wall curves in
  // towards the bronchus while the outer wall broadens towards the diaphragm.
  ({double x, double r, double depth}) section(double t, int side) {
    final z = (2 * t - 1).abs();
    final round = math.sqrt(math.max(0.0, 1 - z * z));
    final radius = twins
        ? 64 * math.pow(round, .77) * (.89 + .18 * t) * (side > 0 ? .94 : 1)
        : plant
        ? 67 * math.pow(round, .86) * (.53 + .78 * t)
        : night
        ? 64 * math.pow(round, .66) * (.57 + .78 * t)
        : 65 * math.pow(round, .78) * (.67 + .58 * t);
    final x = twins
        ? 67 + 6 * t
        : plant
        ? 38 + 52 * t
        : night
        ? 45 + 39 * t
        : 50 + 29 * t;
    return (
      x: math.max(x, radius + 1.0) * side,
      r: radius,
      depth: radius * (plant ? .64 : .81),
    );
  }

  // Lighting is calculated only when the viewpoint or tissue changes.
  final meshes = <int, ui.Vertices>{};
  final silhouettes = <int, Path>{};
  ui.Vertices surface(int side) {
    const rings = 58, segments = 62;
    final points = Float32List((rings + 1) * (segments + 1) * 2);
    final colors = Int32List((rings + 1) * (segments + 1));
    final triangles = Uint16List(6 * rings * segments);
    var idx = 0, n = 0;
    final (light, mid, low, edge) = switch (design) {
      LungDesign.sprout => (0xffcbffad, 0xff52d4a1, 0xff158d81, 0xff075956),
      LungDesign.nova => (0xff9bf9ff, 0xff8875f3, 0xff4645bb, 0xff261d75),
      LungDesign.duo when side < 0 => (
        0xffffeb97,
        0xffffad4a,
        0xffef732c,
        0xffa73723,
      ),
      LungDesign.duo => (0xffffc4ae, 0xffff7865, 0xffed5051, 0xffb1243c),
      _ => (0xffffd4cb, 0xffff8597, 0xffec537c, 0xffac315d),
    };
    Color blend(Color a, Color b, double t) => Color.lerp(a, b, t.clamp(0, 1))!;
    for (int i = 0; i <= rings; i++) {
      final t = .5 - .5 * math.cos(math.pi * i / rings);
      final a = section(t, side),
          b = section(math.max(0, t - .001), side),
          d = section(math.min(1, t + .001), side);
      final start = math.atan2(sy * a.depth, cy * a.r);
      for (int j = 0; j <= segments; j++) {
        // Start at the silhouette and traverse the visible half of the ring.
        final angle = start + math.pi * j / segments;
        final u = math.cos(angle), v = math.sin(angle);
        final x = a.x + a.r * u, z = a.depth * v;
        points[n * 2] = x * cy + z * sy;
        points[n * 2 + 1] = top + height(side) * t;
        final ny =
            -((d.x - b.x) * u + (d.r - b.r)) /
            (height(side) * (i == 0 || i == rings ? .001 : .002));
        final nx = u,
            nz = v / (plant ? .64 : .81),
            len = math.sqrt(nx * nx + ny * ny + nz * nz);
        final l = (nx * cy + nz * sy) / len,
            h = ny / len,
            f = (nz * cy - nx * sy) / len;
        final key = (-.42 * l - .66 * h + .62 * f).clamp(-1.0, 1.0);
        final glow = math
            .pow(math.max(0.0, -.35 * l - .45 * h + .82 * f), night ? 18 : 11)
            .toDouble();
        final rim = math.pow(1 - f.clamp(0.0, 1.0), 3).toDouble();
        var color = blend(Color(low), Color(mid), .36 + key * .86);
        color = blend(color, Color(light), .17 + key * .45 + .22 - t * .52);
        color = blend(
          color,
          Color(edge),
          (.25 - key) * .37 + math.max(0, 18 - x.abs()) * .021,
        );
        if (night) color = blend(color, const Color(0xff4c309c), t * t * .8);
        color = blend(
          color,
          const Color(0xfffff7ee),
          glow * (twins ? .18 : .36),
        );
        color = blend(
          color,
          night ? const Color(0xff87edff) : Color(light),
          rim * (night ? .84 : .44),
        );
        color = blend(color, const Color(0xff655964), harm * harm * .88);
        if (sick) color = blend(color, const Color(0xffa68b82), .25);
        colors[n] = color.toARGB32();
        if (i > 0 && j > 0) {
          final prev = n - segments - 1;
          triangles[idx++] = prev - 1;
          triangles[idx++] = prev;
          triangles[idx++] = n;
          triangles[idx++] = n;
          triangles[idx++] = n - 1;
          triangles[idx++] = prev - 1;
        }
        n++;
      }
    }
    final outline = Path();
    for (int i = 0; i <= rings; i++) {
      final k = 2 * i * (segments + 1);
      if (i == 0) {
        outline.moveTo(points[k], points[k + 1]);
      } else {
        outline.lineTo(points[k], points[k + 1]);
      }
    }
    for (int i = rings; i >= 0; i--) {
      final k = 2 * (i * (segments + 1) + segments);
      outline.lineTo(points[k], points[k + 1]);
    }
    silhouettes[side] = outline..close();
    return ui.Vertices.raw(
      VertexMode.triangles,
      points,
      colors: colors,
      indices: triangles,
    );
  }

  void lobe(int side) {
    c.save();
    c.translate(0, top);
    c.scale(sizeX, sizeY);
    c.translate(0, -top);
    c.drawVertices(
      meshes.putIfAbsent(side, () => surface(side)),
      BlendMode.src,
      Paint(),
    );
    c.clipPath(silhouettes[side]!);
    final bottom = top + height(side);
    // Local tangents keep small features attached as the surface turns.
    void onSkin(double x, double y, void Function() draw) {
      final s = section(((y - top) / height(side)).clamp(.01, .99), side);
      final u = ((x * side - s.x) / s.r).clamp(-.999, .999),
          v = math.sqrt(1 - u * u);
      final facing = cy * v - sy * u * s.depth / s.r;
      if (facing < .08) return;
      c.save();
      c.translate((s.x + s.r * u) * cy + s.depth * v * sy, y);
      c.scale(math.min(1.04, facing / v), 1);
      draw();
      c.restore();
    }

    if (plant || night) {
      branches(side);
    }
    if (night) {
      final rng = math.Random(side + 4);
      for (int i = 0; i < 27; i++) {
        onSkin(
          35 + rng.nextDouble() * 73,
          top + 25 + rng.nextDouble() * 151,
          () {
            if (i % 7 == 0) {
              shine(0, 0, 5.4, const Color(0xffffefad));
            } else {
              ellipse(0, 0, 1.2, 1.2, Colors.white70);
            }
          },
        );
      }
    }
    if (harm > .1) {
      final rng = math.Random(side + 80);
      for (int i = 0; i < harm * 17; i++) {
        final offset = rng.nextDouble() * 1.34 - .67;
        final y =
            top +
            height(side) *
                (i.isEven
                    ? .12 + rng.nextDouble() * .21
                    : .72 + rng.nextDouble() * .19);
        final r = 2 + rng.nextDouble() * 7;
        final ring = section((y - top) / height(side), side);
        onSkin(ring.x.abs() + ring.r * offset, y, () {
          c.drawCircle(
            Offset.zero,
            r,
            Paint()
              ..color = Color.fromRGBO(54, 42, 54, .14 + .53 * harm)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
          );
          ellipse(r * .92, -r * .85, r * .33, r * .33, const Color(0x60332839));
        });
      }
    }
    if (!twins) {
      onSkin(side < 0 ? 77 : 45, top + height(side) * .19, () {
        c.rotate(side < 0 ? .54 : .22);
        ellipse(
          0,
          0,
          plant ? 3 : 6,
          plant ? 11 : 14,
          night ? Colors.white54 : Colors.white60,
        );
        ellipse(1, 21, 3, 3, Colors.white54);
      });
    }
    if (twins) {
      onSkin(69, bottom - 67, () {
        for (final dir in [-1, 1]) {
          c.save();
          c.translate(dir * 22, -4);
          cheek(dir, 11, 14);
          eye(7, closed: side > 0 && dir > 0 && joy);
          c.restore();
        }
        c.translate(0, 7);
        mouth(8);
      });
      onSkin(77, top + 25, () {
        if (side == 1) {
          for (int i = 0; i < 5; i++) {
            ellipse(0, -11, 7, 9, const Color(0xfffff9dd));
            c.rotate(2 * math.pi / 5);
          }
          ellipse(0, 0, 7, 7, const Color(0xffffbd47));
        } else {
          for (int i = 0; i < 3; i++) {
            ellipse(
              i * 10 - 10,
              math.sin(i * 1.5) * 4,
              3,
              3,
              const Color(0x99fffbd2),
            );
          }
        }
      });
    } else {
      final y = top + height(side) * .53;
      onSkin(
        plant
            ? 46
            : night
            ? 48
            : 43,
        y,
        () {
          eye(
            plant
                ? 9
                : night
                ? 11
                : 14,
            closed: plant && joy,
          );
        },
      );
      onSkin(plant ? 67 : 72, y + 21, () {
        cheek(side, 0, 0);
      });
    }
    c.restore();
  }

  void cheek(int side, double x, double y) {
    if (!joy) return;
    c.save();
    c.translate(side * x, y);
    final r = twins ? 8.0 : 16.0;
    final blush = night
        ? const Color(0xffffa6ea)
        : plant
        ? const Color(0xffffa991)
        : const Color(0xfff33b68);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 2.6, height: r * 1.5),
      Paint()
        ..color = blush.withValues(alpha: .44)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    ellipse(0, 0, r, r * .51, blush.withValues(alpha: .56));
    if (!twins) {
      for (final dx in [-5.0, 2.0]) {
        line(
          Path()
            ..moveTo(dx + 2, -3)
            ..lineTo(dx, 2),
          2.6,
          Colors.white60,
        );
      }
    }
    c.restore();
  }

  void eye(double r, {bool closed = false}) {
    if (sick || closed || cough.value > 0 && cough.value < .8) {
      line(
        Path()
          ..moveTo(-r, 1)
          ..quadraticBezierTo(0, joy ? -r * 1.5 : r, r, 1),
        r * .56,
        ink,
      );
      return;
    }
    c.save();
    c.scale(1, math.max(.1, blink));
    ellipse(0, 0, r, r * 1.22, ink);
    if (night) {
      ellipse(0, 2, r * .61, r * .76, const Color(0xff37276e));
      shine(-3, -3, 5, Colors.white);
    } else {
      ellipse(0, r * .51, r * .65, r * .39, const Color(0xff834255));
      ellipse(-r * .3, -r * .48, r * .33, r * .34, Colors.white);
      ellipse(r * .36, .24 * r, .16 * r, .16 * r, const Color(0xffffe7db));
    }
    c.restore();
    if (!joy) {
      c.save();
      c.translate(0, -r * 1.72);
      line(
        Path()
          ..moveTo(-r, 1)
          ..quadraticBezierTo(0, -r * .6, r, 1),
        r * .31,
        ink,
      );
      c.restore();
    }
  }

  void mouth(double r) {
    if (sick || cough.value > 0 && cough.value < .8) {
      ellipse(0, 1, r * .58, r * .68, ink);
    } else if (!joy) {
      line(
        Path()
          ..moveTo(-r, 4)
          ..quadraticBezierTo(0, -7, r, 4),
        5,
        ink,
      );
    } else if (plant || night || mood == Mood.content) {
      line(
        Path()
          ..moveTo(-r, 0)
          ..quadraticBezierTo(0, r * 1.45, r, 0),
        5,
        ink,
      );
    } else {
      final shape = Path()
        ..moveTo(-r, -2)
        ..quadraticBezierTo(0, 0, r, -2)
        ..cubicTo(r * .95, r * 1.65, -r * .95, r * 1.65, -r, -2);
      c.drawPath(shape, Paint()..color = ink);
      c.save();
      c.clipPath(shape);
      ellipse(0, r * 1.15, r * .79, r * .65, const Color(0xffff7185));
      c.restore();
    }
  }

  void branches(int side) {
    // Short branching paths projected onto the lobe, parallel to its long axis.
    final tone = night ? const Color(0xffa8f8ff) : const Color(0xffdaffa8);
    void vein(double a, double b, double d, double e, double width) {
      final path = Path();
      var started = false;
      for (int i = 0; i <= 24; i++) {
        final k = i / 24, t = b + (e - b) * k;
        final ring = section(t, side);
        final u = (a + (d - a) * k + .04 * math.sin(k * math.pi)) * side;
        final v = math.sqrt(1 - u * u);
        if (cy * v - sy * u * ring.depth / ring.r < 0) {
          started = false;
          continue;
        }
        final x = cy * (ring.x + ring.r * u) + sy * ring.depth * v;
        final y = top + height(side) * t;
        if (started) {
          path.lineTo(x, y);
        } else {
          path.moveTo(x, y);
          started = true;
        }
      }
      if (night) {
        c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = width * 2
            ..color = tone.withValues(alpha: .42)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
      line(path, width, tone.withValues(alpha: night ? .8 : .59));
    }

    vein(-.95, .25, .39, .44, 5);
    vein(-.35, .335, -.18, .17, 3);
    vein(-.24, .22, .11, .13, 2);
    vein(.02, .388, .55, .27, 3);
    vein(.35, .31, .36, .2, 1.9);
    vein(.39, .44, .62, .76, 4);
    vein(.50, .58, .85, .5, 2.6);
    vein(.62, .76, .44, .88, 2.7);
    vein(.62, .76, .84, .83, 2.4);
    vein(.55, .67, .03, .81, 3.4);
    vein(.24, .76, .04, .68, 1.8);
    vein(.03, .81, -.08, .91, 2);
    vein(.03, .81, -.42, .83, 2);
  }

  void stem() {
    final baseColor = night
        ? const Color(0xff7977d6)
        : plant
        ? const Color(0xff43a780)
        : const Color(0xffe99583);
    final highlight = night
        ? const Color(0xffcbf2ff)
        : plant
        ? const Color(0xffc7f59d)
        : const Color(0xffffdcc1);
    final topY = plant
        ? 49.0
        : twins
        ? 38.0
        : 20.0;
    final end = top + (twins ? 15 : 27);
    for (final dir in [-1, 1]) {
      final x = dir * cy * 54;
      final tube = Path()
        ..moveTo(0, end - 15)
        ..quadraticBezierTo(0, end, x, end + 19);
      line(tube, 24, baseColor);
      line(tube, 15, Color.lerp(highlight, baseColor, .4)!);
    }
    final count = ((end - topY) / 15).round();
    final r = plant ? 12.0 : 17.0;
    final gradient = LinearGradient(
      colors: [
        baseColor,
        highlight,
        Color.lerp(baseColor, highlight, .58)!,
        baseColor,
      ],
      stops: const [0, .32, .64, 1],
    ).createShader(Rect.fromLTRB(-r, 0, r, end));
    for (int i = count; i >= 0; i--) {
      final y = topY + i * 14;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(-r, y - 7, r, y + 11),
        const Radius.circular(7),
      );
      c.drawRRect(rect, Paint()..shader = gradient);
      line(
        Path()
          ..moveTo(-r + 3, y + 7)
          ..quadraticBezierTo(0, y + 11, r - 3, y + 7),
        2,
        baseColor.withValues(alpha: .7),
      );
    }
    ellipse(0, topY - 4, r, 6, highlight);
    ellipse(0, topY - 4, r * .68, 3.5, baseColor);
    if (plant) {
      for (final dir in [-1, 1]) {
        c.save();
        c.translate(0, 44);
        c.scale(dir * cy, .93);
        final leaf = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(-1, -32, dir == 1 ? 43 : 32, dir == 1 ? -32 : -24)
          ..quadraticBezierTo(39, 1, 0, 0);
        c.drawPath(
          leaf,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [Color(0xff0c9368), Color(0xff97de53)],
            ).createShader(const Rect.fromLTRB(0, -30, 37, 0)),
        );
        line(
          Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(9, -14, 26, -18),
          2,
          const Color(0xffb7ea89),
        );
        c.restore();
      }
    }
    if (night) {
      shine(36, 35, 10, const Color(0xffedab40));
      shine(-44, 26, 6, const Color(0xffffbe42));
    }
  }

  @override
  bool shouldRepaint(_Portrait old) =>
      old.design != design ||
      old.harm != harm ||
      old.mood != mood ||
      old.yaw != yaw;
}
