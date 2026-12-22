import 'dart:typed_data';

import 'parts.dart';

/// The sculpted lung from assets/lung.bin, written by tool/build_lung.dart.
class LungMesh {
  LungMesh._(this.positions, this.normals, this.shade, this.mark, this.parts);

  factory LungMesh.parse(ByteData data) {
    final vertexStart = <int>[], triangleStart = <int>[];
    var vertices = 0, triangles = 0, offset = 0;
    for (final _ in LungPart.values) {
      final v = data.getUint32(offset, Endian.little);
      final t = data.getUint32(offset + 4, Endian.little);
      vertexStart.add(vertices);
      triangleStart.add(triangles);
      vertices += v;
      triangles += t;
      offset += 8 + v * 12 + t * 6;
    }
    final positions = Float32List(vertices * 3);
    final normals = Float32List(vertices * 3);
    final shade = Float32List(vertices), mark = Float32List(vertices);
    final parts = <LungPart, PartMesh>{};
    offset = 0;
    for (final part in LungPart.values) {
      final v = data.getUint32(offset, Endian.little);
      final t = data.getUint32(offset + 4, Endian.little);
      offset += 8;
      final first = vertexStart[part.index];
      for (var i = first; i < first + v; i++, offset += 12) {
        for (var j = 0; j < 3; j++) {
          positions[i * 3 + j] =
              data.getInt16(offset + j * 2, Endian.little) / 8000;
          normals[i * 3 + j] = data.getInt8(offset + 6 + j) / 127;
        }
        shade[i] = data.getUint8(offset + 9) / 255;
        mark[i] = data.getUint8(offset + 10) / 255;
      }
      final indices = Uint16List(t * 3);
      for (var i = 0; i < t * 3; i++, offset += 2) {
        indices[i] = first + data.getUint16(offset, Endian.little);
      }
      parts[part] = PartMesh(first, first + v, indices, positions);
    }
    return LungMesh._(positions, normals, shade, mark, parts);
  }

  /// x, y, z per vertex.
  final Float32List positions;
  final Float32List normals;

  /// How open to light each vertex is; low inside creases.
  final Float32List shade;

  /// On lobes, the harm at which the spot turns dark. Elsewhere a pattern.
  final Float32List mark;
  final Map<LungPart, PartMesh> parts;

  int get vertexCount => shade.length;
}

class PartMesh {
  PartMesh(this.start, this.end, this.indices, Float32List positions) {
    var low = [9.0, 9.0, 9.0], high = [-9.0, -9.0, -9.0];
    for (var i = start; i < end; i++) {
      for (var j = 0; j < 3; j++) {
        final v = positions[i * 3 + j];
        if (v < low[j]) low[j] = v;
        if (v > high[j]) high[j] = v;
      }
    }
    centre = (
      x: (low[0] + high[0]) / 2,
      y: (low[1] + high[1]) / 2,
      z: (low[2] + high[2]) / 2,
    );
    height = high[1] - low[1];
    width = high[0] - low[0];
  }
  final int start;
  final int end;
  final Uint16List indices;
  late final ({double x, double y, double z}) centre;
  late final double height;
  late final double width;
}
