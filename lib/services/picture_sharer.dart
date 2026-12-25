import 'dart:typed_data';
import 'dart:ui' show Rect;

/// What the file is called, wherever it goes. It says nothing about the user.
const pictureName = 'FeFu.png';

/// Hands a picture to the device's own share menu, where the user picks who
/// gets it.
abstract interface class PictureSharer {
  /// False when it does not open: some browsers have none. [from] is the
  /// button for it, which the menu points at on an iPad.
  Future<bool> share(Uint8List png, {required Rect from});

  /// Deletes the copy that the menu needed.
  Future<void> forget();
}
