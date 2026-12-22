import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:lung_model/lung_model.dart';

import 'lung_mesh.dart';
import 'parts.dart';

/// How the lobes are drawn.
enum LungLayer { solid, seeThrough, inside }

/// How the lung's condition shows on its body.
class LungLook {
  const LungLook({required this.harm, required this.mood});

  /// 0 for full health, 1 for none.
  final double harm;
  final Mood mood;

  bool get sick => mood == Mood.sick;

  @override
  bool operator ==(Object other) =>
      other is LungLook && other.harm == harm && other.mood == mood;
  @override
  int get hashCode => Object.hash(harm, mood);
}

typedef Spin = ({
  double yaw,
  double pitch,
  double zoom,
  double x,
  double y,
  double z,
});

/// Turns the mesh into sorted, shaded triangles for one frame, and finds the
/// part under a point. Flutter's canvas has no depth test, so triangles are
/// drawn from back to front (ADR-0025).
class LungScene {
  LungScene(this.mesh)
    : _screen = Float32List(mesh.vertexCount * 2),
      _depth = Float32List(mesh.vertexCount),
      _light = Float32List(mesh.vertexCount * 2),
      _colours = Int32List(mesh.vertexCount);

  final LungMesh mesh;
  final Float32List _screen;
  final Float32List _depth;
  final Float32List _light;
  final Int32List _colours;

  static const _buckets = 4096;
  static const _eye = 10.0;
  final _counts = Int32List(_buckets + 1);
  var _bucketOf = Uint16List(0);
  var _candidates = Uint16List(0);
  var _sorted = Uint16List(0);
  var _used = 0;

  (LungLook, LungPart?, LungLayer)? _painted;
  var _glass = <LungPart>{};

  late double _cy, _sy, _cp, _sp, _scale;
  late Spin _spin;
  late Size _size;

  /// Pixels per unit of length for a lung that fills [size].
  static double fit(Size size) => min(size.height / 5.3, size.width / 4.5);

  bool _shows(LungPart part, LungLayer layer, LungPart? selected) {
    if (part == LungPart.pleura) return selected == part;
    if (part == selected) return true;
    return switch (layer) {
      LungLayer.solid => part.isOutside,
      LungLayer.seeThrough => true,
      LungLayer.inside => !part.isLobe,
    };
  }

  /// Rotates a point; the result is x right, y down, in pixels, and z nearer.
  (double, double, double) project(double x, double y, double z) {
    final dx = x - _spin.x, dy = y - _spin.y, dz = z - _spin.z;
    final x1 = dx * _cy + dz * _sy, z1 = dz * _cy - dx * _sy;
    final y2 = dy * _cp - z1 * _sp, z2 = z1 * _cp + dy * _sp;
    final s = _scale * _eye / max(1.0, _eye - z2);
    return (_size.width / 2 + x1 * s, _size.height / 2 - y2 * s, z2);
  }

  /// How far a direction points towards the viewer, from -1 to 1.
  double facing(double nx, double ny, double nz) =>
      (nz * _cy - nx * _sy) * _cp + ny * _sp;

  void draw(
    Canvas canvas,
    Size size, {
    required Spin spin,
    required LungLook look,
    required LungLayer layer,
    LungPart? selected,
    double breath = 0,
  }) {
    _size = size;
    _spin = spin;
    _scale = fit(size) * spin.zoom;
    _cy = cos(spin.yaw);
    _sy = sin(spin.yaw);
    _cp = cos(spin.pitch);
    _sp = sin(spin.pitch);

    final shown = [
      for (final p in LungPart.values)
        if (_shows(p, layer, selected)) p,
    ];
    if (_painted != (look, selected, layer)) {
      _paintVertices(look, layer, selected);
      _painted = (look, selected, layer);
    }
    // The diaphragm would hide everything from someone looking up from below.
    final fromBelow = facing(0, 1, 0) < 0;
    _glass = {
      LungPart.pleura,
      if (layer != LungLayer.solid)
        for (final p in shown)
          if (p != selected &&
              (p.isLobe || p == LungPart.diaphragm && fromBelow))
            p,
    };
    for (final p in shown) {
      _transform(mesh.parts[p]!, _glass.contains(p), breath);
    }
    _sort(shown, size);
    if (_used == 0) return;
    final vertices = ui.Vertices.raw(
      VertexMode.triangles,
      _screen,
      textureCoordinates: _light,
      colors: _colours,
      indices: Uint16List.sublistView(_sorted, 0, _used * 3),
    );
    canvas.drawVertices(vertices, BlendMode.modulate, _toon);
    vertices.dispose();
  }

