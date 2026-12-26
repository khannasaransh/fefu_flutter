import 'dart:io';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../ui/words.dart' show appName;
import 'picture_sharer.dart';

class DevicePictureSharer implements PictureSharer {
  const DevicePictureSharer();

  /// Always the same folder, so that at most one picture stays behind. The
  /// package would add one more each time. Computers have one place for the
  /// temporary files of all programs, so the name has to be our own.
  Future<Directory> _folder([String name = 'com.app.fefu.shared']) async =>
      Directory(
        '${(await getTemporaryDirectory()).path}${Platform.pathSeparator}$name',
      );

  @override
  Future<bool> share(Uint8List png, {required Rect from, String? text}) async {
    try {
      const type = 'image/png';
      final XFile picture;
      if (kIsWeb) {
        picture = XFile.fromData(png, name: pictureName, mimeType: type);
      } else {
        final folder = await (await _folder()).create(recursive: true);
        final path = '${folder.path}${Platform.pathSeparator}$pictureName';
        await File(path).writeAsBytes(png, flush: true);
        picture = XFile(path, mimeType: type);
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [picture],
          text: text,
          fileNameOverrides: const [pictureName],
          title: appName, // Windows shows no menu without one.
          sharePositionOrigin: from,
          downloadFallbackEnabled: false,
        ),
      );
      return true;
    } catch (e) {
      // Linux has none, and neither have some browsers.
      debugPrint('The share menu did not open: $e');
      return false;
    }
  }

  @override
  Future<void> forget() async {
    if (kIsWeb) return;
    for (final folder in [
      await _folder(),
      // Where the package keeps its copy.
      if (Platform.isAndroid) await _folder('share_plus'),
    ]) {
      if (await folder.exists()) await folder.delete(recursive: true);
    }
  }
}
