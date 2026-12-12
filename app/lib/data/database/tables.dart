/// Drift table definitions — the persistence foundation.
///
/// Batch 1 only needs enough schema to make Recent Projects honest: a real
/// local table that real rows are written to. Tables for parts, calculations,
/// cut plans and quotes belong to their own batches and are deliberately absent
/// — inventing empty ones now would misrepresent what exists.
library;

import 'package:drift/drift.dart';

/// A user-created project. This is the entity Recent Projects lists.
///
/// `deletedAt` implements soft deletion so a future undo or archive feature has
/// something to work with; the Home query filters on `deletedAt IS NULL`.
@DataClassName('ProjectRow')
class Projects extends Table {
  /// UUID v4 generated at creation time, not an autoincrement int, so records
  /// remain stable if data is ever exported or synced in a later phase.
  TextColumn get id => text()();

  TextColumn get name => text().withLength(min: 1, max: 120)();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Soft-delete marker. Null means live.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
