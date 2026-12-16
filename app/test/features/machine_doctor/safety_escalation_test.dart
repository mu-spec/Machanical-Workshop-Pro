/// The safety gate: a triggering answer stops the run with the exact
/// hazards and stop guidance — before any ordinary question is offered.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/features/machine_doctor/domain/knowledge_catalog.dart';
import 'package:mwp_workshop/features/machine_doctor/domain/knowledge_types.dart';
import 'package:mwp_workshop/features/machine_doctor/domain/troubleshooting_engine.dart';

KnowledgeRecord _record() => findRecord(
      family: EquipmentFamily.pump,
      symptom: SymptomCategory.noise,
    )!;

void main() {
  group('safety escalation', () {
    test('a clear screen changes nothing', () {
      final SafetyScreening s = screen(_record(), <String, Answer>{});
      expect(s.escalate, isFalse);
      expect(s.hazards, isEmpty);
      expect(s.triggered, isEmpty);
    });

    test('answering yes on the gate escalates with exact hazards', () {
      final Map<String, Answer> answers = <String, Answer>{
        'pump-noise-g1': const Answer(
          questionId: 'pump-noise-g1',
          value: AnswerValue.yes,
          label: 'Yes',
        ),
      };
      final SafetyScreening s = screen(_record(), answers);
      expect(s.escalate, isTrue);
      expect(s.hazards, contains(Hazard.fireOrSmoke));
      expect(s.hazards, contains(Hazard.electrical));
      expect(s.guidance, contains('isolate power'));
      expect(s.triggered, <String>['pump-noise-g1']);

      final EngineView view = evaluate(_record(), answers);
      expect(view.screening.escalate, isTrue,
          reason: 'evaluate must surface the same gate result');
    });

    test('unknown escalates where guessing would be dangerous', () {
      final SafetyScreening s = screen(
        _record(),
        <String, Answer>{
          'pump-noise-g1': const Answer(
            questionId: 'pump-noise-g1',
            value: AnswerValue.unknown,
            label: 'Unknown',
          ),
        },
      );
      expect(s.escalate, isTrue,
          reason: 'the engine never treats unknown as safe');
    });

    test('a no answer keeps the gate open', () {
      final SafetyScreening s = screen(
        _record(),
        <String, Answer>{
          'pump-noise-g1': const Answer(
            questionId: 'pump-noise-g1',
            value: AnswerValue.no,
            label: 'No',
          ),
        },
      );
      expect(s.escalate, isFalse);
      expect(s.triggered, isEmpty);
    });
  });
}