  void _transform(PartMesh part, bool glass, double breath) {
    final position = mesh.positions, normal = mesh.normals;
    final wide = 1 + 0.035 * breath, w = _size.width / 2, h = _size.height / 2;
    final top = glass ? _toonSize + 1.0 : 1.0;
    for (var i = part.start, j = part.start * 3; i < part.end; i++, j += 3) {
      // Breathing in widens the chest and pulls the base down.
      final y0 = position[j + 1];
      final dx = position[j] * wide - _spin.x;
      final dy = (y0 < 0.6 ? y0 + (y0 - 0.6) * 0.04 * breath : y0) - _spin.y;
      final dz = position[j + 2] * wide - _spin.z;
      final x1 = dx * _cy + dz * _sy, z1 = dz * _cy - dx * _sy;
      final y2 = dy * _cp - z1 * _sp, z2 = z1 * _cp + dy * _sp;
      final s = _scale * _eye / max(1.0, _eye - z2);
      _screen[i * 2] = w + x1 * s;
      _screen[i * 2 + 1] = h - y2 * s;
      _depth[i] = z2;

      final nx = normal[j], ny = normal[j + 1], nz = normal[j + 2];
      final n1 = nx * _cy + nz * _sy, m1 = nz * _cy - nx * _sy;
      final n2 = ny * _cp - m1 * _sp, m2 = m1 * _cp + ny * _sp;
      // Light from the upper left, a little in front.
      final lit = -0.42 * n1 + 0.60 * n2 + 0.68 * m2;
      final u = (lit * 0.5 + 0.5) * (0.35 + 0.65 * mesh.shade[i]);
      _light[i * 2] = 1 + u * (_toonSize - 2);
      _light[i * 2 + 1] = top + (m2 < 0 ? 0 : m2) * (_toonSize - 2);
    }
  }

  /// Keeps the triangles that face the viewer and orders them by depth.
  void _sort(List<LungPart> shown, Size size) {
    var most = 0;
    for (final p in shown) {
      most += mesh.parts[p]!.indices.length ~/ 3;
    }
    if (_bucketOf.length < most) {
      _bucketOf = Uint16List(most);
      _candidates = Uint16List(most * 3);
      _sorted = Uint16List(most * 3);
    }
    _counts.fillRange(0, _counts.length, 0);
    // Touching lobes are too close to order by depth alone. The fissures
    // between them are planes, so the lobe on the viewer's side goes in front.
    final aboveOblique = facing(0, 0.76, 0.65) > 0 ? 0.08 : -0.08;
    final aboveHorizontal = facing(0, 1, 0) > 0 ? 0.04 : -0.04;
    double nudge(LungPart p) => switch (p) {
      LungPart.leftUpperLobe || LungPart.lingula => aboveOblique,
      LungPart.rightUpperLobe => aboveOblique + aboveHorizontal,
      LungPart.rightMiddleLobe => aboveOblique - aboveHorizontal,
      LungPart.leftLowerLobe || LungPart.rightLowerLobe => -aboveOblique,
      _ => 0,
    };
    var n = 0;
    final s = _screen;
    for (final p in shown) {
      final index = mesh.parts[p]!.indices, forward = nudge(p);
      for (var i = 0; i < index.length; i += 3) {
        final a = index[i], b = index[i + 1], c = index[i + 2];
        final ax = s[a * 2], ay = s[a * 2 + 1];
        final bx = s[b * 2], by = s[b * 2 + 1];
        final cx = s[c * 2], cy = s[c * 2 + 1];
        if ((bx - ax) * (cy - ay) - (by - ay) * (cx - ax) >= 0) continue;
        if (ax < 0 && bx < 0 && cx < 0 ||
            ay < 0 && by < 0 && cy < 0 ||
            ax > size.width && bx > size.width && cx > size.width ||
            ay > size.height && by > size.height && cy > size.height) {
          continue;
        }
        final z = (_depth[a] + _depth[b] + _depth[c]) / 3 + forward;
        final k = ((z + 6) * (_buckets / 12)).toInt().clamp(0, _buckets - 1);
        _bucketOf[n] = k;
        _counts[k + 1]++;
        _candidates[n * 3] = a;
        _candidates[n * 3 + 1] = b;
        _candidates[n * 3 + 2] = c;
        n++;
      }
    }
    for (var k = 1; k <= _buckets; k++) {
      _counts[k] += _counts[k - 1];
    }
    for (var i = 0; i < n; i++) {
      final to = _counts[_bucketOf[i]]++ * 3;
      _sorted[to] = _candidates[i * 3];
      _sorted[to + 1] = _candidates[i * 3 + 1];
      _sorted[to + 2] = _candidates[i * 3 + 2];
    }
    _used = n;
  }

  LungPart _partOf(int vertex) =>
      LungPart.values.lastWhere((p) => mesh.parts[p]!.start <= vertex);

  /// The part drawn at [at] in the last frame. Glass is looked through first.
  LungPart? partAt(Offset at) {
    LungPart? glass;
    // Thin vessels are hard to hit, so look a little around the point too.
    for (final nudge in const [
      Offset.zero, Offset(7, 0), Offset(-7, 0), Offset(0, 7), Offset(0, -7), //
    ]) {
      final x = at.dx + nudge.dx, y = at.dy + nudge.dy;
      double side(int a, int b) =>
          (_screen[b * 2] - _screen[a * 2]) * (y - _screen[a * 2 + 1]) -
          (_screen[b * 2 + 1] - _screen[a * 2 + 1]) * (x - _screen[a * 2]);
      for (var i = (_used - 1) * 3; i >= 0; i -= 3) {
        final a = _sorted[i], b = _sorted[i + 1], c = _sorted[i + 2];
        if (side(a, b) > 0 || side(b, c) > 0 || side(c, a) > 0) continue;
        final part = _partOf(a);
        if (part == LungPart.pleura) continue;
        if (!_glass.contains(part)) return part;
        glass ??= part;
      }
    }
    return glass;
  }

