// Draws the app icon and writes every size each platform needs.
//
//   flutter test tool/build_icons.dart
//
// It runs as a test because that is how Flutter's drawing code runs without a
// device. The shapes below are the only source; don't edit the pictures.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

// All shapes sit in a 100 x 100 box. The right lobe mirrors the left.
const _lobe = [
  [45.0, 37.0],
  [44.0, 28.0, 37.0, 23.0, 30.0, 28.0],
  [18.0, 37.0, 7.0, 58.0, 7.0, 74.0],
  [7.0, 85.0, 14.0, 90.0, 25.0, 89.0],
  [38.0, 88.0, 48.0, 85.0, 48.5, 75.0],
  [49.0, 62.0, 46.5, 48.0, 45.0, 37.0],
];
const _pipe = Rect.fromLTRB(44.5, 7, 55.5, 36);
const _eye = Offset(33, 60);
const _cheek = Offset(23, 69.5);

const _ground = [Color(0xFF2FA08E), Color(0xFF0F5A50)];
const _pink = [Color(0xFFFFC3BC), Color(0xFFFF8D9C), Color(0xFFEC5F84)];
const _cream = Color(0xFFFFE9D2), _creamShade = Color(0xFFF3C4A3);
const _ink = Color(0xFF45212F);

// The app's own background colours (lib/ui/theme.dart).
const _light = '#F4F8F6', _dark = '#141917';

Path _lobePath({bool right = false}) {
  double x(double v) => right ? 100 - v : v;
  final path = Path()..moveTo(x(_lobe[0][0]), _lobe[0][1]);
  for (final c in _lobe.skip(1)) {
    path.cubicTo(x(c[0]), c[1], x(c[2]), c[3], x(c[4]), c[5]);
  }
  return path..close();
}

void _oval(Canvas c, Offset at, double rx, double ry, Color color) =>
    c.drawOval(
      Rect.fromCenter(center: at, width: rx * 2, height: ry * 2),
      Paint()..color = color,
    );

/// The lungs with their face, in the 100 x 100 box.
void _lungs(Canvas c) {
  // Bronchi and windpipe.
  final tube = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 7
    ..color = _creamShade;
  c.drawPath(
    Path()
      ..moveTo(36, 44)
      ..quadraticBezierTo(50, 40, 50, 31)
      ..quadraticBezierTo(50, 40, 64, 44),
    tube,
  );
  c.drawRRect(
    RRect.fromRectAndRadius(_pipe, const Radius.circular(4)),
    Paint()..color = _cream,
  );
  for (final y in [15.5, 22.5, 29.5]) {
    c.drawRect(
      Rect.fromLTWH(_pipe.left, y, _pipe.width, 2.2),
      Paint()..color = _creamShade,
    );
  }
  for (final right in [false, true]) {
    final path = _lobePath(right: right);
    c.drawPath(
      path,
      Paint()
        ..shader = Gradient.linear(
          const Offset(0, 24),
          const Offset(0, 90),
          _pink,
          [0, .5, 1],
        ),
    );
    double x(double v) => right ? 100 - v : v;
    c.save();
    c.translate(right ? 66 : 27, 39);
    c.rotate(right ? .32 : .5);
    _oval(c, Offset.zero, 3.4, 7.4, const Color(0x99FFFFFF));
    c.restore();
    _oval(c, Offset(x(_cheek.dx), _cheek.dy), 6, 3.6, const Color(0x99F0447A));
    final eye = Offset(x(_eye.dx), _eye.dy);
    _oval(c, eye, 5.6, 7, _ink);
    _oval(c, eye + const Offset(-1.7, -2.6), 2.1, 2.3, const Color(0xFFFFFFFF));
  }
  c.drawPath(
    Path()
      ..moveTo(42.5, 66)
      ..quadraticBezierTo(50, 68, 57.5, 66)
      ..cubicTo(57, 79, 43, 79, 42.5, 66)
      ..close(),
    Paint()
      ..color = _ink
      ..strokeJoin = StrokeJoin.round,
  );
  _oval(c, const Offset(50, 73.2), 3.8, 2.1, const Color(0xFFFF7185));
}

void _background(Canvas c, Rect r, double radius) => c.drawRRect(
  RRect.fromRectAndRadius(r, Radius.circular(radius)),
  Paint()
    ..shader = Gradient.linear(r.topCenter, r.bottomCenter, _ground, [0, 1]),
);

