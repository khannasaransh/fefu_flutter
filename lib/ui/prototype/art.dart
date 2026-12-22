part of 'main.dart';

class _Meadow extends CustomPainter {
  const _Meadow();
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 400, size.height / 360);
    final p = Paint();
    void fill(Path path, int color) =>
        c.drawPath(path, p..color = Color(color));
    void dot(double x, double y, double r, int color) =>
        c.drawCircle(Offset(x, y), r, p..color = Color(color));
    const sky = Rect.fromLTWH(0, 0, 400, 360);
    c.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffbde9f8), Color(0xffecf9ef), Color(0xffffedc5)],
          stops: [0, .59, 1],
        ).createShader(sky),
    );
    dot(316, 132, 56, 0x29fff8d9);
    dot(316, 132, 43, 0x55fff6cc);
    dot(316, 132, 32, 0xffffe39a);
    void cloud(double x, double y, double scale) {
      c.save();
      c.translate(x, y);
      c.scale(scale);
      fill(
        Path()
          ..moveTo(-64, 0)
          ..quadraticBezierTo(-60, -15, -40, -14)
          ..cubicTo(-27, -44, 5, -36, 11, -17)
          ..quadraticBezierTo(38, -24, 44, -6)
          ..quadraticBezierTo(58, -5, 61, 0)
          ..close(),
        0xafffffff,
      );
      c.restore();
    }

    cloud(22, 146, 1.1);
    cloud(364, 165, .93);
    cloud(122, 181, .42);
    cloud(285, 201, .38);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.9
      ..color = const Color(0xff5a918c);
    for (final (x, y, r) in [
      (90.0, 105.0, 7.0),
      (110.0, 94.0, 4.0),
      (119.0, 115.0, 5.0),
    ]) {
      c.drawPath(
        Path()
          ..moveTo(x - r, y - 2)
          ..quadraticBezierTo(x - 2, y - 2, x, y + 2)
          ..quadraticBezierTo(x + 2, y - 3, x + r, y - 4),
        pen,
      );
    }
    fill(
      Path()
        ..moveTo(0, 188)
        ..quadraticBezierTo(43, 166, 105, 214)
        ..quadraticBezierTo(188, 254, 261, 212)
        ..quadraticBezierTo(345, 149, 400, 191)
        ..lineTo(400, 360)
        ..lineTo(0, 360),
      0xffacd9cd,
    );
    fill(
      Path()
        ..moveTo(0, 185)
        ..quadraticBezierTo(67, 198, 137, 248)
        ..lineTo(200, 300)
        ..lineTo(0, 360),
      0xff85c2b4,
    );
    fill(
      Path()
        ..moveTo(0, 244)
        ..cubicTo(138, 211, 133, 294, 307, 225)
        ..quadraticBezierTo(375, 182, 400, 197)
        ..lineTo(400, 360)
        ..lineTo(0, 360),
      0xff75b8a4,
    );
    final rng = math.Random(24);
    void pine(double x, double y, double h, int col) {
      final path = Path()..moveTo(x, y - h);
      for (final s in [-1, 1]) {
        path.moveTo(x, y - h);
        for (int i = 1; i <= 4; i++) {
          path.lineTo(x + s * h * (.065 + i * .037), y - h * (.91 - i * .212));
          path.lineTo(x + s * h * i * .026, y - h * (1 - i * .21));
        }
        path.lineTo(x, y);
        path.close();
      }
      fill(path, col);
    }

    for (int i = 0; i < 80; i++) {
      final x = rng.nextDouble() * 400;
      pine(
        x,
        279 - 38 * (x - 200).abs() / 200,
        20 + rng.nextDouble() * 37,
        0x9956a28e,
      );
    }
    fill(
      Path()
        ..moveTo(0, 240)
        ..cubicTo(120, 225, 176, 305, 400, 223)
        ..lineTo(400, 360)
        ..lineTo(0, 360),
      0xff8ece9c,
    );
    fill(
      Path()
        ..moveTo(0, 303)
        ..quadraticBezierTo(161, 278, 400, 246)
        ..lineTo(400, 360)
        ..lineTo(0, 360),
      0xffcbe6a2,
    );
    fill(
      Path()
        ..moveTo(0, 251)
        ..quadraticBezierTo(110, 259, 298, 316)
        ..lineTo(400, 360)
        ..lineTo(0, 360),
      0xffa3d789,
    );
    for (final (x, y, h) in [
      (5.0, 287.0, 115.0),
      (32.0, 285.0, 90.0),
      (59.0, 293.0, 58.0),
      (348.0, 290.0, 75.0),
      (373.0, 259.0, 91.0),
      (398.0, 292.0, 118.0),
    ]) {
      pine(x, y, h, 0xff398d76);
      pine(x + 13, y + 7, h * .64, 0xff287862);
    }
    for (int i = 0; i < 85; i++) {
      final x = rng.nextDouble() * 400,
          y = 300 + rng.nextDouble() * 45 - (x - 200).abs() * .08;
      c.drawLine(
        Offset(x, y),
        Offset(x + 1, y - 3),
        pen
          ..color = const Color(0x884d9a61)
          ..strokeWidth = 1.4,
      );
      if (i % 3 == 0) dot(x, y - 4, 1.9, i % 2 == 0 ? 0xfffff9e2 : 0xffffdf68);
    }
    for (final s in [0, 1]) {
      c.save();
      if (s == 1) {
        c.translate(400, 0);
        c.scale(-1, 1);
      }
      for (int i = 0; i < 12; i++) {
        final x = rng.nextDouble() * 92;
        dot(x, 285 + x * .59, 14 + rng.nextDouble() * 16, 0xff419b71);
        dot(x, 303 + x * .56, 16 + rng.nextDouble() * 16, 0xff297f63);
      }
      for (int i = 0; i < 18; i++) {
        final x = rng.nextDouble() * 86;
        dot(
          x,
          275 + x * .61 + rng.nextDouble() * 25,
          1 + rng.nextDouble() * 2,
          i % 2 == 1 ? 0xfff8dd74 : 0xff94c879,
        );
      }
      c.restore();
    }
    c.drawOval(
      const Rect.fromLTWH(134, 306, 132, 11),
      Paint()
        ..color = const Color(0x3553763c)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_Meadow old) => false;
}

