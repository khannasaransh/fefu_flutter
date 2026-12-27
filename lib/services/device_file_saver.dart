import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import 'file_saver.dart';

/// The device's own dialog. A browser downloads the file instead, and nobody
/// can tell what becomes of it.
class DeviceFileSaver implements FileSaver {
  const DeviceFileSaver();

  @override
  Future<FileFate> save(
    String name,
    Uint8List bytes, {
    required String type,
  }) async {
    final where = await FilePicker.saveFile(
      fileName: name,
      bytes: bytes,
      mimeType: type,
    );
    return kIsWeb
        ? FileFate.handedOver
        : where == null
        ? FileFate.cancelled
        : FileFate.saved;
  }
}