/// Draws in a unit square: [inset] and [radius] shape the background (none
/// when [radius] is null), and [scale] is how much of the picture the lungs
/// fill.
Future<Uint8List> _png(
  int width, {
  int? height,
  required double scale,
  double? radius,
  double inset = 0,
}) async {
  final recorder = PictureRecorder(), h = height ?? width;
  final c = Canvas(recorder);
  final size = Size(width.toDouble(), h.toDouble());
  if (radius != null) {
    _background(c, (Offset.zero & size).deflate(inset * width), radius * width);
  }
  final k = size.shortestSide * scale / 100;
  c.translate(size.width / 2, size.height / 2);
  c.scale(k);
  c.translate(-50, -48.5);
  _lungs(c);
  final image = await recorder.endRecording().toImage(width, h);
  final data = await image.toByteData(format: ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// PNG without transparency, which the App Store insists on.
Future<Uint8List> _opaque(int size, double scale) async {
  final codec = await instantiateImageCodec(
    await _png(size, scale: scale, radius: 0),
  );
  final image = (await codec.getNextFrame()).image;
  final rgba = (await image.toByteData())!.buffer.asUint8List();
  final rows = BytesBuilder();
  for (var y = 0; y < size; y++) {
    rows.addByte(0);
    for (var i = y * size * 4; i < (y + 1) * size * 4; i += 4) {
      rows.add([rgba[i], rgba[i + 1], rgba[i + 2]]);
    }
  }
  final out = BytesBuilder()..add([137, 80, 78, 71, 13, 10, 26, 10]);
  void chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    out
      ..add(_u32(data.length))
      ..add(body)
      ..add(_u32(_crc(body)));
  }

  chunk('IHDR', [..._u32(size), ..._u32(size), 8, 2, 0, 0, 0]);
  chunk('IDAT', zlib.encode(rows.toBytes()));
  chunk('IEND', const []);
  return out.toBytes();
}

List<int> _u32(int v) => [v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255];

int _crc(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final b in bytes) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      crc = crc & 1 == 1 ? crc >> 1 ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

/// A Windows icon holding one PNG for each size.
Uint8List _ico(Map<int, Uint8List> pictures) {
  final head = ByteData(6 + 16 * pictures.length)
    ..setUint16(2, 1, Endian.little)
    ..setUint16(4, pictures.length, Endian.little);
  var at = head.lengthInBytes, entry = 6;
  final body = BytesBuilder();
  pictures.forEach((size, png) {
    head
      ..setUint8(entry, size & 255) // 0 stands for 256.
      ..setUint8(entry + 1, size & 255)
      ..setUint16(entry + 4, 1, Endian.little)
      ..setUint16(entry + 6, 32, Endian.little)
      ..setUint32(entry + 8, png.length, Endian.little)
      ..setUint32(entry + 12, at, Endian.little);
    entry += 16;
    at += png.length;
    body.add(png);
  });
  return (BytesBuilder()
        ..add(head.buffer.asUint8List())
        ..add(body.toBytes()))
      .toBytes();
}

/// One colour, for the notification bar and Android's themed icons. The face
/// is cut out of the lobes.
String _vector({required int dp, required double fill}) {
  String n(double v) => v.toStringAsFixed(1).replaceAll('.0', '');
  String lobe(bool right) {
    double x(double v) => right ? 100 - v : v;
    final eye = Offset(x(_eye.dx), _eye.dy);
    return 'M${n(x(_lobe[0][0]))},${n(_lobe[0][1])}'
        '${[for (final c in _lobe.skip(1)) 'C${n(x(c[0]))},${n(c[1])} ${n(x(c[2]))},${n(c[3])} ${n(x(c[4]))},${n(c[5])}'].join()}Z'
        'M${n(eye.dx - 5.6)},${n(eye.dy)}'
        'a5.6,7 0,1 0,11.2 0a5.6,7 0,1 0,-11.2 0Z';
  }

  final box = 100 / fill;
  return '''
<!-- Written by tool/build_icons.dart. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="${dp}dp"
    android:height="${dp}dp"
    android:viewportWidth="${n(box)}"
    android:viewportHeight="${n(box)}">
    <group
        android:translateX="${n(box / 2 - 50)}"
        android:translateY="${n(box / 2 - 48.5)}">
        <path
            android:fillColor="#FFFFFFFF"
            android:pathData="M48,7h4a3.5,3.5 0,0 1,3.5 3.5V31a3.5,3.5 0,0 1,-3.5 3.5h-4a3.5,3.5 0,0 1,-3.5 -3.5V10.5a3.5,3.5 0,0 1,3.5 -3.5Z" />
        <path
            android:fillColor="#FFFFFFFF"
            android:fillType="evenOdd"
            android:pathData="${lobe(false)}" />
        <path
            android:fillColor="#FFFFFFFF"
            android:fillType="evenOdd"
            android:pathData="${lobe(true)}" />
    </group>
</vector>
''';
}

void main() => testWidgets('build icons', (tester) async {
  await tester.runAsync(() async {
    void write(String path, Object data) {
      final file = File(path)..parent.createSync(recursive: true);
      data is String
          ? file.writeAsStringSync(data)
          : file.writeAsBytesSync(data as Uint8List);
    }

    // Shown inside the app.
    write('assets/icon.png', await _png(256, scale: .86, radius: .23));

    // Android. The launcher cuts its own shape out of the two layers and only
    // promises to show the middle 66 of 108 dp.
    const res = 'android/app/src/main/res';
    for (final (name, k) in const [
      ('mdpi', 1.0),
      ('hdpi', 1.5),
      ('xhdpi', 2.0),
      ('xxhdpi', 3.0),
      ('xxxhdpi', 4.0),
    ]) {
      int px(int dp) => (dp * k).round();
      write(
        '$res/mipmap-$name/ic_launcher.png',
        await _png(px(48), scale: .8, radius: .2, inset: .04),
      );
      write(
        '$res/mipmap-$name/ic_launcher_foreground.png',
        await _png(px(108), scale: .54),
      );
      write(
        '$res/drawable-$name/launch_lung.png',
        await _png(px(144), scale: .92),
      );
    }
    write('$res/mipmap-anydpi-v26/ic_launcher.xml', '''
<?xml version="1.0" encoding="utf-8"?>
<!-- Written by tool/build_icons.dart. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
''');
    String hex(Color c) =>
        '#${c.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
    write('$res/drawable/ic_launcher_background.xml', '''
<?xml version="1.0" encoding="utf-8"?>
<!-- Written by tool/build_icons.dart. -->
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <gradient
        android:angle="270"
        android:startColor="${hex(_ground[0])}"
        android:endColor="${hex(_ground[1])}" />
</shape>
''');
    write(
      '$res/drawable/ic_launcher_monochrome.xml',
      _vector(dp: 108, fill: .54),
    );
    write('$res/drawable/ic_notification.xml', _vector(dp: 24, fill: .92));
    for (final (dir, color) in [('values', _light), ('values-night', _dark)]) {
      write('$res/$dir/colors.xml', '''
<?xml version="1.0" encoding="utf-8"?>
<!-- Written by tool/build_icons.dart. -->
<resources>
    <color name="launch_background">$color</color>
</resources>
''');
    }

    // iPhone and iPad. The system rounds the corners.
    const ios = 'ios/Runner/Assets.xcassets';
    for (final (points, scales) in const [
      ('20', [1, 2, 3]),
      ('29', [1, 2, 3]),
      ('40', [1, 2, 3]),
      ('60', [2, 3]),
      ('76', [1, 2]),
      ('83.5', [2]),
      ('1024', [1]),
    ]) {
      for (final s in scales) {
        write(
          '$ios/AppIcon.appiconset/Icon-App-${points}x$points@${s}x.png',
          await _opaque((double.parse(points) * s).round(), .84),
        );
      }
    }
    for (final (suffix, s) in [('', 1), ('@2x', 2), ('@3x', 3)]) {
      write(
        '$ios/LaunchImage.imageset/LaunchImage$suffix.png',
        await _png(168 * s, height: 185 * s, scale: .92),
      );
    }

    // Mac icons carry their own rounded shape and margin.
    for (final size in [16, 32, 64, 128, 256, 512, 1024]) {
      write(
        'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_$size.png',
        await _png(size, scale: .69, radius: .18, inset: .098),
      );
    }

    write(
      'windows/runner/resources/app_icon.ico',
      _ico({
        for (final size in [16, 24, 32, 48, 64, 128, 256])
          size: await _png(size, scale: size < 48 ? .92 : .86, radius: .2),
      }),
    );

    // Web. Maskable icons only promise to show the middle 80%.
    write('web/favicon.png', await _png(64, scale: .92, radius: .2));
    for (final size in [192, 512]) {
      write(
        'web/icons/Icon-$size.png',
        await _png(size, scale: .86, radius: .2),
      );
      write('web/icons/Icon-maskable-$size.png', await _opaque(size, .68));
    }
  });
});
