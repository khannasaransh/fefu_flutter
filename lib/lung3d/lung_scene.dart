import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:lung_model/lung_model.dart';

import '../data/app_state.dart' show CharacterLook;
import '../ui/lung_character.dart';
import 'flow.dart';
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

enum _Kind { anatomy, lobe, pipe, scarf, pleura }

/// Vertices that are shown and hidden together. [part] is null for a whole lobe
/// side, which holds more than one.
typedef _Group = ({
  _Kind kind,
  LungPart? part,
  int side,
  int start,
  int end,
  Uint16List indices,
});

/// Turns the chosen character and the anatomy inside it into sorted, shaded
/// triangles for one frame, and finds the part under a point. Flutter's canvas
/// has no depth test, so triangles are drawn from back to front (ADR-0025).
class LungScene implements Viewpoint {
  LungScene(LungMesh mesh, CharacterLook look) : body = CharacterBody(look) {
    final skins = [
      for (final MapEntry(key: side, value: lobe) in body.lobes.entries)
        (_Kind.lobe, side, lobe),
      (_Kind.pipe, 0, body.pipe),
      if (body.scarf case final scarf?) (_Kind.scarf, 0, scarf),
      for (final MapEntry(key: side, value: lobe) in body.lobes.entries)
        (_Kind.pleura, side, lobe),
    ];
    final count = skins.fold(mesh.vertexCount, (n, s) => n + s.$3.length);
    _position = Float32List(count * 3);
    _normal = Float32List(count * 3);
    _shade = Float32List(count)..fillRange(0, count, 1);
    _mark = Float32List(count);
    _part = Uint8List(count);
    _screen = Float32List(count * 2);
    _depth = Float32List(count);
    _light = Float32List(count * 2);
    _colours = Int32List(count);
    _shade.setAll(0, mesh.shade);
    _mark.setAll(0, mesh.mark);
    _normal.setAll(0, mesh.normals);

    for (final part in LungPart.values) {
      final m = mesh.parts[part]!;
      if (m.start == m.end) continue;
      for (var i = m.start; i < m.end; i++) {
        final p = _fit(
          part,
          mesh.positions[i * 3],
          mesh.positions[i * 3 + 1],
          mesh.positions[i * 3 + 2],
        );
        _position[i * 3] = p.x;
        _position[i * 3 + 1] = p.y;
        _position[i * 3 + 2] = p.z;
        _part[i] = part.index;
        if (part == LungPart.diaphragm && _normal[i * 3 + 1] > 0) {
          // Rounder than it is, so that it does not look flat from the front.
          final x = _normal[i * 3] + p.x * 0.3, y = _normal[i * 3 + 1];
          final z = _normal[i * 3 + 2] + p.z * 0.8;
          final n = sqrt(x * x + y * y + z * z);
          _normal[i * 3] = x / n;
          _normal[i * 3 + 1] = y / n;
          _normal[i * 3 + 2] = z / n;
        }
      }
      _groups.add((
        kind: _Kind.anatomy,
        part: part,
        side: 0,
        start: m.start,
        end: m.end,
        indices: m.indices,
      ));
    }
    var n = mesh.vertexCount;
    for (final (kind, side, skin) in skins) {
      _normal.setAll(n * 3, skin.normals);
      _position.setAll(n * 3, skin.positions);
      if (kind == _Kind.pleura) {
        // A thin skin just outside the lobes.
        for (var i = n * 3; i < (n + skin.length) * 3; i++) {
          _position[i] += _normal[i] * 0.07;
        }
      }
      _groups.add((
        kind: kind,
        part: switch (kind) {
          _Kind.pleura => LungPart.pleura,
          _Kind.lobe => null,
          _ => LungPart.trachea,
        },
        side: side,
        start: n,
        end: n + skin.length,
        indices: Uint16List.fromList([for (final i in skin.triangles) n + i]),
      ));
      for (var i = 0; i < skin.length; i++) {
        _part[n + i] = switch (kind) {
          _Kind.lobe => body.lobeAt(side, i).index,
          _Kind.pleura => LungPart.pleura.index,
          _ => LungPart.trachea.index,
        };
      }
      n += skin.length;
    }
  }

