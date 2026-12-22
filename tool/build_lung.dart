// Sculpts the 3D lung and writes assets/lung.bin (ADR-0025).
//
//   dart run tool/build_lung.dart
//
// Axes: x to the viewer's right (the body's left), y up, z towards the viewer.
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:airapp_flutter/lung3d/parts.dart';

typedef Field = double Function(V p);

class V {
  const V(this.x, this.y, this.z);
  final double x, y, z;
  V operator +(V o) => V(x + o.x, y + o.y, z + o.z);
  V operator -(V o) => V(x - o.x, y - o.y, z - o.z);
  V operator *(double k) => V(x * k, y * k, z * k);
  double dot(V o) => x * o.x + y * o.y + z * o.z;
  V cross(V o) => V(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get length => sqrt(dot(this));
  V get unit => length < 1e-9 ? const V(0, 1, 0) : this * (1 / length);
}

final random = Random(7);

// ---------------------------------------------------------------- shapes

double smoothMax(double a, double b, double k) {
  final h = max(k - (a - b).abs(), 0.0);
  return max(a, b) + h * h / (4 * k);
}

double smoothMin(double a, double b, double k) => -smoothMax(-a, -b, k);

double smoothStep(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

const heartCentre = V(0.26, -0.72, 0.42);

double heart(V p) {
  final q = p - heartCentre;
  // Tilted, with the tip pointing down to the body's left.
  final along = q.dot(const V(0.55, -0.78, 0.3).unit);
  final off = (q - const V(0.55, -0.78, 0.3).unit * along).length;
  final body =
      sqrt(pow(along / 0.60, 2) + pow(off / (0.40 - 0.10 * along), 2)) * 0.42 -
      0.42;
  final ear = (p - const V(-0.04, -0.40, 0.40)).length - 0.23;
  final other = (p - const V(0.42, -0.40, 0.36)).length - 0.17;
  return smoothMin(smoothMin(body, ear, 0.10), other, 0.08);
}

/// One whole lung, before it is divided. [side] is 1 for the body's left.
double lung(double side, V p) {
  const bottom = -1.75, top = 1.72;
  final x = p.x * side;
  // The front edges lean towards each other.
  final lean = 0.26 * smoothStep(0.0, 0.7, p.z);
  final t = (p.y - bottom) / (top - bottom);
  final left = side > 0;
  final centre = 0.90 - 0.20 * max(0, t);
  final halfWidth = left ? 0.97 : 1.03;
  final u = ((x + lean - centre) / halfWidth).abs(), v = (p.z / 1.02).abs();
  final around = pow(pow(u, 2.25) + pow(v, 2.25), 1 / 2.25) as double;
  final k = t <= 0.12
      ? 1 - pow((0.12 - t) * 3.4, 2)
      : 1 - pow((t - 0.12) / 0.88, 2.1);
  final allowed = k >= 0 ? sqrt(k) : -sqrt(-k);
  var d = (around - allowed) * 0.9;
  // The inner side: nearly touching in front, hollow behind for the heart and
  // airways.
  final inner = 0.02 + 0.27 * (1 - smoothStep(0.0, 0.42, p.z));
  d = smoothMax(d, inner - x, 0.24);
  d = smoothMax(d, 0.05 - heart(p), 0.10);
  // The base rests on the diaphragm.
  final dome = (V(x - 0.85, p.y + 3.25, p.z)).length - 1.95;
  return smoothMax(d, -dome, 0.3);
}

/// Above zero in front of and above the slanting fissure.
double oblique(V p) => (p.y + 0.18 + 0.85 * p.z - 0.04 * sin(3 * p.x)) / 1.31;
double horizontal(V p) => p.y - 0.06 - 0.03 * sin(4 * p.x);

const _gap = 0.030, _round = 0.10;
double cut(double d, double plane) => smoothMax(d, _gap - plane, _round);

final lobes = <LungPart, Field>{
  LungPart.rightUpperLobe: (p) =>
      cut(cut(lung(-1, p), oblique(p)), horizontal(p)),
  LungPart.rightMiddleLobe: (p) =>
      cut(cut(lung(-1, p), oblique(p)), -horizontal(p)),
  LungPart.rightLowerLobe: (p) => cut(lung(-1, p), -oblique(p)),
  LungPart.leftUpperLobe: (p) => cut(lung(1, p), oblique(p)),
  LungPart.leftLowerLobe: (p) => cut(lung(1, p), -oblique(p)),
};

double larynxShape(V p) {
  double ellipsoid(V c, V r) =>
      (V((p.x - c.x) / r.x, (p.y - c.y) / r.y, (p.z - c.z) / r.z).length - 1) *
      min(r.x, min(r.y, r.z));
  final box = ellipsoid(const V(0, 2.42, 0), const V(0.27, 0.30, 0.25));
  final bump = ellipsoid(const V(0, 2.46, 0.2), const V(0.09, 0.15, 0.11));
  final flap = ellipsoid(const V(0, 2.76, 0.07), const V(0.12, 0.20, 0.05));
  final wings = min(
    ellipsoid(const V(-0.2, 2.62, -0.05), const V(0.05, 0.11, 0.06)),
    ellipsoid(const V(0.2, 2.62, -0.05), const V(0.05, 0.11, 0.06)),
  );
  return smoothMin(
    smoothMin(box, bump, 0.06),
    smoothMin(flap, wings, 0.05),
    0.07,
  );
}

// ---------------------------------------------------------------- meshes

class Mesh {
  final points = <V>[], normals = <V>[];
  final shade = <double>[], mark = <double>[];
  final triangles = <int>[];

  int add(V p, V n, {double ao = 1, double mark = 1}) {
    points.add(p);
    normals.add(n);
    shade.add(ao);
    this.mark.add(mark);
    return points.length - 1;
  }

  void triangle(int a, int b, int c) {
    // Wind every triangle so that it faces along its normals.
    final face = (points[b] - points[a]).cross(points[c] - points[a]);
    final n = normals[a] + normals[b] + normals[c];
    triangles.addAll(face.dot(n) >= 0 ? [a, b, c] : [a, c, b]);
  }
}

final meshes = {for (final p in LungPart.values) p: Mesh()};

V gradient(Field f, V p) {
  const e = 0.004;
  return V(
        f(p + const V(e, 0, 0)) - f(p - const V(e, 0, 0)),
        f(p + const V(0, e, 0)) - f(p - const V(0, e, 0)),
        f(p + const V(0, 0, e)) - f(p - const V(0, 0, e)),
      ) *
      (0.5 / e);
}

/// Turns the surface where [f] is zero into triangles (naive surface nets).
void sculpt(Mesh mesh, Field f, V low, V high, double cell) {
  final nx = ((high.x - low.x) / cell).ceil() + 1;
  final ny = ((high.y - low.y) / cell).ceil() + 1;
  final nz = ((high.z - low.z) / cell).ceil() + 1;
  int id(int i, int j, int k) => (k * ny + j) * nx + i;
  V at(num i, num j, num k) => low + V(i * cell, j * cell, k * cell);
  final values = Float64List(nx * ny * nz);
  for (var k = 0; k < nz; k++) {
    for (var j = 0; j < ny; j++) {
      for (var i = 0; i < nx; i++) {
        values[id(i, j, k)] = f(at(i, j, k));
      }
    }
  }
  final vertex = <int, int>{};
  int vertexIn(int i, int j, int k) => vertex.putIfAbsent(id(i, j, k), () {
    var sum = const V(0, 0, 0);
    var n = 0;
    void edge(int a, int b, int c, int d, int e, int g) {
      final p = values[id(i + a, j + b, k + c)];
      final q = values[id(i + d, j + e, k + g)];
      if ((p < 0) == (q < 0)) return;
      final t = p / (p - q);
      sum += at(i + a + (d - a) * t, j + b + (e - b) * t, k + c + (g - c) * t);
      n++;
    }

    for (var a = 0; a < 2; a++) {
      for (var b = 0; b < 2; b++) {
        edge(0, a, b, 1, a, b);
        edge(a, 0, b, a, 1, b);
        edge(a, b, 0, a, b, 1);
      }
    }
    var p = sum * (1 / n);
    for (var i = 0; i < 2; i++) {
      final g = gradient(f, p);
      p -= g * (f(p).clamp(-cell / 3, cell / 3) / max(g.dot(g), 0.2));
    }
    return mesh.add(p, gradient(f, p).unit);
  });
  void quad(int a, int b, int c, int d) {
    mesh.triangle(a, b, c);
    mesh.triangle(a, c, d);
  }

  for (var k = 1; k < nz - 1; k++) {
    for (var j = 1; j < ny - 1; j++) {
      for (var i = 1; i < nx - 1; i++) {
        final inside = values[id(i, j, k)] < 0;
        if (inside != (values[id(i + 1, j, k)] < 0)) {
          quad(
            vertexIn(i, j - 1, k - 1),
            vertexIn(i, j, k - 1),
            vertexIn(i, j, k),
            vertexIn(i, j - 1, k),
          );
        }
        if (inside != (values[id(i, j + 1, k)] < 0)) {
          quad(
            vertexIn(i - 1, j, k - 1),
            vertexIn(i, j, k - 1),
            vertexIn(i, j, k),
            vertexIn(i - 1, j, k),
          );
        }
        if (inside != (values[id(i, j, k + 1)] < 0)) {
          quad(
            vertexIn(i - 1, j - 1, k),
            vertexIn(i, j - 1, k),
            vertexIn(i, j, k),
            vertexIn(i - 1, j, k),
          );
        }
      }
    }
  }
}

/// A smooth curve through [through].
List<V> curve(List<V> through, int steps) {
  final p = [
    through.first * 2 - through[1],
    ...through,
    through.last * 2 - through[through.length - 2],
  ];
  return [
    for (var i = 1; i < p.length - 2; i++)
      for (var s = 0; s < steps; s++)
        () {
          final t = s / steps, t2 = t * t, t3 = t2 * t;
          return (p[i] * 2 +
                  (p[i + 1] - p[i - 1]) * t +
                  (p[i - 1] * 2 - p[i] * 5 + p[i + 1] * 4 - p[i + 2]) * t2 +
                  (p[i] * 3 - p[i - 1] - p[i + 1] * 3 + p[i + 2]) * t3) *
              0.5;
        }(),
    through.last,
  ];
}

/// A round tube, narrowing from [from] to [to], with rounded ends.
void tube(
  LungPart part,
  List<V> path,
  double from,
  double to, {
  int sides = 7,
  double Function(double t)? mark,
}) {
  final mesh = meshes[part]!;
  var side = (path[1] - path[0]).cross(const V(0.31, 0.2, 0.93)).unit;
  List<int>? last;
  final count = path.length;
  for (var i = 0; i < count; i++) {
    final along = (path[min(i + 1, count - 1)] - path[max(i - 1, 0)]).unit;
    side = (side - along * side.dot(along)).unit;
    final up = along.cross(side);
    final t = i / (count - 1);
    final r = from + (to - from) * t;
    final m = mark?.call(t) ?? 1.0;
    final ring = [
      for (var s = 0; s < sides; s++)
        () {
          final a = 2 * pi * s / sides;
          final n = side * cos(a) + up * sin(a);
          return mesh.add(path[i] + n * r, n, mark: m);
        }(),
    ];
    if (last case final l?) {
      for (var s = 0; s < sides; s++) {
        final e = (s + 1) % sides;
        mesh.triangle(l[s], l[e], ring[e]);
        mesh.triangle(l[s], ring[e], ring[s]);
      }
    }
    if (i == 0 || i == count - 1) {
      final out = along * (i == 0 ? -1.0 : 1.0);
      final tip = mesh.add(path[i] + out * (r * 0.6), out, mark: m);
      for (var s = 0; s < sides; s++) {
        mesh.triangle(ring[s], ring[(s + 1) % sides], tip);
      }
    }
    last = ring;
  }
}

/// A ball made by splitting an icosahedron [detail] times.
void ball(
  LungPart part,
  V centre,
  double r,
  int detail, {
  V squash = const V(1, 1, 1),
}) {
  final mesh = meshes[part]!;
  final g = (1 + sqrt(5)) / 2;
  var points = [
    for (final v in [
      V(-1, g, 0), V(1, g, 0), V(-1, -g, 0), V(1, -g, 0), //
      V(0, -1, g), V(0, 1, g), V(0, -1, -g), V(0, 1, -g),
      V(g, 0, -1), V(g, 0, 1), V(-g, 0, -1), V(-g, 0, 1),
    ])
      v.unit,
  ];
  var faces = [
    0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, //
    11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, //
    3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1,
  ];
  for (var n = 0; n < detail; n++) {
    final middle = <int, int>{};
    int between(int a, int b) =>
        middle.putIfAbsent(min(a, b) * 100000 + max(a, b), () {
          points.add((points[a] + points[b]).unit);
          return points.length - 1;
        });
    final next = <int>[];
    for (var i = 0; i < faces.length; i += 3) {
      final a = faces[i], b = faces[i + 1], c = faces[i + 2];
      final ab = between(a, b), bc = between(b, c), ca = between(c, a);
      next.addAll([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca]);
    }
    faces = next;
  }
  final ids = [
    for (final p in points)
      mesh.add(
        centre + V(p.x * squash.x, p.y * squash.y, p.z * squash.z) * r,
        V(p.x / squash.x, p.y / squash.y, p.z / squash.z).unit,
      ),
  ];
  for (var i = 0; i < faces.length; i += 3) {
    mesh.triangle(ids[faces[i]], ids[faces[i + 1]], ids[faces[i + 2]]);
  }
}

// ---------------------------------------------------------------- anatomy

V randomDirection() {
  final z = random.nextDouble() * 2 - 1, a = random.nextDouble() * 2 * pi;
  final r = sqrt(1 - z * z);
  return V(r * cos(a), r * sin(a), z);
}

final tips = <V>[];

/// Splits an airway in two, [left] more times, filling the lobe evenly.
void branch(Field lobe, V from, V direction, int left) {
  const lengths = [0.30, 0.36], widths = [0.024, 0.036, 0.055];
  final chosen = <V>[];
  for (var child = 0; child < 2; child++) {
    V? best;
    var bestScore = -1.0;
    for (var i = 0; i < 160; i++) {
      final d = randomDirection();
      if (d.dot(direction) < 0) continue;
      final end = from + d * (lengths[left - 1] * (1.15 - i / 160 * 0.6));
      if (lobe(end) > -0.12 || lobe((from + end) * 0.5) > -0.06) continue;
      var room = 1.0;
      for (final t in [...tips, ...chosen]) {
        room = min(room, (t - end).length);
      }
      if (room > bestScore) (best, bestScore) = (end, room);
    }
    if (best == null) continue;
    chosen.add(best);
  }
  for (final end in chosen) {
    final bend = (from + end) * 0.5 + direction * 0.03;
    tube(
      LungPart.bronchioles,
      curve([from, bend, end], 3),
      widths[left],
      widths[left - 1],
      sides: 6,
    );
    if (left == 2) {
      vessels(from, bend, end, 0.045, 0.030, 0.014);
      branch(lobe, end, (end - from).unit, left - 1);
    } else {
      tips.add(end);
      cluster(end, (end - from).unit);
    }
  }
}

void cluster(V at, V direction) {
  final around = direction.cross(const V(0.3, 0.5, 0.8)).unit;
  final other = direction.cross(around);
  for (var i = 0; i < 5; i++) {
    final a = i * pi / 2 + 0.4;
    final d = i == 4 ? direction : around * cos(a) + other * sin(a);
    ball(
      LungPart.alveoli,
      at + direction * 0.03 + d * 0.052,
      0.044 + random.nextDouble() * 0.010,
      1,
    );
  }
}

final _arterySide = const V(0.15, 0.6, 0.75).unit;
final _veinSide = const V(-0.15, -0.72, -0.6).unit;

/// An artery and a vein along an airway of radius [airway].
void vessels(V a, V b, V c, double airway, double from, double to) {
  for (final (part, offset) in [
    (LungPart.pulmonaryArteries, _arterySide * (airway + from * 0.8)),
    (LungPart.pulmonaryVeins, _veinSide * (airway + from * 0.8)),
  ]) {
    tube(
      part,
      curve([a + offset, b + offset, c + offset * 0.8], 3),
      from,
      to,
      sides: 5,
    );
  }
}

typedef Lobar = ({LungPart lobe, List<V> path, List<V> segments});

void airways() {
  const fork = V(0, 0.74, -0.12);
  const rightMain = V(-0.50, 0.34, -0.15), leftMain = V(0.60, 0.24, -0.17);
  const rightLower = V(-0.63, -0.02, -0.12);
  tube(
    LungPart.trachea,
    curve([const V(0, 2.2, 0), const V(0, 1.5, -0.05), fork], 12),
    0.185,
    0.185,
    sides: 16,
  );
  for (final (end, r) in [(rightMain, 0.145), (leftMain, 0.13)]) {
    final middle = (fork + end) * 0.5 + V(end.x * 0.08, 0.04, 0);
    final path = curve([fork, middle, end], 7);
    tube(LungPart.mainBronchi, path, r + 0.015, r, sides: 14);
    for (final i in [4, 6, 8, 10, 12]) {
      ring(path[i], (path[i + 1] - path[i - 1]).unit, r + 0.012, 0.017);
    }
  }
  tube(
    LungPart.mainBronchi,
    curve([rightMain, rightLower], 5),
    0.14,
    0.12,
    sides: 12,
  );
  for (var i = 0; i < 12; i++) {
    final y = 2.06 - i * 0.108;
    ring(V(0, y, -0.05 * (2.2 - y) / 0.7), const V(0, -1, 0), 0.19, 0.03);
  }

  final tree = <Lobar>[
    (
      lobe: LungPart.rightUpperLobe,
      path: const [rightMain, V(-0.62, 0.52, -0.13), V(-0.74, 0.64, -0.1)],
      segments: const [
        V(-0.70, 1.12, -0.05),
        V(-1.02, 0.86, -0.42),
        V(-1.02, 0.55, 0.45),
      ],
    ),
    (
      lobe: LungPart.rightMiddleLobe,
      path: const [rightLower, V(-0.70, -0.16, 0.1), V(-0.78, -0.26, 0.28)],
      segments: const [V(-1.32, -0.27, 0.38), V(-0.60, -0.44, 0.60)],
    ),
    (
      lobe: LungPart.rightLowerLobe,
      path: const [rightLower, V(-0.68, -0.25, -0.22), V(-0.76, -0.46, -0.3)],
      segments: const [
        V(-1.05, 0.02, -0.62), V(-0.50, -0.98, -0.28), V(-1.02, -1.0, 0.12), //
        V(-1.38, -0.92, -0.2), V(-0.95, -0.98, -0.62),
      ],
    ),
    (
      lobe: LungPart.leftUpperLobe,
      path: const [leftMain, V(0.72, 0.38, -0.08), V(0.80, 0.48, 0.04)],
      segments: const [
        V(0.72, 1.08, -0.1), V(1.04, 0.72, 0.42), //
        V(1.28, 0.10, 0.44), V(0.96, -0.18, 0.62),
      ],
    ),
    (
      lobe: LungPart.leftLowerLobe,
      path: const [leftMain, V(0.68, -0.05, -0.24), V(0.78, -0.36, -0.3)],
      segments: const [
        V(1.05, 0.02, -0.62), V(0.92, -0.98, 0.06), //
        V(1.32, -0.92, -0.2), V(0.84, -0.98, -0.62),
      ],
    ),
  ];
  for (final l in tree) {
    final [a, b, c] = l.path;
    tube(LungPart.lobarBronchi, curve(l.path, 5), 0.105, 0.085, sides: 10);
    vessels(a, b, c, 0.095, 0.062, 0.05);
    for (final end in l.segments) {
      final middle = (c + end) * 0.5 + (c - b) * 0.35;
      tube(
        LungPart.segmentalBronchi,
        curve([c, middle, end], 5),
        0.072,
        0.05,
        sides: 8,
      );
      vessels(c, middle, end, 0.062, 0.048, 0.030);
      branch(lobes[l.lobe]!, end, (end - middle).unit, 2);
    }
  }

  // From the heart to the lungs, and back.
  const split = V(0.10, 0.42, 0.22);
  tube(
    LungPart.pulmonaryArteries,
    curve([const V(0.14, -0.35, 0.52), const V(0.15, 0.08, 0.42), split], 6),
    0.125,
    0.11,
    sides: 12,
  );
  for (final end in [rightMain, leftMain]) {
    tube(
      LungPart.pulmonaryArteries,
      curve([split, V(end.x * 0.55, 0.47, 0.12), end + _arterySide * 0.145], 6),
      0.10,
      0.075,
      sides: 10,
    );
  }
  for (final (end, y) in [
    (rightMain, 0.02), (rightLower, -0.28), //
    (leftMain, 0.02), (const V(0.70, -0.12, -0.24), -0.28),
  ]) {
    tube(
      LungPart.pulmonaryVeins,
      curve([
        V(end.x.sign * 0.02, -0.36, 0.2),
        V(end.x * 0.6, y, -0.02),
        end + _veinSide * 0.145,
      ], 6),
      0.075,
      0.062,
      sides: 9,
    );
  }

  for (final (x, y, z) in [
    (0.16, 0.50, -0.02), (-0.16, 0.48, -0.02), (0.0, 0.52, -0.2), //
    (-0.36, 0.66, -0.1), (0.40, 0.60, -0.1), (-0.47, 0.12, -0.24),
    (0.50, 0.03, -0.25), (0.24, 1.05, -0.08), (-0.24, 1.12, -0.08),
  ]) {
    ball(
      LungPart.lymphNodes,
      V(x, y, z),
      0.062,
      1,
      squash: const V(1, 1.35, 0.9),
    );
  }
}

/// A C-shaped ring of cartilage, open at the back.
void ring(V at, V along, double radius, double thickness) {
  final front = (const V(0, 0, 1) - along * along.z).unit;
  final side = along.cross(front);
  tube(
    LungPart.cartilageRings,
    [
      for (var i = 0; i <= 14; i++)
        () {
          final a = (i / 14 - 0.5) * 2 * pi * 0.78;
          return at + (front * cos(a) + side * sin(a)) * radius;
        }(),
    ],
    thickness,
    thickness,
    sides: 6,
  );
}

/// One air sac cluster drawn far larger than life, wrapped in capillaries.
void enlargedAlveoli() {
  const stem = V(-1.02, -1.0, 0.12), centre = V(-1.0, -0.86, 0.52);
  tube(
    LungPart.bronchioles,
    curve([stem, const V(-1.08, -0.98, 0.32), centre], 5),
    0.05,
    0.045,
    sides: 10,
  );
  const r = 0.115;
  for (var i = 0; i < 13; i++) {
    // Spread evenly over a ball.
    final y = 1 - 2 * (i + 0.5) / 13, a = i * 2.39996;
    final out = V(sqrt(1 - y * y) * cos(a), y, sqrt(1 - y * y) * sin(a));
    final at = centre + out * 0.15;
    ball(LungPart.alveoli, at, r, 2);
    for (var c = 0; c < 3; c++) {
      final u = out.cross(randomDirection()).unit;
      final tilt = (out + u * (c - 1) * 0.8).unit;
      final w = tilt.cross(u).unit;
      tube(
        LungPart.capillaries,
        [
          for (var s = 0; s <= 8; s++)
            at +
                (tilt * cos((s / 8 - 0.5) * 2.5) +
                        w * sin((s / 8 - 0.5) * 2.5)) *
                    (r * 1.04),
        ],
        0.0105,
        0.0105,
        sides: 5,
        mark: (t) => t,
      );
    }
  }
}

void diaphragm() {
  final mesh = meshes[LungPart.diaphragm]!;
  double height(double x, double z) {
    double dome(double side) {
      final d = 1.95 * 1.95 - pow(x * side - 0.85, 2) - z * z;
      return -3.25 + sqrt(max(0.0, d));
    }

    return smoothMax(smoothMax(dome(1), dome(-1), 0.9), -1.85, 0.3) - 0.07;
  }

  const rings = 14, sectors = 44;
  for (final face in [1.0, -1.0]) {
    List<int>? last;
    for (var i = 0; i <= rings; i++) {
      final row = [
        for (var s = 0; s < sectors; s++)
          () {
            final a = 2 * pi * s / sectors, k = i / rings;
            final x = 1.92 * k * cos(a), z = 1.12 * k * sin(a);
            const e = 0.01;
            final n = V(
              height(x - e, z) - height(x + e, z),
              2 * e,
              height(x, z - e) - height(x, z + e),
            ).unit;
            return mesh.add(
              V(x, height(x, z) - (face < 0 ? 0.05 : 0), z),
              n * face,
              mark: (0.5 + 0.5 * cos(a * 22)) * k,
            );
          }(),
      ];
      if (last case final l?) {
        for (var s = 0; s < sectors; s++) {
          final e = (s + 1) % sectors;
          mesh.triangle(l[s], l[e], row[e]);
          mesh.triangle(l[s], row[e], row[s]);
        }
      }
      last = row;
    }
  }
}

/// Fills in the shading of creases and where tar spots appear.
void finishLobes() {
  double everything(V p) => lobes.values.fold(heart(p), (d, f) => min(d, f(p)));
  for (final part in lobes.keys) {
    final mesh = meshes[part]!;
    final spots = [
      for (var i = 0; i < 44; i++)
        (
          at: mesh.points[random.nextInt(mesh.points.length)],
          start: 0.05 + 0.85 * i / 44,
          size: 0.09 + random.nextDouble() * 0.13,
        ),
    ];
    for (var i = 0; i < mesh.points.length; i++) {
      final p = mesh.points[i], n = mesh.normals[i];
      var open = 1.0;
      for (final d in [0.05, 0.12, 0.25]) {
        open = min(open, everything(p + n * d) / d);
      }
      mesh.shade[i] = 0.35 + 0.65 * open.clamp(0.0, 1.0);
      // The amount of harm at which this point turns dark.
      var mark = 1.0;
      for (final s in spots) {
        final wobble =
            1 + 0.15 * sin(p.x * 10 + s.start * 40) * cos(p.y * 9 + p.z * 8);
        mark = min(
          mark,
          s.start + pow((p - s.at).length * wobble / s.size, 2) * 0.3,
        );
      }
      mesh.mark[i] = mark;
    }
  }
}

/// The lingula is a region of the left upper lobe, not a lobe of its own.
void separateLingula() {
  final whole = meshes[LungPart.leftUpperLobe]!;
  final upper = Mesh(), lingula = Mesh();
  final ids = [<int, int>{}, <int, int>{}];
  for (var i = 0; i < whole.triangles.length; i += 3) {
    final t = whole.triangles.sublist(i, i + 3);
    final y = t.fold(0.0, (s, v) => s + whole.points[v].y) / 3;
    final low = y < 0.12 ? 1 : 0;
    final into = low == 1 ? lingula : upper;
    into.triangles.addAll([
      for (final v in t)
        ids[low].putIfAbsent(
          v,
          () => into.add(
            whole.points[v],
            whole.normals[v],
            ao: whole.shade[v],
            mark: whole.mark[v],
          ),
        ),
    ]);
  }
  meshes[LungPart.leftUpperLobe] = upper;
  meshes[LungPart.lingula] = lingula;
}

void main() {
  final watch = Stopwatch()..start();
  for (final MapEntry(key: part, value: f) in lobes.entries) {
    final right = part.name.startsWith('right');
    sculpt(
      meshes[part]!,
      f,
      V(right ? -2.1 : -0.1, -2.0, -1.2),
      V(right ? 0.1 : 2.1, 1.95, 1.2),
      0.066,
    );
  }
  finishLobes();
  separateLingula();
  for (final side in [-1.0, 1.0]) {
    sculpt(
      meshes[LungPart.pleura]!,
      (p) => lung(side, p) - 0.07,
      V(side < 0 ? -2.2 : -0.2, -2.1, -1.3),
      V(side < 0 ? 0.2 : 2.2, 2.0, 1.3),
      0.16,
    );
  }
  sculpt(
    meshes[LungPart.heart]!,
    heart,
    const V(-0.6, -1.6, -0.3),
    const V(1.0, 0.1, 1.2),
    0.08,
  );
  sculpt(
    meshes[LungPart.larynx]!,
    larynxShape,
    const V(-0.4, 2.0, -0.4),
    const V(0.4, 3.1, 0.5),
    0.05,
  );
  airways();
  enlargedAlveoli();
  diaphragm();

  // Little-endian. Per part: vertex count, triangle count; then per vertex
  // 3 x int16 position, 3 x int8 normal, uint8 shade, uint8 mark, 1 spare;
  // then 3 x uint16 per triangle, counted from the part's own first vertex.
  final out = BytesBuilder();
  var vertices = 0, triangles = 0;
  for (final part in LungPart.values) {
    final m = meshes[part]!;
    final n = m.points.length, t = m.triangles.length ~/ 3;
    vertices += n;
    triangles += t;
    final data = ByteData(8 + n * 12 + t * 6);
    data.setUint32(0, n, Endian.little);
    data.setUint32(4, t, Endian.little);
    var o = 8;
    for (var i = 0; i < n; i++, o += 12) {
      final p = m.points[i], q = m.normals[i];
      for (final (j, v) in [p.x, p.y, p.z].indexed) {
        data.setInt16(o + j * 2, (v * 8000).round(), Endian.little);
      }
      for (final (j, v) in [q.x, q.y, q.z].indexed) {
        data.setInt8(o + 6 + j, (v * 127).round());
      }
      data.setUint8(o + 9, (m.shade[i].clamp(0, 1) * 255).round());
      data.setUint8(o + 10, (m.mark[i].clamp(0, 1) * 255).round());
    }
    for (final v in m.triangles) {
      data.setUint16(o, v, Endian.little);
      o += 2;
    }
    out.add(data.buffer.asUint8List());
    stdout.writeln('${part.name.padRight(18)} $n points, $t triangles');
  }
  File('assets/lung.bin').writeAsBytesSync(out.takeBytes());
  stdout.writeln(
    'total $vertices points, $triangles triangles, ${tips.length} tips, ${watch.elapsed}',
  );
}
