/// Drift table definitions — the persistence foundation.
///
/// Batch 1 only needs enough schema to make Recent Projects honest: a real
/// local table that real rows are written to. Tables for parts, calculations,
/// cut plans and quotes belong to their own batches and are deliberately absent
/// — inventing empty ones now would misrepresent what exists.
///
/// Batch 4 adds exactly one more: [AppSettings]. Only two preferences are
/// stored, because only two exist. `architecture.md` §5 reserves columns for
/// decimals, theme mode and locale as well; none of them is added here, because
/// nothing yet reads them and a stored field with no consumer is a claim the app
/// cannot back up.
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

/// The single row of application preferences.
///
/// **One row, always.** The row is addressed by a fixed primary key
/// ([kAppSettingsRowId]) rather than inserted freely, so a second settings row is
/// impossible by construction instead of by convention. Reading settings when the
/// row does not exist yet returns an in-code default; the row is only written when
/// the user actually changes something. That is what makes repeated launches safe
/// — nothing ever writes a default over a saved choice.
///
/// Deliberately not present: `decimals`, `theme_mode`, `locale`. The architecture
/// doc reserves them for later phases, and Phase 01 is light-theme only with no
/// locale work. They arrive with the code that reads them.
@DataClassName('AppSettingsRow')
class AppSettings extends Table {
  /// Always [kAppSettingsRowId]. A primary key rather than a boolean constraint
  /// because SQLite enforces it, and a `CHECK (id = 'app')` would be the only way
  /// to express "exactly one row" otherwise.
  TextColumn get id => text()();

  /// `metric` or `imperial`, stored as entered, per the architecture doc's
  /// cross-cutting column contract. The domain enum is the only thing allowed to
  /// produce these values; the column stays a string so the database has no
  /// opinion about Dart types.
  ///
  /// The allowed values are enforced by a real SQL `CHECK`, not by Dart-side
  /// validation alone. `withLength(min:, max:)` looks like it does this and does
  /// not: drift's generated DDL for a length constraint is just `TEXT NOT NULL`,
  /// and the length rule is applied by `validateIntegrity` inside the query
  /// builder. A raw statement — a migration, a corrupt file, a future caller —
  /// would sail straight past it. Since this column is what the UI reads back and
  /// trusts, the two legal literals are named in the schema itself.
  ///
  /// The literal list duplicates [UnitSystem]'s storage values on purpose: the
  /// schema is versioned and forward-only, so it must not change shape when a
  /// third system is added later. Adding one is a migration, and the `CHECK` is
  /// supposed to make that visible.
  TextColumn get unitSystem => text().customConstraint(
        "NOT NULL CHECK (unit_system IN ('metric', 'imperial'))",
      )();

  /// Whether the optional two-screen welcome has been completed or skipped.
  /// Defaults to false, which is also what an absent row means.
  BoolColumn get onboardingCompleted =>
      boolean().withDefault(const Constant(false))();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// The primary key of the single settings row.
const String kAppSettingsRowId = 'app';