  final CharacterBody body;
  final _groups = <_Group>[];
  late final Float32List _position, _normal, _shade, _mark;
  late final Uint8List _part;
  late final Float32List _screen, _depth, _light;
  late final Int32List _colours;

  static const _buckets = 4096;
  static const _eye = 15.0;
  final _counts = Int32List(_buckets + 1);
  var _bucketOf = Uint16List(0);
  var _candidates = Uint16List(0);
  var _sorted = Uint16List(0);
  var _used = 0;

  Object? _painted;
  var _glass = <LungPart>{};

  var _cy = 1.0, _sy = 0.0, _cp = 1.0, _sp = 0.0, _air = 0.0;
  @override
  var scale = 1.0;
  Spin _spin = (yaw: 0, pitch: 0, zoom: 1, x: 0, y: 0, z: 0);
  Size _size = Size.zero;

  /// Pixels per unit of length for a lung that fills [size].
  static double fit(Size size) => min(size.height / 5.2, size.width / 5.3);

  Point3 _fit(LungPart part, double x, double y, double z) => switch (part) {
    LungPart.heart => (x: x, y: y + body.heartShift, z: z),
    LungPart.diaphragm => body.fitDiaphragm(x, y, z),
    LungPart.larynx ||
    LungPart.trachea ||
    LungPart.cartilageRings => body.fit(x, y, z, within: false),
    _ => body.fit(x, y, z),
  };

  /// Where a point of the anatomy is in this body.
  Point3 inside(Point3 p) => body.fit(p.x, p.y, p.z);

  /// The open top of the drawn windpipe.
  Point3 get mouth => body.mouth;

  /// The middle and the size of a part.
  ({Point3 centre, double height, double width}) box(LungPart part) {
    final low = [9.0, 9.0, 9.0], high = [-9.0, -9.0, -9.0];
    for (final g in _groups) {
      // The drawn windpipe stands in for the real one, but is shorter.
      if (g.kind == _Kind.pipe || g.kind == _Kind.scarf) continue;
      for (var i = g.start; i < g.end; i++) {
        if (_part[i] != part.index) continue;
        for (var j = 0; j < 3; j++) {
          low[j] = min(low[j], _position[i * 3 + j]);
          high[j] = max(high[j], _position[i * 3 + j]);
        }
      }
    }
    return (
      centre: (
        x: (low[0] + high[0]) / 2,
        y: (low[1] + high[1]) / 2,
        z: (low[2] + high[2]) / 2,
      ),
      height: high[1] - low[1],
      width: high[0] - low[0],
    );
  }

  bool _shows(_Group g, LungLayer layer, LungPart? selected) =>
      switch (g.kind) {
        _Kind.lobe => layer != LungLayer.inside,
        _Kind.pipe || _Kind.scarf => layer == LungLayer.solid,
        _Kind.pleura => selected == LungPart.pleura,
        _Kind.anatomy => layer != LungLayer.solid,
      };

  /// Rotates a point; the result is x right, y down, in pixels, and z nearer.
  @override
  (double, double, double) project(double x, double y, double z) {
    // Breathing in widens the lobes and pulls the base down.
    if (y < body.top) {
      x *= 1 + 0.044 * _air;
      z *= 1 + 0.044 * _air;
      y += (y - body.top) * 0.031 * _air;
    }
    final dx = x - _spin.x, dy = y - _spin.y, dz = z - _spin.z;
    final x1 = dx * _cy + dz * _sy, z1 = dz * _cy - dx * _sy;
    final y2 = dy * _cp - z1 * _sp, z2 = z1 * _cp + dy * _sp;
    final s = scale * _eye / max(1.0, _eye - z2);
    return (_size.width / 2 + x1 * s, _size.height / 2 - y2 * s, z2);
  }

