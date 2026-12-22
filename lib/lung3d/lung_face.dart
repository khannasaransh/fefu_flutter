import 'dart:math';

import 'package:flutter/material.dart';
import 'package:lung_model/lung_model.dart';

import 'lung_scene.dart';

const _ink = Color(0xFF3A2027);

typedef _Spot = ({
  double x,
  double y,
  double z,
  double nx,
  double ny,
  double nz,
});

/// Draws the face onto the front of the lungs, so that it turns with them and
/// disappears when they face away. Mood shows here (ADR-0013).
class LungFace {
  LungFace(LungScene scene)
    : _eyes = [_front(scene, -0.50, 0.46), _front(scene, 0.50, 0.46)],
      _mouth = (x: 0, y: 0.22, z: 0.93, nx: 0, ny: 0, nz: 1);

  final List<_Spot> _eyes;
  final _Spot _mouth;

  /// The frontmost point of the lobes near ([x], [y]).
  static _Spot _front(LungScene scene, double x, double y) {
    final p = scene.mesh.positions, n = scene.mesh.normals;
    var best = -1;
    for (final MapEntry(key: part, value: m) in scene.mesh.parts.entries) {
      if (!part.isLobe) continue;
      for (var i = m.start; i < m.end; i++) {
        final dx = p[i * 3] - x, dy = p[i * 3 + 1] - y;
        if (dx * dx + dy * dy > 0.01) continue;
        if (best < 0 || p[i * 3 + 2] > p[best * 3 + 2]) best = i;
      }
    }
    return (
      x: x,
      y: y,
      z: p[best * 3 + 2],
      nx: n[best * 3],
      ny: n[best * 3 + 1],
      nz: n[best * 3 + 2],
    );
  }

  void draw(Canvas canvas, LungScene scene, Mood mood, {double breath = 0}) {
    for (final (i, eye) in _eyes.indexed) {
      _on(canvas, scene, eye, breath, (c) => _eye(c, mood, i == 0 ? -1 : 1));
    }
    _on(canvas, scene, _mouth, breath, (c) => _drawMouth(c, mood));
  }

  /// Draws on the surface at [at], where 100 units are one length of the mesh.
  void _on(
    Canvas canvas,
    LungScene scene,
    _Spot at,
    double breath,
    void Function(Canvas) paint,
  ) {
    final facing = scene.facing(at.nx, at.ny, at.nz);
    final visible = ((facing - 0.15) / 0.2).clamp(0.0, 1.0);
    if (visible == 0) return;
    final wide = 1 + 0.035 * breath;
    final x = at.x * wide, z = at.z * wide + 0.01;
    final o = scene.project(x, at.y, z);
    // Two directions along the surface.
    final flat = sqrt(at.nx * at.nx + at.nz * at.nz);
    final rx = at.nz / flat, rz = -at.nx / flat;
    final ux = -at.ny * at.nx / flat, uz = -at.ny * at.nz / flat;
    const e = 0.01;
    final r = scene.project(x + rx * e, at.y, z + rz * e);
    final u = scene.project(x + ux * e, at.y + flat * e, z + uz * e);
    canvas.save();
    canvas.transform(
      Matrix4(
        (r.$1 - o.$1),
        (r.$2 - o.$2),
        0,
        0, //
        (o.$1 - u.$1),
        (o.$2 - u.$2),
        0,
        0,
        0,
        0,
        1,
        0,
        o.$1,
        o.$2,
        0,
        1,
      ).storage,
    );
    if (visible < 1) {
      canvas.saveLayer(
        const Rect.fromLTRB(-40, -40, 40, 40),
        Paint()..color = Colors.black.withValues(alpha: visible),
      );
    }
    paint(canvas);
    if (visible < 1) canvas.restore();
    canvas.restore();
  }

  Paint get _line => Paint()
    ..color = _ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4.5
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  Paint get _solid => Paint()..color = _ink;

  void _eye(Canvas c, Mood mood, double side) {
    // Rosy cheek.
    if (mood == Mood.happy || mood == Mood.content) {
      c.drawOval(
        Rect.fromCenter(center: Offset(side * 8, 24), width: 24, height: 13),
        Paint()..color = const Color(0x55E8385C),
      );
    }
    if (mood == Mood.happy) {
      c.drawArc(
        Rect.fromCenter(center: const Offset(0, 4), width: 28, height: 28),
        pi,
        pi,
        false,
        _line,
      );
      return;
    }
    const white = Rect.fromLTRB(-13, -16, 13, 16);
    c.drawOval(white.inflate(3), _solid);
    c.drawOval(white, Paint()..color = Colors.white);
    final look = mood == Mood.sad ? const Offset(0, 5) : const Offset(0, 1);
    c.drawOval(
      Rect.fromCenter(
        center: look - Offset(side * 2, 0),
        width: 17,
        height: 21,
      ),
      _solid,
    );
    c.drawCircle(
      look + Offset(3 - side * 2, -5),
      3.4,
      Paint()..color = Colors.white,
    );
    if (mood == Mood.critical || mood == Mood.sick) {
      // Heavy eyelids.
      c.save();
      c.clipPath(Path()..addOval(white.inflate(3)));
      c.drawRect(
        const Rect.fromLTRB(-20, -20, 20, -1),
        Paint()..color = const Color(0xFFB08A92),
      );
      c.drawLine(const Offset(-20, -1), const Offset(20, -1), _line);
      c.restore();
    }
    if (mood != Mood.content) {
      // Worried brows, higher in the middle.
      c.drawLine(Offset(side * 15, -23), Offset(-side * 11, -30), _line);
    }
  }

  void _drawMouth(Canvas c, Mood mood) {
    final p = Path();
    switch (mood) {
      case Mood.happy:
        p
          ..moveTo(-20, -6)
          ..quadraticBezierTo(0, -1, 20, -6)
          ..quadraticBezierTo(16, 17, 0, 17)
          ..quadraticBezierTo(-16, 17, -20, -6)
          ..close();
        c.drawPath(p, _solid);
        c.save();
        c.clipPath(p);
        c.drawOval(
          Rect.fromCenter(center: const Offset(0, 17), width: 24, height: 16),
          Paint()..color = const Color(0xFFF2637E),
        );
        c.restore();
      case Mood.content:
        p
          ..moveTo(-15, -2)
          ..quadraticBezierTo(0, 12, 15, -2);
      case Mood.uneasy:
        p
          ..moveTo(-16, 2)
          ..quadraticBezierTo(-8, -6, 0, 2)
          ..quadraticBezierTo(8, 10, 16, 2);
      case Mood.sad:
        p
          ..moveTo(-15, 8)
          ..quadraticBezierTo(0, -7, 15, 8);
      case Mood.sick || Mood.critical:
        c.drawOval(
          Rect.fromCenter(center: const Offset(0, 2), width: 20, height: 15),
          _solid,
        );
        return;
    }
    c.drawPath(p, _line);
  }
}
