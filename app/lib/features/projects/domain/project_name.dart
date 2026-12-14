/// Project display formatting and name validation - one source of truth.
///
/// Both ways of creating a project (Home's dialog and the Projects dashboard's
/// full-screen route) validate through [ProjectName], and every screen formats
/// dates through [ProjectDates]. Duplicating either would let the two entry
/// points disagree about what a valid name is, which is exactly the kind of
/// split this batch is meant to avoid.
library;

import 'package:flutter/foundation.dart';

import '../../../data/database/app_database.dart' show ProjectFilter;

/// Why a proposed project name was rejected.
///
/// An enum rather than a string so the UI can choose its own wording and tests
/// can assert the *reason*, not the prose.
enum ProjectNameIssue { empty, tooLong }

/// The result of validating a name.
@immutable
class ProjectNameValidation {
  const ProjectNameValidation._(this.issue, this.value);

  const ProjectNameValidation.valid(String value) : this._(null, value);

  const ProjectNameValidation.invalid(ProjectNameIssue issue)
      : this._(issue, '');

  final ProjectNameIssue? issue;

  /// The trimmed name, safe to persist. Empty when invalid.
  final String value;

  bool get isValid => issue == null;

  /// Human wording for the issue. Kept short: it renders under a text field.
  String get message {
    switch (issue) {
      case null:
        return '';
      case ProjectNameIssue.empty:
        return 'Enter a project name';
      case ProjectNameIssue.tooLong:
        return 'Keep it to ${ProjectName.maxLength} characters or fewer';
    }
  }
}

/// The single rule set for project names.
///
/// The database column is `text().withLength(min: 1, max: 120)`, so the limits
/// here are the schema's limits, not a UI preference. Validating up front means
/// a user sees the problem at the field instead of hitting a constraint.
abstract final class ProjectName {
  static const int maxLength = 120;

  /// Collapses internal runs of whitespace and trims the ends.
  ///
  /// Newlines and tabs are collapsed too: a name pasted from a drawing title
  /// block often carries them, and a multi-line title in a one-line list row
  /// would otherwise render as a stray second line.
  static String normalise(String raw) => raw.replaceAll(RegExp(r'\s+'), ' ').trim();

  static ProjectNameValidation validate(String raw) {
    final String value = normalise(raw);
    if (value.isEmpty) {
      return const ProjectNameValidation.invalid(ProjectNameIssue.empty);
    }
    // Counted in runes, not UTF-16 code units, so an emoji or a non-Latin
    // character does not cost two or three of the user's 120 characters.
    if (value.runes.length > maxLength) {
      return const ProjectNameValidation.invalid(ProjectNameIssue.tooLong);
    }
    return ProjectNameValidation.valid(value);
  }
}

/// Date presentation, shared by the dashboard rows and the details screen.
///
/// All formatting is local time. The dashboard's Today / This Week / Older bands
/// are built from local date components, so the label a user reads and the band
/// that chose the row always agree - a row is never filed under "Today" while
/// displaying yesterday's date.
abstract final class ProjectDates {
  static const List<String> _months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// `12 Dec 2026` - the reference's chip format.
  static String chip(DateTime value) {
    final DateTime local = value.toLocal();
    final String day = local.day.toString().padLeft(2, '0');
    return '$day ${_months[local.month - 1]} ${local.year}';
  }

  /// `12 Dec 2026, 14:05` - used where the time of day matters.
  static String chipWithTime(DateTime value) {
    final DateTime local = value.toLocal();
    final String hh = local.hour.toString().padLeft(2, '0');
    final String mm = local.minute.toString().padLeft(2, '0');
    return '${chip(local)}, $hh:$mm';
  }

  /// The local calendar day [value] falls on.
  static DateTime dayOf(DateTime value) {
    final DateTime local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// True when two instants fall on the same local calendar day.
  static bool isSameDay(DateTime a, DateTime b) => dayOf(a) == dayOf(b);
}

/// The dashboard's date bands, defined once.
///
/// The SQL in `watchProjectList` needs the two boundaries, and the row chips and
/// the "no matches" copy need to know which band a project falls in. Defining
/// them here means the query and the UI cannot disagree about where "This Week"
/// starts - a project can never be filtered into a band while its chip reads
/// like a different one.
///
/// The bands are computed from local date components, so they follow the user's
/// timezone and DST changes: `DateTime(y, m, d)` is local midnight, and
/// subtracting days from it is local arithmetic.
abstract final class ProjectDateBands {
  /// Local midnight today.
  static DateTime startOfToday(DateTime now) {
    final DateTime local = now.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// Local midnight six days ago, so "This Week" is today plus the six days
  /// before it - a rolling week, not a calendar week. A calendar week would make
  /// Monday show almost nothing and Sunday show almost everything.
  static DateTime startOfWeek(DateTime now) {
    final DateTime local = now.toLocal();
    return DateTime(local.year, local.month, local.day - 6);
  }

  /// Which band [updatedAt] belongs to. Used by the row chip and by tests that
  /// prove the bands are mutually exclusive.
  ///
  /// Note this is the *reference* definition. The dashboard query applies the
  /// same boundaries in SQL for speed, so a shop with hundreds of rows does not
  /// materialise them in Dart to filter.
  static ProjectFilter bandOf(DateTime updatedAt, DateTime now) {
    final DateTime value = updatedAt.toLocal();
    if (!value.isBefore(startOfToday(now))) return ProjectFilter.today;
    if (!value.isBefore(startOfWeek(now))) return ProjectFilter.thisWeek;
    return ProjectFilter.older;
  }
}
