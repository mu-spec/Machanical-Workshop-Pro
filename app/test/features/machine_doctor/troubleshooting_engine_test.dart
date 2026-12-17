/// Troubleshooting engine — deterministic branches, backtracking,
/// unknown answers, supported/contradicted standing and the honest
/// insufficient-information state. Pure Dart, no I/O.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/features/machine_doctor/domain/knowledge_catalog.dart';
import 'package:mwp_workshop/features/machine_doctor/domain/knowledge_types.dart';
import 'package:mwp_workshop/features/machine_doctor/domain/troubleshooting_engine.dart';

KnowledgeRecord _record() =>
    findRecord(
      family: EquipmentFamily.pump,
      symptom: SymptomCategory.noise,
    )!;

void main() {
  group('troubleshooting engine', () {
    test('a fresh run asks the safety gate first', () {
      final EngineView view = evaluate(_record(), <String, Answer>{});
      expect(view.screening.escalate, isFalse);
      expect(view.nextQuestionId, 'pump-noise-g1');
      expect(view.answeredCount, 0);
      expect(view.isComplete, isFalse);
    });

    test('passing the gate moves to the first ordinary question', () {
      final EngineView view = evaluate(
        _record(),
        <String, Answer>{
          'pump-noise-g1': const Answer(
            questionId: 'pump-noise-g1',
            value: AnswerValue.no,
            label: 'No',
          ),
        },
      );
      expect(view.screening.escalate, isFalse);
      expect(view.nextQuestionId, 'pump-noise-q1');
    });

    test('a cleared safety answer is not evidence about a cause', () {
      final EngineView view = evaluate(_record(), <String, Answer>{
        'pump-noise-g1': const Answer(
            questionId: 'pump-noise-g1', value: AnswerValue.no, label: 'No'),
      });
      for (final CauseView cause in view.causeViews) {
        expect(cause.standing, CauseStanding.possible);
        expect(cause.evidence, isEmpty);
        expect(cause.gaps, isEmpty);
      }
    });

    test('observations move causes between possible and supported', () {
      final Map<String, Answer> answers = <String, Answer>{
        'pump-noise-g1': const Answer(
          questionId: 'pump-noise-g1',
          value: AnswerValue.no,
          label: 'No',
        ),
        'pump-noise-q1': const Answer(
          questionId: 'pump-noise-q1',
          value: AnswerValue.observation,
          observationId: 'louder-as-flow-drops',
          label: 'louder-as-flow-drops',
        ),
      };
      final EngineView view = evaluate(_record(), answers);
      final CauseView cavitation = view.causeViews.firstWhere(
        (CauseView c) => c.cause.id == 'pump-noise-c1',
      );
      expect(cavitation.standing, CauseStanding.supported);
      expect(cavitation.evidence, contains('louder-as-flow-drops'));
      final CauseView bearing = view.causeViews.firstWhere(
        (CauseView c) => c.cause.id == 'pump-noise-c2',
      );
      expect(bearing.standing, CauseStanding.contradicted);
      expect(bearing.gaps, contains('louder-as-flow-drops'));
    });

    test('backtracking: removing an answer re-evaluates from scratch', () {
      final Map<String, Answer> withAnswer = <String, Answer>{
        'pump-noise-g1': const Answer(
          questionId: 'pump-noise-g1',
          value: AnswerValue.no,
          label: 'No',
        ),
        'pump-noise-q1': const Answer(
          questionId: 'pump-noise-q1',
          value: AnswerValue.observation,
          observationId: 'louder-as-flow-drops',
          label: 'louder-as-flow-drops',
        ),
      };
      expect(
        evaluate(_record(), withAnswer).causeViews.firstWhere(
              (CauseView c) => c.cause.id == 'pump-noise-c1',
            ).standing,
        CauseStanding.supported,
      );
      final Map<String, Answer> removed =
          Map<String, Answer>.from(withAnswer)..remove('pump-noise-q1');
      final CauseView after = evaluate(_record(), removed)
          .causeViews
          .firstWhere((CauseView c) => c.cause.id == 'pump-noise-c1');
      expect(after.standing, CauseStanding.possible);
      expect(after.evidence, isEmpty);
    });

    test('unknown answers are counted and never treated as safe evidence',
        () {
      final Map<String, Answer> answers = <String, Answer>{
        'pump-noise-g1': const Answer(
          questionId: 'pump-noise-g1',
          value: AnswerValue.no,
          label: 'No',
        ),
        'pump-noise-q3': const Answer(
          questionId: 'pump-noise-q3',
          value: AnswerValue.unknown,
          label: 'Unknown',
        ),
      };
      final EngineView view = evaluate(_record(), answers);
      expect(view.unknownCount, 1);
      final CauseView cavitation = view.causeViews.firstWhere(
        (CauseView c) => c.cause.id == 'pump-noise-c1',
      );
      expect(cavitation.evidence, isEmpty,
          reason: 'unknown must never support a cause');
    });

    test('answering everything completes with an uncertainty statement', () {
      final Map<String, Answer> answers = <String, Answer>{
        for (final SafetyQuestion g in _record().safetyGate)
          g.id: Answer(questionId: g.id, value: AnswerValue.no, label: 'No'),
        'pump-noise-q1': const Answer(
          questionId: 'pump-noise-q1',
          value: AnswerValue.observation,
          observationId: 'unchanged',
          label: 'unchanged',
        ),
        'pump-noise-q2': const Answer(
          questionId: 'pump-noise-q2',
          value: AnswerValue.observation,
          observationId: 'steady-normal',
          label: 'steady-normal',
        ),
        'pump-noise-q3': const Answer(
          questionId: 'pump-noise-q3',
          value: AnswerValue.no,
          label: 'No',
        ),
      };
      final EngineView view = evaluate(_record(), answers);
      expect(view.isComplete, isTrue);
      expect(view.nextQuestionId, isNull);
      expect(view.uncertainty, isNotEmpty);
      expect(view.causeViews, isNotEmpty);
    });

    test('no reviewed record for a filtered component is a null lookup', () {
      final KnowledgeRecord? none = findRecord(
        family: EquipmentFamily.pump,
        symptom: SymptomCategory.noise,
        component: 'zzz-no-such-component',
      );
      expect(none, isNull);
    });

    test('cause matching keys are exactly observation ids or answer names',
        () {
      final Set<String> valid = <String>{
        'yes',
        'no',
        'unknown',
        for (final KnowledgeRecord r in kKnowledgeRecords)
          for (final Question q in r.questions) ...q.observations,
      };
      for (final KnowledgeRecord r in kKnowledgeRecords) {
        for (final PossibleCause c in r.causes) {
          for (final String key in <String>[...c.supports, ...c.contradicts]) {
            expect(
              valid,
              contains(key),
              reason: 'dead evidence key "$key" in ${r.id}/${c.id}',
            );
          }
        }
      }
    });
  });
}