  // ------------------------------------------------------------- colours

  void _paintVertices(LungLook look, LungLayer layer, LungPart? selected) {
    for (final part in LungPart.values) {
      final m = mesh.parts[part]!;
      final dim = selected != null && selected != part;
      for (var i = m.start; i < m.end; i++) {
        var c = _tissue(part, mesh.mark[i], look);
        if (dim) c = Color.lerp(c, const Color(0xFF9AA5A8), 0.62)!;
        final alpha = part == LungPart.pleura
            ? 0.75
            : dim && !part.isLobe
            ? 0.45
            : 1.0;
        _colours[i] = c.withValues(alpha: alpha).toARGB32();
      }
    }
  }

  static Color _tissue(LungPart part, double mark, LungLook look) {
    final harm = Curves.easeIn.transform(look.harm.clamp(0, 1));
    Color worn(int healthy, int damaged, [double most = 1]) =>
        Color.lerp(Color(healthy), Color(damaged), harm * most)!;
    switch (part.tissue) {
      case Tissue.lobe:
        // Neighbouring lobes differ a little, so that they read as separate.
        final healthy = switch (part) {
          LungPart.rightLowerLobe || LungPart.leftLowerLobe => 0xFFF98BA3,
          LungPart.rightMiddleLobe => 0xFFFFAFB2,
          _ => 0xFFFF9DAE,
        };
        var c = worn(healthy, 0xFF938A8E);
        if (look.sick) c = Color.lerp(c, const Color(0xFFE0A070), 0.45)!;
        final tar = ((look.harm * 1.2 - mark) / 0.2).clamp(0.0, 1.0);
        return Color.lerp(c, const Color(0xFF4A3D42), tar * 0.75)!;
      case Tissue.airway:
        final c = worn(0xFFFFD9C4, 0xFFB98472);
        return look.sick ? Color.lerp(c, const Color(0xFFC9CF6A), 0.5)! : c;
      case Tissue.alveolus:
        return worn(0xFFFFB3C4, 0xFF8C7F86);
      case Tissue.cartilage:
        return worn(0xFFEAF6F8, 0xFFC9C6B4);
      case Tissue.capillary:
        return Color.lerp(
          const Color(0xFF4C7DF0),
          const Color(0xFFF04A50),
          mark,
        )!;
      case Tissue.artery:
        return const Color(0xFF6C9BFF);
      case Tissue.vein:
        return const Color(0xFFFF6464);
      case Tissue.node:
        return const Color(0xFFA6DC8F);
      case Tissue.pleura:
        return const Color(0xFF9FDCF5);
      case Tissue.muscle:
        return Color.lerp(
          const Color(0xFFD9736B),
          const Color(0xFFF0A08F),
          mark,
        )!;
      case Tissue.heart:
        return const Color(0xFFEF4A60);
    }
  }

  // --------------------------------------------------------- toon shading

  static const _toonSize = 64;

  /// Looked up by how lit a point is (across) and how squarely it faces the
  /// viewer (down). The upper half is solid, the lower half is glass.
  static final Paint _toon = () {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    double step(double at, double soft, double v) =>
        ((v - at) / soft + 0.5).clamp(0.0, 1.0);
    const shadow = Color(0xFFA07C9E), middle = Color(0xFFD9C3D0);
    const lit = Color(0xFFF1EDEE), ink = Color(0xFF4B2A3C);
    for (var y = 0; y < _toonSize; y++) {
      for (var x = 0; x < _toonSize; x++) {
        final u = x / (_toonSize - 1), v = y / (_toonSize - 1);
        var c = Color.lerp(shadow, middle, step(0.42, 0.10, u))!;
        c = Color.lerp(c, lit, step(0.66, 0.08, u))!;
        c = Color.lerp(c, Colors.white, step(0.93, 0.04, u))!;
        c = Color.lerp(ink, c, step(0.24, 0.14, v))!;
        final cell = Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1);
        canvas.drawRect(cell, Paint()..color = c);
        final rim = 0.10 + 0.55 * pow(1 - v, 2.2) + 0.30 * step(0.94, 0.04, u);
        canvas.drawRect(
          cell.translate(0, _toonSize.toDouble()),
          Paint()..color = Colors.white.withValues(alpha: rim.clamp(0, 1)),
        );
      }
    }
    final image = recorder.endRecording().toImageSync(_toonSize, _toonSize * 2);
    return Paint()
      ..shader = ui.ImageShader(
        image,
        TileMode.clamp,
        TileMode.clamp,
        Matrix4.identity().storage,
        filterQuality: FilterQuality.low,
      );
  }();
}
