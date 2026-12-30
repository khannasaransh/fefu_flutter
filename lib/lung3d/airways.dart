import 'parts.dart';

typedef Path3 = List<({double x, double y, double z})>;

const _fork = (x: 0.0, y: 0.74, z: -0.12);
const _rightMain = (x: -0.50, y: 0.34, z: -0.15);
const _leftMain = (x: 0.60, y: 0.24, z: -0.17);
const _rightLower = (x: -0.63, y: -0.02, z: -0.12);

/// The middle of the windpipe, from the voice box to the fork.
const Path3 windpipe = [
  (x: 0.0, y: 2.2, z: 0.0),
  (x: 0.0, y: 1.5, z: -0.05),
  _fork,
];
const Path3 mainBronchi = [_rightMain, _leftMain];
const Path3 rightLowerBronchus = [_rightMain, _rightLower];

/// The airway of each lobe, and where the airways of its segments end. Used to
/// sculpt them, and to send air and blood through them.
const lobarTree = <({LungPart lobe, Path3 path, Path3 segments})>[
  (
    lobe: LungPart.rightUpperLobe,
    path: [
      _rightMain,
      (x: -0.62, y: 0.52, z: -0.13),
      (x: -0.74, y: 0.64, z: -0.1),
    ],
    segments: [
      (x: -0.70, y: 1.12, z: -0.05),
      (x: -1.02, y: 0.86, z: -0.42),
      (x: -1.02, y: 0.55, z: 0.45),
    ],
  ),
  (
    lobe: LungPart.rightMiddleLobe,
    path: [
      _rightLower,
      (x: -0.70, y: -0.16, z: 0.1),
      (x: -0.78, y: -0.26, z: 0.28),
    ],
    segments: [(x: -1.32, y: -0.27, z: 0.38), (x: -0.60, y: -0.44, z: 0.60)],
  ),
  (
    lobe: LungPart.rightLowerLobe,
    path: [
      _rightLower,
      (x: -0.68, y: -0.25, z: -0.22),
      (x: -0.76, y: -0.46, z: -0.3),
    ],
    segments: [
      (x: -1.05, y: 0.02, z: -0.62),
      (x: -0.50, y: -0.98, z: -0.28),
      (x: -1.02, y: -1.0, z: 0.12),
      (x: -1.38, y: -0.92, z: -0.2),
      (x: -0.95, y: -0.98, z: -0.62),
    ],
  ),
  (
    lobe: LungPart.leftUpperLobe,
    path: [
      _leftMain,
      (x: 0.72, y: 0.38, z: -0.08),
      (x: 0.80, y: 0.48, z: 0.04),
    ],
    segments: [
      (x: 0.72, y: 1.08, z: -0.1),
      (x: 1.04, y: 0.72, z: 0.42),
      (x: 1.28, y: 0.10, z: 0.44),
      (x: 0.96, y: -0.18, z: 0.62),
    ],
  ),
  (
    lobe: LungPart.leftLowerLobe,
    path: [
      _leftMain,
      (x: 0.68, y: -0.05, z: -0.24),
      (x: 0.78, y: -0.36, z: -0.3),
    ],
    segments: [
      (x: 1.05, y: 0.02, z: -0.62),
      (x: 0.92, y: -0.98, z: 0.06),
      (x: 1.32, y: -0.92, z: -0.2),
      (x: 0.84, y: -0.98, z: -0.62),
    ],
  ),
];
