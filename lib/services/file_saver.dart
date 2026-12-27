import 'dart:typed_data';

/// What became of a file.
enum FileFate {
  saved,

  /// The user changed their mind.
  cancelled,

  /// The browser has it, and does not say what became of it.
  handedOver,
}

/// Gives the user a file to keep.
abstract interface class FileSaver {
  /// Asks where to keep it. [type] is what is in it, such as "text/csv".
  Future<FileFate> save(String name, Uint8List bytes, {required String type});
}
