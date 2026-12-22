import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lung_model/lung_model.dart';

import 'lung_face.dart';
import 'lung_mesh.dart';
import 'lung_scene.dart';
import 'parts.dart';

export 'lung_scene.dart' show LungLayer, LungLook;
export 'parts.dart';

const _home = (yaw: 0.0, pitch: 0.06, zoom: 1.0, x: 0.0, y: 0.48, z: 0.0);
const _zoomRange = (low: 0.7, high: 9.0);

Future<LungMesh>? _loading;
Future<LungMesh> _loadMesh() =>
    _loading ??= rootBundle.load('assets/lung.bin').then(LungMesh.parse);

/// Where the viewer stands. Shared with the buttons around the lung.
class LungCamera extends ChangeNotifier {
  Spin _spin = _home;
  Spin get spin => _spin;
  Spin? _from, _to;

  /// The angle seen from the front, in radians.
  double get yaw => _spin.yaw;

  void _set(Spin s) {
    _spin = (
      yaw: s.yaw,
      pitch: s.pitch.clamp(-1.35, 1.35),
      zoom: s.zoom.clamp(_zoomRange.low, _zoomRange.high),
      x: s.x.clamp(-2.0, 2.0),
      y: s.y.clamp(-2.0, 2.8),
      z: s.z.clamp(-1.0, 1.0),
    );
    notifyListeners();
  }

  void turn(double yaw, [double pitch = 0]) {
    _to = null;
    final s = _spin;
    _set((
      yaw: s.yaw + yaw,
      pitch: s.pitch + pitch,
      zoom: s.zoom,
      x: s.x,
      y: s.y,
      z: s.z,
    ));
  }

  /// Zooms, and slides the view by [slide], in lengths of the mesh.
  void zoomBy(double factor, [Offset slide = Offset.zero]) {
    _to = null;
    final s = _spin, dx = -slide.dx / s.zoom, dy = slide.dy / s.zoom;
    _set((
      yaw: s.yaw,
      pitch: s.pitch,
      zoom: s.zoom * factor,
      x: s.x + dx * cos(s.yaw),
      y: s.y + dy,
      z: s.z + dx * sin(s.yaw),
    ));
  }

  void _glide(Spin to) {
    _from = _spin;
    _to = to;
    notifyListeners();
  }

  void reset() {
    final turns = (_spin.yaw / (2 * pi)).round() * 2 * pi;
    _glide((
      yaw: turns,
      pitch: _home.pitch,
      zoom: 1,
      x: _home.x,
      y: _home.y,
      z: _home.z,
    ));
  }

  void _focus(LungMesh mesh, LungPart which) {
    // Air sacs are everywhere; the enlarged ones are where the capillaries are.
    final part =
        mesh.parts[which == LungPart.alveoli ? LungPart.capillaries : which]!;
    final zoom = switch (which) {
      LungPart.diaphragm || LungPart.pleura => 1.0,
      _ => (3.0 / max(part.height, part.width * 0.9)).clamp(1.0, 5.0),
    };
    final c = part.centre;
    _glide((
      yaw: (_spin.yaw / (2 * pi)).round() * 2 * pi,
      pitch: _home.pitch,
      zoom: zoom,
      x: c.x,
      y: c.y,
      z: c.z,
    ));
  }

  void _step(double t) {
    final a = _from!, b = _to!;
    double mix(double p, double q) => p + (q - p) * t;
    _set((
      yaw: mix(a.yaw, b.yaw),
      pitch: mix(a.pitch, b.pitch),
      zoom: a.zoom * pow(b.zoom / a.zoom, t),
      x: mix(a.x, b.x),
      y: mix(a.y, b.y),
      z: mix(a.z, b.z),
    ));
    if (t >= 1) _to = null;
  }
}

/// The lung in 3D: it breathes, coughs, shows its health and mood, and can be
/// turned. With [explore] it can also be zoomed, moved and tapped.
class Lung3D extends StatefulWidget {
  const Lung3D({
    super.key,
    required this.state,
    this.coughs = 0,
    this.explore = false,
    this.layer = LungLayer.solid,
    this.selected,
    this.camera,
    this.onPick,
  });
  final LungState state;

  /// The lung coughs whenever this goes up.
  final int coughs;
  final bool explore;
  final LungLayer layer;
  final LungPart? selected;
  final LungCamera? camera;
  final ValueChanged<LungPart?>? onPick;

  @override
  State<Lung3D> createState() => _Lung3DState();
}

