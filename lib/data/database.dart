import 'package:drift/drift.dart';

part 'database.g.dart';

/// Append-only (ADR-0010). Rows are never edited, apart from the local
/// [synced] flag.
@DataClassName('RecordRow')
class Records extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();

  /// Milliseconds since the epoch, UTC.
  IntColumn get at => integer()();

  /// Calendar day in the user's time zone when it was recorded.
  IntColumn get day => integer()();
  TextColumn get payload => text()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Hourly PM2.5 per grid cell. A cache: safe to delete.
@DataClassName('AirHourRow')
class AirHours extends Table {
  TextColumn get cell => text()();

  /// Hours since the epoch, UTC.
  IntColumn get hour => integer()();
  RealColumn get pm25 => real()();

  @override
  Set<Column> get primaryKey => {cell, hour};
}

/// Facts about this device only, such as when the app was last open.
@DataClassName('MetaRow')
class Meta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [Records, AirHours, Meta])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;
}
