import 'database.dart';

/// The user's records in the backend. Records never change once written, so
/// pushing one that is already there must do nothing.
abstract interface class RecordCloud {
  Future<void> push(List<RecordRow> records);
  Future<List<RecordRow>> pull();

  /// The hidden account the records are kept under, or null while there is none.
  String? get accountId;

  /// Deletes the user's account and with it every record, all or nothing. The
  /// account cannot be named, so it is never someone else's (ADR-0042).
  Future<void> deleteAccount();
}
