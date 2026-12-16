/// The knowledge catalogue: stable ids, family coverage, sources and the
/// review-status gate (draft records are never runnable).
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/features/machine_doctor/domain/knowledge_catalog.dart';
import 'package:mwp_workshop/features/machine_doctor/domain/knowledge_types.dart';

void main() {
  group('knowledge catalogue', () {
    test('ships twelve reviewed records, two per family', () {
      expect(kKnowledgeRecords, hasLength(12));
      for (final EquipmentFamily f in EquipmentFamily.values) {
        expect(
          recordsFor(f).where((KnowledgeRecord r) => r.runnable).length,
          2,
          reason: '${f.name} must have two runnable records',
        );
      }
    });

    test('ids are stable and versioned', () {
      final Set<String> ids = <String>{};
      for (final KnowledgeRecord r in kKnowledgeRecords) {
        expect(r.id, endsWith('.v1'));
        expect(ids.add(r.id), isTrue, reason: 'duplicate id ${r.id}');
        expect(r.recordVersion, 1);
      }
    });

    test('every shipped record is reachable (draft is hidden, none are)',
        () {
      for (final KnowledgeRecord r in kKnowledgeRecords) {
        expect(r.runnable, isTrue,
            reason: '${r.id} must not be draft — a draft is never offered');
        expect(r.reviewStatus, isNot(ReviewStatus.draft));
      }
      expect(
        findRecord(
          family: EquipmentFamily.pump,
          symptom: SymptomCategory.noise,
        ),
        isNotNull,
      );
    });

    test('every record carries sources with a document name', () {
      for (final KnowledgeRecord r in kKnowledgeRecords) {
        expect(r.sources, isNotEmpty, reason: '${r.id} needs provenance');
        for (final SourceRef s in r.sources) {
          expect(s.document, isNotEmpty);
          expect(s.section, isNotEmpty);
        }
      }
    });

    test('every record has a safety gate and stop conditions', () {
      for (final KnowledgeRecord r in kKnowledgeRecords) {
        expect(r.safetyGate, isNotEmpty, reason: '${r.id} gate');
        expect(r.stopConditions, isNotEmpty, reason: '${r.id} stops');
        expect(r.escalation, isNotEmpty, reason: '${r.id} escalation');
        expect(r.causes, isNotEmpty, reason: '${r.id} causes');
      }
    });
  });
}
