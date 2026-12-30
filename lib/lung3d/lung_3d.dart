import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lung_model/lung_model.dart';

import '../data/app_state.dart' show CharacterLook;
import 'flow.dart';
import 'lung_mesh.dart';
import 'lung_scene.dart';
import 'parts.dart';

export 'flow.dart' show LungAir;
export 'lung_scene.dart' show LungLayer, LungLook;
export 'parts.dart';

const _home = (yaw: 0.0, pitch: 0.06, zoom: 1.0, x: 0.0, y: 0.5, z: 0.0);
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

  void _focus(LungScene scene, LungPart which) {
    // Air sacs are everywhere; the enlarged ones are where the capillaries are.
    final part = scene.box(
      which == LungPart.alveoli ? LungPart.capillaries : which,
    );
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

/// The chosen character in 3D: it breathes, blinks, coughs, shows its health and
/// mood, and can be turned, zoomed, tapped and opened up.
class Lung3D extends StatefulWidget {
  const Lung3D({
    super.key,
    this.look = CharacterLook.fefu,
    required this.health,
    required this.mood,
    this.coughs = 0,
    this.layer = LungLayer.solid,
    this.selected,
    this.camera,
    this.air,
    this.onPick,
  });
  final CharacterLook look;

  /// 0 to 100.
  final double health;
  final Mood mood;

  /// The lung coughs whenever this goes up.
  final int coughs;
  final LungLayer layer;
  final LungPart? selected;
  final LungCamera? camera;

  /// What it is seen breathing in. Null shows no air around it.
  final LungAir? air;
  final ValueChanged<LungPart?>? onPick;

  @override
  State<Lung3D> createState() => _Lung3DState();
}

class _Lung3DState extends State<Lung3D> with TickerProviderStateMixin {
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4600),
  );
  late final _cough = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
  );
  late final _poke = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  );
  late final _glide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  )..addListener(_moveCamera);
  late final _camera = widget.camera ?? LungCamera();
  Spin? _gliding;
  LungMesh? _mesh;
  LungScene? _scene;
  LungFlow? _flow;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _camera.addListener(_onCamera);
    _loadMesh().then((mesh) {
      if (!mounted) return;
      _mesh = mesh;
      setState(_dress);
      if (widget.selected case final part?) _camera._focus(_scene!, part);
    });
  }

  void _dress() {
    _scene = LungScene(_mesh!, widget.look);
    _flow = LungFlow(_scene!);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still) {
      _breath.value = 0;
      _cough.value = 0;
      _poke.value = 0;
    } else if (!_breath.isAnimating) {
      _breath.repeat();
    }
  }

  @override
  void didUpdateWidget(Lung3D old) {
    super.didUpdateWidget(old);
    if (widget.look != old.look && _mesh != null) _dress();
    if (widget.coughs > old.coughs && !_still) _cough.forward(from: 0);
    if (widget.selected case final part?
        when part != old.selected && _scene != null) {
      _camera._focus(_scene!, part);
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
    _poke.dispose();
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

  void _tap(Offset at) {
    final part = _scene!.partAt(at);
    if (part != null && widget.layer == LungLayer.solid && !_still) {
      _poke.forward(from: 0);
    }
    widget.onPick?.call(part);
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scene;
    if (scene == null) return const SizedBox.expand();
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
          onTapUp: (d) => _tap(d.localPosition),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: widget.health),
            duration: Duration(milliseconds: _still ? 0 : 900),
            builder: (context, health, _) => RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _LungPainter(
                  scene: scene,
                  flow: _flow!,
                  look: LungLook(
                    harm: (1 - health / 100).clamp(0, 1),
                    mood: widget.mood,
                  ),
                  layer: widget.layer,
                  selected: widget.selected,
                  air: widget.air,
                  camera: _camera,
                  breath: _breath,
                  cough: _cough,
                  poke: _poke,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LungPainter extends CustomPainter {
  _LungPainter({
    required this.scene,
    required this.flow,
    required this.look,
    required this.layer,
    required this.selected,
    required this.air,
    required this.camera,
    required this.breath,
    required this.cough,
    required this.poke,
  }) : super(repaint: Listenable.merge([camera, breath, cough, poke]));
  final LungScene scene;
  final LungFlow flow;
  final LungLook look;
  final LungLayer layer;
  final LungPart? selected;
  final LungAir? air;
  final LungCamera camera;
  final Animation<double> breath;
  final Animation<double> cough;
  final Animation<double> poke;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final time = breath.value, c = cough.value;
    final shake = sin(c * pi * 8) * (1 - c);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(shake * size.shortestSide * 0.02, 0);
    final poked = poke.value > 0 && poke.value < 1;
    if (poked) {
      // Squashed against the bottom, then wobbling back.
      final squash = sin(poke.value * pi * 4) * pow(1 - poke.value, 2);
      canvas.translate(size.width / 2, size.height);
      canvas.scale(1 + 0.09 * squash, 1 - 0.11 * squash);
      canvas.translate(-size.width / 2, -size.height);
    }
    scene.draw(
      canvas,
      size,
      spin: camera.spin,
      look: look,
      layer: layer,
      selected: selected,
      // A damaged lung breathes less deeply.
      breath:
          (0.5 - 0.5 * cos(time * pi * 2)) * (1 - look.harm * 0.76) -
          shake.abs() * 0.3,
      time: time,
      // Blinks once a breath, and when poked.
      open: poked && poke.value < 0.3
          ? 0.1
          : max(0.1, min(1.0, (time - 0.72).abs() * 32)),
      coughing: c > 0 && c < 0.8,
      air: air,
      flow: flow,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LungPainter old) =>
      old.scene != scene ||
      old.look != look ||
      old.layer != layer ||
      old.air != air ||
      old.selected != selected;
}