class _Lung3DState extends State<Lung3D> with TickerProviderStateMixin {
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late final _cough = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  late final _glide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  )..addListener(_moveCamera);
  late final _camera = widget.camera ?? LungCamera();
  Spin? _gliding;
  LungScene? _scene;
  LungFace? _face;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _camera.addListener(_onCamera);
    _loadMesh().then((mesh) {
      if (!mounted) return;
      setState(() {
        _scene = LungScene(mesh);
        _face = LungFace(_scene!);
      });
      if (widget.selected case final part?) {
        _camera._focus(mesh, part);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still) {
      _breath.stop();
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(Lung3D old) {
    super.didUpdateWidget(old);
    if (widget.coughs > old.coughs && !_still) _cough.forward(from: 0);
    if (widget.selected case final part?
        when part != old.selected && _scene != null) {
      _camera._focus(_scene!.mesh, part);
    }
  }

  void _onCamera() {
    final to = _camera._to;
    if (to == _gliding) return;
    _gliding = to;
    if (to == null) {
      _glide.stop();
    } else if (_still) {
      _camera._step(1);
    } else {
      _glide.forward(from: 0);
    }
  }

  void _moveCamera() {
    if (_camera._to != null) {
      _camera._step(Curves.easeInOutCubic.transform(_glide.value));
    }
  }

  @override
  void dispose() {
    _camera.removeListener(_onCamera);
    if (widget.camera == null) _camera.dispose();
    _breath.dispose();
    _cough.dispose();
    _glide.dispose();
    super.dispose();
  }

  void _drag(ScaleUpdateDetails d, Size size) {
    if (d.pointerCount > 1 || d.scale != 1) {
      _camera.zoomBy(
        d.scale / _lastScale,
        d.focalPointDelta / LungScene.fit(size),
      );
      _lastScale = d.scale;
    } else {
      _camera.turn(d.focalPointDelta.dx * 0.009, d.focalPointDelta.dy * 0.009);
    }
  }

  var _lastScale = 1.0;

  @override
  Widget build(BuildContext context) {
    final scene = _scene;
    if (scene == null) return const SizedBox.expand();
    final picture = TweenAnimationBuilder<double>(
      tween: Tween(end: widget.state.health),
      duration: const Duration(milliseconds: 600),
      builder: (context, health, _) => RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _LungPainter(
            scene: scene,
            face: _face!,
            look: LungLook(harm: 1 - health / 100, mood: widget.state.mood),
            layer: widget.layer,
            selected: widget.selected,
            camera: _camera,
            breath: _breath,
            cough: _cough,
          ),
        ),
      ),
    );
    if (!widget.explore) {
      // Up and down still scrolls the page.
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (d) => _camera.turn(d.delta.dx * 0.009),
        child: picture,
      );
    }
    return LayoutBuilder(
      builder: (context, box) => Listener(
        onPointerSignal: (e) {
          if (e is PointerScrollEvent) {
            GestureBinding.instance.pointerSignalResolver.register(
              e,
              (_) => _camera.zoomBy(exp(-e.scrollDelta.dy / 400)),
            );
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (_) => _lastScale = 1,
          onScaleUpdate: (d) => _drag(d, box.biggest),
          onTapUp: (d) => widget.onPick?.call(scene.partAt(d.localPosition)),
          child: picture,
        ),
      ),
    );
  }
}

class _LungPainter extends CustomPainter {
  _LungPainter({
    required this.scene,
    required this.face,
    required this.look,
    required this.layer,
    required this.selected,
    required this.camera,
    required this.breath,
    required this.cough,
  }) : super(repaint: Listenable.merge([camera, breath, cough]));
  final LungScene scene;
  final LungFace face;
  final LungLook look;
  final LungLayer layer;
  final LungPart? selected;
  final LungCamera camera;
  final Animation<double> breath;
  final Animation<double> cough;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final c = cough.value;
    canvas.translate(sin(c * pi * 8) * (1 - c) * size.shortestSide * 0.025, 0);
    // A damaged lung breathes less deeply.
    final air =
        Curves.easeInOut.transform(breath.value) * (1 - look.harm * 0.6);
    scene.draw(
      canvas,
      size,
      spin: camera.spin,
      look: look,
      layer: layer,
      selected: selected,
      breath: air,
    );
    if (layer == LungLayer.solid && selected == null) {
      face.draw(canvas, scene, look.mood, breath: air);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LungPainter old) =>
      old.scene != scene ||
      old.look != look ||
      old.layer != layer ||
      old.selected != selected;
}
