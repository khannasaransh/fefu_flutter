import 'dart:math';

import 'package:flutter/material.dart';

import '../ui/lung_character.dart' show Point3;
import 'airways.dart';
import 'lung_scene.dart';

/// What the lung is breathing in the 3D view.
enum LungAir {
  clean(Color(0xffbdf0ff), Color(0xff4fb8e8)),
  dirty(Color(0xffd9b27c), Color(0xff8a6236)),
  smoke(Color(0xffa39ba3), Color(0xff4b434d));

  const LungAir(this.light, this.dark);
  final Color light, dark;
}

/// Air that goes in and out with every breath, and blood that never stops.
/// Drawn as dots over the lung, so that what the parts are for can be seen.
class LungFlow {
  LungFlow(this.scene) {
    final trunk = [for (final p in windpipe) (x: p.x, y: p.y, z: p.z)];
    for (final l in lobarTree) {
      for (final end in l.segments) {
        final way = [...trunk, ...l.path, end];
        _air.add(_measured(way.map(scene.inside)));
        // Blood to the lung on one side of the airway, and back on the other.
        const heart = (x: 0.14, y: -0.35, z: 0.40);
        final main = mainBronchi[l.path.first.x < 0 ? 0 : 1];
        final hilum = [if (l.path.first != main) main, ...l.path, end];
        final blood = [
          (x: 0.10, y: 0.42, z: 0.22),
          (x: main.x * 0.55, y: 0.47, z: 0.12),
          for (final p in hilum) (x: p.x + 0.02, y: p.y + 0.07, z: p.z + 0.08),
        ];
        final back = [
          (x: main.x.sign * 0.02, y: -0.36, z: 0.2),
          (x: main.x * 0.6, y: 0.02, z: -0.02),
          for (final p in hilum) (x: p.x - 0.02, y: p.y - 0.08, z: p.z - 0.07),
        ];
        _blood.add((
          to: _measured([heart, ...blood].map(scene.inside)),
          back: _measured([heart, ...back].map(scene.inside)),
        ));
      }
    }
  }
  final LungScene scene;
  final _air = <_Way>[];
  final _blood = <({_Way to, _Way back})>[];

  static _Way _measured(Iterable<Point3> points) {
    final p = points.toList(), at = [0.0];
    for (var i = 1; i < p.length; i++) {
      final dx = p[i].x - p[i - 1].x, dy = p[i].y - p[i - 1].y;
      final dz = p[i].z - p[i - 1].z;
      at.add(at.last + sqrt(dx * dx + dy * dy + dz * dz));
    }
    return (points: p, at: at);
  }

  static Point3 _along(_Way way, double k) {
    final d = k * way.at.last;
    var i = 1;
    while (i < way.at.length - 1 && way.at[i] < d) {
      i++;
    }
    final t = (d - way.at[i - 1]) / (way.at[i] - way.at[i - 1]);
    final a = way.points[i - 1], b = way.points[i];
    return (
      x: a.x + (b.x - a.x) * t,
      y: a.y + (b.y - a.y) * t,
      z: a.z + (b.z - a.z) * t,
    );
  }

  final _paint = Paint();
  void _dot(Canvas canvas, Point3 p, double size, Color light, Color dark) {
    final (x, y, _) = scene.project(p.x, p.y, p.z);
    final r = size * scene.scale;
    canvas.drawCircle(Offset(x, y), r, _paint..color = dark);
    canvas.drawCircle(
      Offset(x - r * 0.18, y - r * 0.2),
      r * 0.62,
      _paint..color = light,
    );
  }

  /// Inside the lung. [full] is how full of air it is and [time] goes from 0 to
  /// 1 with every breath.
  void within(Canvas canvas, LungAir air, double full, double time) {
    for (var i = 0; i < _blood.length * 3; i++) {
      final way = _blood[i % _blood.length];
      final k = (time + i * 0.618) % 1;
      final fade = min(1.0, min(k, 1 - k) * 9);
      _dot(
        canvas,
        _along(way.to, k),
        0.032 * fade,
        const Color(0xffa9c4ff),
        const Color(0xff3f6ae0),
      );
      _dot(
        canvas,
        _along(way.back, 1 - k),
        0.032 * fade,
        const Color(0xffff9d9d),
        const Color(0xffd92f3f),
      );
    }
    for (var i = 0; i < _air.length * 4; i++) {
      // Each keeps its place in the row, and the whole row moves in and out.
      final k = (i * 0.618) % 1 * 0.62 + full * 0.38;
      final size = 0.034 * (0.7 + (i * 0.37) % 1 * 0.6);
      final p = _along(_air[i % _air.length], k);
      // Spread over the width of the airway, which narrows on the way down.
      final a = i * i * 1.7, wide = 0.13 * (1 - k * 0.8);
      _dot(
        canvas,
        (x: p.x + cos(a) * wide, y: p.y, z: p.z + sin(a) * wide),
        size,
        air.light,
        air.dark,
      );
    }
    if (air == LungAir.clean) return;
    // Some of what is in dirty air stays behind.
    final random = Random(5);
    for (var i = 0; i < (air == LungAir.smoke ? 90 : 45); i++) {
      final p = _along(
        _air[i % _air.length],
        0.55 + 0.45 * sqrt(random.nextDouble()),
      );
      double near() => (random.nextDouble() - 0.5) * 0.24;
      _dot(
        canvas,
        (x: p.x + near(), y: p.y + near(), z: p.z + near()),
        0.012 + random.nextDouble() * 0.016,
        air.dark,
        Color.lerp(air.dark, Colors.black, 0.35)!,
      );
    }
  }

  /// In front of the lung, on its way into the windpipe. Breathing out sends it
  /// off again.
  void outside(Canvas canvas, LungAir air, double time) {
    final inhaling = time < 0.5;
    final t = inhaling ? time * 2 : time * 2 - 1;
    final o = scene.mouth;
    final random = Random(9);
    for (var i = 0; i < 22; i++) {
      final angle = (random.nextDouble() - 0.5) * 2.9;
      final late = random.nextDouble() * 0.45;
      final reach = 0.8 + random.nextDouble() * 1.2;
      final size = 0.6 + random.nextDouble() * 0.8;
      final k = ((t - late) / 0.55).clamp(0.0, 1.0);
      if (k == 0 || k == 1) continue;
      final far = inhaling ? 1 - k * k : 1 - (1 - k) * (1 - k);
      final x = o.x + sin(angle) * reach * far;
      final y = o.y + cos(angle) * reach * far * 0.3 + 0.04;
      final z = o.z + (random.nextDouble() - 0.3) * 0.6 * far;
      final seen = min(1.0, min(k, 1 - k) * 5);
      if (air == LungAir.smoke) {
        final (px, py, _) = scene.project(x, y, z);
        canvas.drawCircle(
          Offset(px, py),
          0.15 * size * (0.4 + far) * scene.scale,
          Paint()
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 0.04 * scene.scale)
            ..color = air.dark.withValues(alpha: 0.34 * seen),
        );
      } else {
        _dot(
          canvas,
          (x: x, y: y, z: z),
          0.06 * size,
          air.light.withValues(alpha: seen),
          air.dark.withValues(alpha: seen),
        );
      }
    }
  }
}

typedef _Way = ({List<Point3> points, List<double> at});
