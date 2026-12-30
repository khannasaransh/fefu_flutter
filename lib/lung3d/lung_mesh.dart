import 'dart:typed_data';

import 'parts.dart';

/// What is inside the lung, from assets/lung.bin, written by
/// tool/build_lung.dart. The lobes and the pleura are empty here: they come from
/// the character (ADR-0057).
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
      parts[part] = PartMesh(first, first + v, indices);
    }
    return LungMesh._(positions, normals, shade, mark, parts);
  }

  /// x, y, z per vertex.
  final Float32List positions;
  final Float32List normals;

  /// How open to light each vertex is; low inside creases.
  final Float32List shade;

  /// A pattern, such as from blue to red along a capillary.
  final Float32List mark;
  final Map<LungPart, PartMesh> parts;

  int get vertexCount => shade.length;
}

class PartMesh {
  const PartMesh(this.start, this.end, this.indices);
  final int start;
  final int end;
  final Uint16List indices;
}