  /// How far a direction points towards the viewer, from -1 to 1.
  double facing(double nx, double ny, double nz) =>
      (nz * _cy - nx * _sy) * _cp + ny * _sp;

  @override
  double towards(Point3 at, Point3 normal) {
    final dx = at.x - _spin.x, dy = at.y - _spin.y, dz = at.z - _spin.z;
    final x1 = dx * _cy + dz * _sy, z1 = dz * _cy - dx * _sy;
    final y2 = dy * _cp - z1 * _sp, z2 = z1 * _cp + dy * _sp;
    final n1 = normal.x * _cy + normal.z * _sy;
    final m1 = normal.z * _cy - normal.x * _sy;
    final n2 = normal.y * _cp - m1 * _sp, m2 = m1 * _cp + normal.y * _sp;
    final far = _eye - z2;
    return (m2 * far - n1 * x1 - n2 * y2) / sqrt(far * far + x1 * x1 + y2 * y2);
  }

  /// Draws everything. [breath] is how full of air it is, and [time] goes from 0
  /// to 1 with every breath.
  void draw(
    Canvas canvas,
    Size size, {
    required Spin spin,
    required LungLook look,
    required LungLayer layer,
    LungPart? selected,
    double breath = 0,
    double time = 0,
    double open = 1,
    bool coughing = false,
    LungAir? air,
    LungFlow? flow,
  }) {
    // One lobe alone would be an open shell, so the others stay as glass.
    if (layer == LungLayer.inside && (selected?.isLobe ?? false)) {
      layer = LungLayer.seeThrough;
    }
    _size = size;
    _spin = spin;
    _air = breath;
    scale = fit(size) * spin.zoom;
    _cy = cos(spin.yaw);
    _sy = sin(spin.yaw);
    _cp = cos(spin.pitch);
    _sp = sin(spin.pitch);

    final shown = [
      for (final g in _groups)
        if (_shows(g, layer, selected)) g,
    ];
    // The diaphragm would hide everything from someone looking up from below.
    final fromBelow = facing(0, 1, 0) < 0;
    _glass = {
      LungPart.pleura,
      if (layer != LungLayer.solid)
        for (final p in LungPart.values)
          if (p != selected &&
              (p.isLobe || p == LungPart.diaphragm && fromBelow))
            p,
    };
    final now = (look, selected, layer, spin.yaw, spin.pitch);
    if (_painted != now) {
      _paintVertices(shown, look, layer, selected);
      _painted = now;
    }
    for (final g in shown) {
      _transform(g);
    }
    _sort(shown, size);

    final solid = layer == LungLayer.solid;
    final art = CharacterArt(
      canvas,
      body,
      this,
      mood: look.mood,
      harm: look.harm,
      time: time,
      open: open,
      coughing: coughing,
    );
    final front = _cy * _cp >= 0, below = spin.pitch < -0.35;
    if (solid) {
      _shadow(canvas);
      if (front) art.wings();
      if (below) art.onTop();
      art.forks();
    }
    if (_used > 0) {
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
    if (!solid) {
      flow?.within(canvas, air ?? LungAir.clean, breath, time);
      if (selected == null || selected == LungPart.heart) art.heartFace();
      return;
    }
    // The nearer lobe covers what is on the other one.
    final near = _sy > 0 ? -1 : 1;
    final outline = {
      for (final side in const [-1, 1]) side: _outline(side),
    };
    for (final side in [-near, near]) {
      canvas.save();
      canvas.clipPath(outline[side]!);
      if (side != near && _sy.abs() > 0.05) {
        canvas.clipPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect((Offset.zero & size).inflate(9999))
            ..addPath(outline[near]!, Offset.zero),
        );
      }
      if (selected == null || selected.isLobe) art.skin(side);
      art.face(side);
      canvas.restore();
    }
    art.mouth();
    art.opening();
    if (!below) art.onTop();
    if (!front) art.wings();
    if (air != null) flow?.outside(canvas, air, time);
  }

