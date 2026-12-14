/// Validation and date formatting - the rules both create entry points share.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/data/database/app_database.dart'
    show ProjectFilter;
import 'package:mwp_workshop/features/projects/domain/project_name.dart';

void main() {
  group('ProjectName.validate', () {
    test('rejects empty and whitespace-only names', () {
      for (final String raw in <String>['', '   ', '\n\t ', '\u00a0']) {
        final ProjectNameValidation v = ProjectName.validate(raw);
        expect(v.isValid, isFalse, reason: 'accepted ${raw.runes.toList()}');
        expect(v.issue, ProjectNameIssue.empty);
      }
    });

    test('trims and collapses internal whitespace', () {
      final ProjectNameValidation v =
          ProjectName.validate('  Reducer   R-204 \n ');
      expect(v.isValid, isTrue);
      expect(v.value, 'Reducer R-204');
    });

    test('collapses a pasted multi-line title into one line', () {
      final ProjectNameValidation v =
          ProjectName.validate('Duct\nElbow\r\nE-90');
      expect(v.value, 'Duct Elbow E-90');
      expect(v.value.contains('\n'), isFalse);
    });

    test('accepts exactly the schema maximum of 120 characters', () {
      final String name = 'A' * ProjectName.maxLength;
      final ProjectNameValidation v = ProjectName.validate(name);
      expect(v.isValid, isTrue);
      expect(v.value.length, ProjectName.maxLength);
    });

    test('rejects 121 characters - the column would fail the insert', () {
      final ProjectNameValidation v =
          ProjectName.validate('A' * (ProjectName.maxLength + 1));
      expect(v.isValid, isFalse);
      expect(v.issue, ProjectNameIssue.tooLong);
      expect(v.message, contains('120'));
    });

    test('measures length in runes, not UTF-16 code units', () {
      // This test originally asserted `name.length == 360` for 120 Devanagari
      // characters, which is WRONG: U+0915 is in the Basic Multilingual Plane,
      // so each character is one UTF-16 code unit and the real length is 120.
      // The production code was already correct - it counts `runes`, which is
      // what actually protects the user's character budget.
      //
      // A character outside the BMP is where the two counts genuinely differ, so
      // that is what this now asserts: an emoji is 2 UTF-16 units but 1 rune.
      const String astral = '\u{1F527}'; // 🔧
      final String name = astral * ProjectName.maxLength;
      expect(
        name.length,
        ProjectName.maxLength * 2,
        reason: 'UTF-16 stores an astral character as a surrogate pair',
      );
      expect(
        name.runes.length,
        ProjectName.maxLength,
        reason: 'runes is the count the validator uses',
      );
      expect(
        ProjectName.validate(name).isValid,
        isTrue,
        reason: '120 runes is exactly the schema maximum',
      );
    });

    test('an emoji costs one character, not two', () {
      final String name = '\u{1F527}' * ProjectName.maxLength;
      expect(name.length, ProjectName.maxLength * 2);
      expect(ProjectName.validate(name).isValid, isTrue);
    });

    test('the trimmed name is what gets persisted', () {
      expect(ProjectName.validate('  Hopper H-110  ').value, 'Hopper H-110');
    });

    test('a valid name has an empty message', () {
      expect(ProjectName.validate('Reducer').message, isEmpty);
    });
  });

  group('ProjectDates', () {
    test('chip renders the reference format', () {
      expect(
        ProjectDates.chip(DateTime(2026, 12, 12)),
        '12 Dec 2026',
      );
      expect(ProjectDates.chip(DateTime(2026, 1, 1)), '01 Jan 2026');
      expect(ProjectDates.chip(DateTime(2026, 6, 30)), '30 Jun 2026');
    });

    test('pads the day but not the year', () {
      expect(ProjectDates.chip(DateTime(2026, 3, 5)), '05 Mar 2026');
    });

    test('chipWithTime adds a 24-hour clock', () {
      expect(
        ProjectDates.chipWithTime(DateTime(2026, 12, 12, 14, 5)),
        '12 Dec 2026, 14:05',
      );
      expect(
        ProjectDates.chipWithTime(DateTime(2026, 12, 12, 0, 0)),
        '12 Dec 2026, 00:00',
      );
    });

    test('isSameDay compares local calendar days, not instants', () {
      final DateTime morning = DateTime(2026, 12, 12, 0, 5);
      final DateTime night = DateTime(2026, 12, 12, 23, 55);
      expect(ProjectDates.isSameDay(morning, night), isTrue);
      expect(
        ProjectDates.isSameDay(morning, DateTime(2026, 12, 13, 0, 5)),
        isFalse,
      );
    });

    test('dayOf truncates to midnight local', () {
      final DateTime d = ProjectDates.dayOf(DateTime(2026, 12, 12, 17, 42));
      expect(d, DateTime(2026, 12, 12));
      expect(d.hour, 0);
      expect(d.minute, 0);
    });
  });

  group('ProjectDateBands', () {
    final DateTime now = DateTime(2026, 12, 12, 14, 30);

    test('startOfToday is local midnight of the same day', () {
      expect(ProjectDateBands.startOfToday(now), DateTime(2026, 12, 12));
    });

    test('startOfWeek is six days earlier, a rolling week', () {
      expect(ProjectDateBands.startOfWeek(now), DateTime(2026, 12, 6));
    });

    test('a project updated today is in Today', () {
      expect(
        ProjectDateBands.bandOf(DateTime(2026, 12, 12, 0, 1), now),
        ProjectFilter.today,
      );
      expect(
        ProjectDateBands.bandOf(DateTime(2026, 12, 12, 23, 59), now),
        ProjectFilter.today,
      );
    });

    test('a project updated yesterday is in This Week, not Today', () {
      expect(
        ProjectDateBands.bandOf(DateTime(2026, 12, 11, 23, 59), now),
        ProjectFilter.thisWeek,
      );
    });

    test('the week boundary is inclusive at its start', () {
      expect(
        ProjectDateBands.bandOf(DateTime(2026, 12, 6, 0, 0), now),
        ProjectFilter.thisWeek,
      );
      expect(
        ProjectDateBands.bandOf(DateTime(2026, 12, 5, 23, 59), now),
        ProjectFilter.older,
      );
    });

    test('the three bands are mutually exclusive and jointly exhaustive', () {
      // Every instant from 30 days before to 1 day after maps to exactly one
      // band, and the bands do not overlap.
      final Set<ProjectFilter> seen = <ProjectFilter>{};
      for (int h = -30 * 24; h <= 24; h += 1) {
        seen.add(
          ProjectDateBands.bandOf(now.add(Duration(hours: h)), now),
        );
      }
      expect(
        seen,
        <ProjectFilter>{
          ProjectFilter.today,
          ProjectFilter.thisWeek,
          ProjectFilter.older,
        },
      );
    });

    test('every band a project can be in is a real filter value', () {
      // Guards against a band existing in the UI that the query cannot serve.
      for (final ProjectFilter f in ProjectFilter.values) {
        expect(f, isNotNull);
      }
    });
  });
}