class _Orbit extends CustomPainter {
  const _Orbit(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size size) {
    final r = size.shortestSide / 2, mid = size.center(Offset.zero);
    c.drawCircle(
      mid,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: .34), color.withValues(alpha: .02)],
        ).createShader(Rect.fromCircle(center: mid, radius: r)),
    );
    final p = Paint()
      ..color = color.withValues(alpha: .46)
      ..strokeWidth = 1.4;
    for (int i = 0; i < 60; i++) {
      final d = Offset.fromDirection(i * math.pi / 30);
      c.drawLine(mid + d * r, mid + d * (r - (i % 5 == 0 ? 7 : 3)), p);
    }
  }

  @override
  bool shouldRepaint(_Orbit old) => false;
}

class _Sun extends CustomPainter {
  const _Sun();
  @override
  void paint(Canvas c, Size size) {
    final p = Paint()
      ..color = const Color(0xffe9794d)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.5;
    const center = Offset(39, 40);
    c.drawArc(
      Rect.fromCircle(center: center, radius: 21),
      math.pi,
      math.pi,
      true,
      p,
    );
    for (int i = 0; i <= 12; i++) {
      final d = Offset.fromDirection(math.pi + i * math.pi / 12);
      c.drawLine(center + d * 26, center + d * (i.isEven ? 36 : 31), p);
    }
    c.drawLine(const Offset(10, 47), const Offset(68, 47), p);
    c.drawLine(const Offset(25, 54), const Offset(53, 54), p);
  }

  @override
  bool shouldRepaint(_Sun old) => false;
}

class _Chart extends CustomPainter {
  _Chart(this.values, this.selected, this.color, this.background, this.line);
  final List<double> values;
  final int selected;
  final Color color, background, line;
  @override
  void paint(Canvas c, Size size) {
    final min = values.reduce(math.min),
        range = math.max(.1, values.reduce(math.max) - min);
    Offset point(int i) => Offset(
      size.width * i / 6,
      size.height - 14 - (size.height - 30) * (values[i] - min) / range,
    );
    final path = Path()..moveTo(0, point(0).dy);
    final p = Paint()..color = line;
    for (int i = 0; i < 4; i++) {
      final y = 16 + (size.height - 30) * i / 3;
      c.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    for (int i = 1; i < 7; i++) {
      final a = point(i - 1), b = point(i), mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    c.drawPath(
      Path.from(path)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: .32), color.withValues(alpha: .01)],
        ).createShader(Offset.zero & size),
    );
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = color
        ..strokeWidth = 3.2,
    );
    for (int i = 0; i < 7; i++) {
      final at = point(i);
      if (i == selected) {
        c.drawCircle(at, 13, p..color = color.withValues(alpha: .18));
        c.drawLine(
          at,
          Offset(at.dx, size.height),
          p..color = color.withValues(alpha: .4),
        );
      }
      c.drawCircle(at, i == selected ? 6 : 4, p..color = color);
      c.drawCircle(at, i == selected ? 3 : 2, p..color = background);
    }
  }

  @override
  bool shouldRepaint(_Chart old) => true;
}
