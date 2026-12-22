import 'database.dart';

/// The user's records in the backend. Records never change once written, so
/// pushing one that is already there must do nothing.
abstract interface class RecordCloud {
  Future<void> push(List<RecordRow> records);
  Future<List<RecordRow>> pull();
}
