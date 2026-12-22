/// The parts of the 3D lung. The order matches the parts in assets/lung.bin, so
/// run tool/build_lung.dart again after changing it.
///
/// Left and right are the lung's own, as in anatomy: the right lung is on the
/// viewer's left.
enum LungPart {
  rightUpperLobe(Tissue.lobe),
  rightMiddleLobe(Tissue.lobe),
  rightLowerLobe(Tissue.lobe),
  leftUpperLobe(Tissue.lobe),
  lingula(Tissue.lobe),
  leftLowerLobe(Tissue.lobe),
  larynx(Tissue.cartilage),
  trachea(Tissue.airway),
  cartilageRings(Tissue.cartilage),
  mainBronchi(Tissue.airway),
  lobarBronchi(Tissue.airway),
  segmentalBronchi(Tissue.airway),
  bronchioles(Tissue.airway),
  alveoli(Tissue.alveolus),
  capillaries(Tissue.capillary),
  pulmonaryArteries(Tissue.artery),
  pulmonaryVeins(Tissue.vein),
  lymphNodes(Tissue.node),
  pleura(Tissue.pleura),
  diaphragm(Tissue.muscle),
  heart(Tissue.heart);

  const LungPart(this.tissue);
  final Tissue tissue;

  bool get isLobe => tissue == Tissue.lobe;

  /// Whether solid lobes leave it in plain view, not just glimpsed in a gap.
  bool get isUncovered => isOutside && this != mainBronchi && this != heart;

  /// Whether any of it can be seen while the lobes are solid.
  bool get isOutside => switch (this) {
    larynx || trachea || cartilageRings || mainBronchi || heart => true,
    _ => isLobe,
  };
}

enum Tissue {
  lobe,
  airway,
  cartilage,
  alveolus,
  capillary,
  artery,
  vein,
  node,
  pleura,
  muscle,
  heart,
}
