/// Checklist definitions: item states, honest notices, and the rule that
/// nothing auto-completes (completion lives in the repository call).
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/features/machine_doctor/domain/checklists.dart';

void main() {
  group('checklists', () {
    test('six reviewed checklists with unique keys and items', () {
      expect(kChecklists, hasLength(6));
      final Set<String> keys = <String>{};
      for (final ChecklistDefinition def in kChecklists) {
        expect(keys.add(def.key), isTrue, reason: 'duplicate ${def.key}');
        expect(def.title, isNotEmpty);
        expect(def.applicability, isNotEmpty);
        expect(def.prerequisites, isNotEmpty,
            reason: '${def.key} must show safety prerequisites');
        expect(def.items, isNotEmpty);
        final Set<String> itemKeys = <String>{};
        for (final ChecklistItem item in def.items) {
          expect(itemKeys.add(item.key), isTrue,
              reason: 'duplicate item ${item.key} in ${def.key}');
          expect(item.description, isNotEmpty);
          expect(item.initial, InspectionOutcome.notInspected,
              reason: 'items start not inspected — never pre-judged');
        }
      }
    });

    test('the honest completion statements exist verbatim', () {
      expect(kInspectionNoClearanceStatement, contains('not a safety certificate'));
      expect(kInspectionIllustrativeNotice, contains('risk assessment'));
    });
  });
}