  void _shadow(Canvas canvas) {
    if (_sp < -0.1) return;
    final (x, y, _) = project(0, body.floor, 0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, y),
        width: 4 * sqrt(_cy * _cy + _sy * _sy * 0.31) * scale,
        height: (0.2 + 1.6 * max(0, _sp - 0.06)) * scale,
      ),
      Paint()
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 0.11 * scale)
        ..color = const Color(0x29382c35),
    );
  }

  /// Around everything that can be seen of one lobe.
  Path _outline(int side) {
    final g = _groups.firstWhere((g) => g.kind == _Kind.lobe && g.side == side);
    final points =
        [
          for (var i = g.start; i < g.end; i += 2)
            Offset(_screen[i * 2], _screen[i * 2 + 1]),
        ]..sort(
          (a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy),
        );
    List<Offset> half(Iterable<Offset> points) {
      final hull = <Offset>[];
      for (final p in points) {
        while (hull.length > 1) {
          final a = hull[hull.length - 2], b = hull.last;
          if ((b.dx - a.dx) * (p.dy - a.dy) > (b.dy - a.dy) * (p.dx - a.dx)) {
            break;
          }
          hull.removeLast();
        }
        hull.add(p);
      }
      return hull;
    }

    return Path()
      ..addPolygon([...half(points), ...half(points.reversed)], true);
  }

  /// A point of the lookup image that is plain white, for skin that already has
  /// its own shading.
  static const _plain = _toonSize - 1.5;

  void _transform(_Group g) {
    final w = _size.width / 2, h = _size.height / 2, up = body.top;
    final wide = 1 + 0.044 * _air, tall = 0.031 * _air;
    final skin = g.kind != _Kind.anatomy && g.kind != _Kind.pleura;
    for (var i = g.start, j = g.start * 3; i < g.end; i++, j += 3) {
      var px = _position[j], py = _position[j + 1], pz = _position[j + 2];
      if (py < up) {
        px *= wide;
        pz *= wide;
        py += (py - up) * tall;
      }
      final dx = px - _spin.x, dy = py - _spin.y, dz = pz - _spin.z;
      final x1 = dx * _cy + dz * _sy, z1 = dz * _cy - dx * _sy;
      final y2 = dy * _cp - z1 * _sp, z2 = z1 * _cp + dy * _sp;
      final s = scale * _eye / max(1.0, _eye - z2);
      _screen[i * 2] = w + x1 * s;
      _screen[i * 2 + 1] = h - y2 * s;
      _depth[i] = z2;

      final glass = _glass.contains(LungPart.values[_part[i]]);
      if (skin && !glass) {
        _light[i * 2] = _plain;
        _light[i * 2 + 1] = _plain;
        continue;
      }
      final nx = _normal[j], ny = _normal[j + 1], nz = _normal[j + 2];
      final n1 = nx * _cy + nz * _sy, m1 = nz * _cy - nx * _sy;
      final n2 = ny * _cp - m1 * _sp, m2 = m1 * _cp + ny * _sp;
      // Light from the upper left, a little in front.
      final lit = -0.42 * n1 + 0.60 * n2 + 0.68 * m2;
      final u = (lit * 0.5 + 0.5) * (0.35 + 0.65 * _shade[i]);
      _light[i * 2] = 1 + u * (_toonSize - 2);
      _light[i * 2 + 1] =
          (glass ? _toonSize + 1.0 : 1.0) + (m2 < 0 ? 0 : m2) * (_toonSize - 2);
    }
  }

  /// Keeps the triangles that face the viewer and orders them by depth.
  void _sort(List<_Group> shown, Size size) {
    var most = 0;
    for (final g in shown) {
      most += g.indices.length ~/ 3;
    }
    if (_bucketOf.length < most) {
      _bucketOf = Uint16List(most);
      _candidates = Uint16List(most * 3);
      _sorted = Uint16List(most * 3);
    }
    _counts.fillRange(0, _counts.length, 0);
    var n = 0;
    final s = _screen;
    for (final g in shown) {
      final index = g.indices;
      // As in the drawing, the lobes are in front of the pipe between them.
      final forward = g.kind == _Kind.pipe ? -0.55 * _cp : 0.0;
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
        final part = LungPart.values[_part[a]];
        if (part == LungPart.pleura) continue;
        if (!_glass.contains(part)) return part;
        glass ??= part;
      }
    }
    return glass;
  }

  // ------------------------------------------------------------- colours

  void _paintVertices(
    List<_Group> shown,
    LungLook look,
    LungLayer layer,
    LungPart? selected,
  ) {
    const dimmed = Color(0xFF9AA5A8);
    for (final g in shown) {
      final skin = g.kind == _Kind.lobe
          ? body.skinTones(g.side, harm: look.harm, mood: look.mood)
          : null;
      final glass = body.glass(g.side, look.harm);
      for (var i = g.start, j = g.start * 3; i < g.end; i++, j += 3) {
        final part = LungPart.values[_part[i]];
        final dim = selected == null
            ? 0.0
            : g.kind == _Kind.lobe && selected.isLobe
            ? 1 - body.belongs(g.side, i - g.start, selected)
            : selected == part
            ? 0.0
            : 1.0;
        final Color c;
        var alpha = 1.0;
        if (g.kind == _Kind.anatomy || g.kind == _Kind.pleura) {
          c = _tissue(part, _mark[i], look);
          if (g.kind == _Kind.pleura) alpha = 0.75;
          if (dim > 0) alpha = 0.45;
        } else if (_glass.contains(part)) {
          c = glass;
        } else {
          final nx = _normal[j], ny = _normal[j + 1], nz = _normal[j + 2];
          final right = nx * _cy + nz * _sy, m1 = nz * _cy - nx * _sy;
          final up = ny * _cp - m1 * _sp, front = m1 * _cp + ny * _sp;
          // Round the back, so never seen.
          if (front < -0.35) continue;
          final at = i - g.start;
          c = Color(
            skin != null
                ? skin(at, right, -up, front)
                : body.pipeTone(
                    at,
                    right,
                    look.harm,
                    wrap: g.kind == _Kind.scarf,
                  ),
          );
        }
        _colours[i] = (dim > 0 ? Color.lerp(c, dimmed, 0.62 * dim)! : c)
            .withValues(alpha: alpha)
            .toARGB32();
      }
    }
  }

  Color _tissue(LungPart part, double mark, LungLook look) {
    final harm = Curves.easeIn.transform(look.harm.clamp(0, 1));
    Color worn(Color healthy, int damaged) =>
        Color.lerp(healthy, Color(damaged), harm)!;
    switch (part.tissue) {
      case Tissue.lobe:
        return body.sac;
      case Tissue.airway:
        final c = worn(body.airway, 0xFF8F7468);
        return look.sick ? Color.lerp(c, const Color(0xFFC9CF6A), 0.5)! : c;
      case Tissue.alveolus:
        return worn(body.sac, 0xFF7D737A);
      case Tissue.cartilage:
        return worn(const Color(0xFFEAF6F8), 0xFFC9C6B4);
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
    const lit = Color(0xFFF6F2F3), ink = Color(0xFF8A5F78);
    for (var y = 0; y < _toonSize; y++) {
      for (var x = 0; x < _toonSize; x++) {
        final u = x / (_toonSize - 1), v = y / (_toonSize - 1);
        var c = Color.lerp(shadow, middle, step(0.42, 0.30, u))!;
        c = Color.lerp(c, lit, step(0.66, 0.30, u))!;
        c = Color.lerp(c, Colors.white, step(0.93, 0.05, u))!;
        c = Color.lerp(ink, c, step(0.22, 0.26, v))!;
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
