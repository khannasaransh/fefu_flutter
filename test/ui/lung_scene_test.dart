import 'dart:io';
import 'dart:ui' as ui;

import 'package:airapp_flutter/data/app_state.dart' show CharacterLook;
import 'package:airapp_flutter/lung3d/flow.dart';
import 'package:airapp_flutter/lung3d/lung_mesh.dart';
import 'package:airapp_flutter/lung3d/lung_scene.dart';
import 'package:airapp_flutter/lung3d/parts.dart';
import 'package:airapp_flutter/ui/lung_character.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final mesh = LungMesh.parse(
    ByteData.sublistView(File('assets/lung.bin').readAsBytesSync()),
  );
  const size = Size(305, 282);

  Future<Uint8List> pixels(ui.Image image) async {
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  }

  Future<Uint8List> shot(
    LungScene scene, {
    double yaw = 0,
    double health = 100,
    Mood mood = Mood.content,
    LungLayer layer = LungLayer.solid,
    LungPart? selected,
    LungAir? air,
  }) {
    final recorder = ui.PictureRecorder();
    scene.draw(
      ui.Canvas(recorder),
      size,
      spin: (yaw: yaw, pitch: 0, zoom: 1, x: 0, y: 0.5, z: 0),
      look: LungLook(harm: 1 - health / 100, mood: mood),
      layer: layer,
      selected: selected,
      time: 0.3,
      air: air,
      flow: LungFlow(scene),
    );
    return recorder
        .endRecording()
        .toImage(size.width.round(), size.height.round())
        .then(pixels);
  }

  /// The mean colour of everything that is drawn and not see-through.
  (double, double, double) mean(Uint8List p) {
    var r = 0.0, g = 0.0, b = 0.0, n = 0;
    for (var i = 0; i < p.length; i += 4) {
      if (p[i + 3] < 250) continue;
      r += p[i];
      g += p[i + 1];
      b += p[i + 2];
      n++;
    }
    return (r / n, g / n, b / n);
  }

  for (final look in CharacterLook.values) {
    test('$look has the colours of its drawing', () async {
      final png = await lungPicture(
        look: look,
        health: 100,
        mood: Mood.content,
      );
      final codec = await ui.instantiateImageCodec(png);
      final drawn = mean(await pixels((await codec.getNextFrame()).image));
      final solid = mean(await shot(LungScene(mesh, look)));
      expect(solid.$1, closeTo(drawn.$1, 14));
      expect(solid.$2, closeTo(drawn.$2, 14));
      expect(solid.$3, closeTo(drawn.$3, 14));
    });

    test('$look keeps its anatomy within its skin', () {
      final scene = LungScene(mesh, look);
      final lobes = [
        for (final p in LungPart.values)
          if (p.isLobe) scene.box(p),
      ];
      double low(LungPart p) => scene.box(p).centre.y - scene.box(p).height / 2;
      final bottom = [
        for (final l in lobes) l.centre.y - l.height / 2,
      ].reduce((a, b) => a < b ? a : b);
      final wide = [
        for (final l in lobes) l.centre.x.abs() + l.width / 2,
      ].reduce((a, b) => a > b ? a : b);
      for (final part in [
        LungPart.alveoli,
        LungPart.bronchioles,
        LungPart.pulmonaryArteries,
        LungPart.pulmonaryVeins,
        LungPart.capillaries,
      ]) {
        final box = scene.box(part);
        expect(low(part), greaterThan(bottom), reason: part.name);
        expect(
          box.centre.x.abs() + box.width / 2,
          lessThan(wide),
          reason: part.name,
        );
      }
    });
  }

  test('health, mood, air and a picked part all show', () async {
    final scene = LungScene(mesh, CharacterLook.fefu);
    final well = await shot(scene);
    for (final (what, other) in [
      ('health', await shot(scene, health: 30)),
      ('mood', await shot(scene, mood: Mood.sad)),
      ('smoke', await shot(scene, air: LungAir.smoke)),
      ('part', await shot(scene, selected: LungPart.lingula)),
      ('back', await shot(scene, yaw: 3.14)),
      ('inside', await shot(scene, layer: LungLayer.inside)),
    ]) {
      expect(other, isNot(equals(well)), reason: what);
    }
    expect(await shot(scene), equals(well));
  });

  test('a tap finds the lobes on the right sides', () async {
    final scene = LungScene(mesh, CharacterLook.nova);
    LungPart? at(double x, double y) =>
        scene.partAt(Offset(size.width * x, size.height * y));
    await shot(scene);
    expect(at(0.3, 0.38), LungPart.rightUpperLobe);
    expect(at(0.7, 0.38), LungPart.leftUpperLobe);
    expect(at(0.5, 0.18), LungPart.trachea);
    expect(at(0.02, 0.02), isNull);
    await shot(scene, yaw: 3.14159);
    expect(at(0.3, 0.7), LungPart.leftLowerLobe);
  });
}
