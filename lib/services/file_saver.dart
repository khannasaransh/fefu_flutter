import 'dart:typed_data';

/// Gives the user a file to keep.
abstract interface class FileSaver {
  /// Asks where to keep it. [type] is what is in it, such as "text/csv". False
  /// when the user changes their mind.
  Future<bool> save(String name, Uint8List bytes, {required String type});
}
