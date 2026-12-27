import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import '../services/file_saver.dart';
import '../services/picture_sharer.dart';

/// How many pixels a picture has for each unit of the app, both ways.
const picturePixels = 3.0;

/// Draws what is in the [RepaintBoundary] with the key [picture] and opens the
/// share menu with it, or saves it where there is none. [text] goes along with
/// it. [onDrawn] is called before the menu opens, because some devices say
/// nothing when it is closed.
Future<void> sharePicture(
  BuildContext button,
  WidgetRef ref, {
  required GlobalKey picture,
  required VoidCallback onDrawn,
  String? text,
}) async {
  final messenger = ScaffoldMessenger.of(button);
  void say(String text) => messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  final Services(:pictures, :files) = ref.read(servicesProvider);
  final box = button.findRenderObject()! as RenderBox;
  final from = box.localToGlobal(Offset.zero) & box.size;
  var drawn = false;
  void isDrawn() {
    if (!drawn) onDrawn();
    drawn = true;
  }

  try {
    final card = picture.currentContext!.findRenderObject()!;
    final image = await (card as RenderRepaintBoundary).toImage(
      pixelRatio: picturePixels,
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final png = data!.buffer.asUint8List();
    isDrawn();
    if (await pictures.share(png, from: from, text: text)) return;
    switch (await files.save(pictureName, png, type: 'image/png')) {
      case FileFate.saved:
        say('The share menu did not open, so the picture was saved.');
      case FileFate.handedOver:
        say(
          'The share menu did not open. Look for $pictureName in your '
          'downloads.',
        );
      case FileFate.cancelled:
    }
  } catch (e) {
    debugPrint('Could not share: $e');
    isDrawn();
    say('The picture could not be shared. Try again.');
  }
}
