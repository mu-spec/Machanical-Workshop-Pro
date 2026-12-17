/// The deterministic troubleshooting engine (Phase 07, m60/m61).
///
/// Pure functions over [KnowledgeRecord] and the caller's answer map:
///
///  * **Safety first** — [screen] evaluates the record's safety gate before
///    any ordinary question. A stop-and-escalate outcome never proceeds to
///    cause assessment.
///  * **Deterministic branching** — [evaluate] re-derives everything from
///    (record, answers). Backtracking is "remove an answer and call again":
///    there is no cached conclusion that could outlive the evidence that
///    produced it.
///  * **No scores** — a cause is `possible`, `supported` (at least one
///    supporting answer matched) or `contradicted` (any contradictory answer
///    matched). Nothing is ever "confirmed", and no percentage exists.
///  * **Honest absence** — callers get `null` from the catalogue lookup when
///    no reviewed record matches; the UI shows an insufficient-information
///    state instead of improvising.
library;

import 'knowledge_types.dart';

/// Outcome of the pre-troubleshooting safety screen.
class SafetyScreening {
  const SafetyScreening({
    required this.escalate,
    required this.hazards,
    required this.guidance,
    required this.triggered,
  });

  final bool escalate;
  final List<Hazard> hazards;
  final String guidance;

  /// The safety question id(s) that triggered the stop, for history.
  final List<String> triggered;

  static const SafetyScreening clear = SafetyScreening(
    escalate: false,
    hazards: <Hazard>[],
    guidance: '',
    triggered: <String>[],
  );
}

/// How a cause stands given the preserved answers.
enum CauseStanding { possible, supported, contradicted }

/// One cause as the engine currently sees it.
class CauseView {
  const CauseView({
    required this.cause,
    required this.standing,
    required this.evidence,
    required this.gaps,
  });

  final PossibleCause cause;
  final CauseStanding standing;

  /// Exact answer labels / observation ids that matched `supports`.
  final List<String> evidence;

  /// Matching entries from `contradicts` (why it is challenged).
  final List<String> gaps;
}

/// The full, reproducible view of an investigation at its current answers.
class EngineView {
  const EngineView({
    required this.screening,
    required this.nextQuestionId,
    required this.causeViews,
    required this.answeredCount,
    required this.unknownCount,
    required this.isComplete,
    required this.uncertainty,
  });

  final SafetyScreening screening;

  /// Next unanswered safety-gate question first, then the next ordinary
  /// question; null when everything applicable has been answered.
  final String? nextQuestionId;
  final List<CauseView> causeViews;
  final int answeredCount;
  final int unknownCount;
  final bool isComplete;
  final String uncertainty;
}

/// Runs the safety gate alone. Used by the runner to show the stop state
/// before any ordinary question is offered.
SafetyScreening screen(KnowledgeRecord record, Map<String, Answer> answers) {
  final List<Hazard> hazards = <Hazard>[];
  final List<String> triggered = <String>[];
  String guidance = '';
  for (final SafetyQuestion gate in record.safetyGate) {
    final Answer? a = answers[gate.id];
    if (a == null) continue;
    final bool stop = switch (a.value) {
      AnswerValue.yes => gate.escalateOn.contains(AnswerValue.yes),
      AnswerValue.no => gate.escalateOn.contains(AnswerValue.no),
      AnswerValue.unknown => gate.escalateOnUnknown ||
          gate.escalateOn.contains(AnswerValue.unknown),
      AnswerValue.observation =>
        gate.escalateOn.contains(AnswerValue.observation),
    };
    if (stop) {
      triggered.add(gate.id);
      hazards.addAll(gate.hazards);
      if (guidance.isEmpty) guidance = gate.stopGuidance;
    }
  }
  if (triggered.isEmpty) return SafetyScreening.clear;
  // Stable order: catalogue declaration order, de-duplicated.
  final List<Hazard> unique = <Hazard>[];
  for (final Hazard h in record.safetyGate.expand((SafetyQuestion g) => g.hazards)) {
    if (hazards.contains(h) && !unique.contains(h)) unique.add(h);
  }
  return SafetyScreening(
    escalate: true,
    hazards: unique,
    guidance: guidance,
    triggered: triggered,
  );
}

/// The complete evaluation: safety screen, next question and every cause
/// with its standing. Pure — the same inputs always produce the same view.
EngineView evaluate(KnowledgeRecord record, Map<String, Answer> answers) {
  final SafetyScreening screening = screen(record, answers);

  String? next;
  if (!screening.escalate) {
    for (final SafetyQuestion gate in record.safetyGate) {
      if (!answers.containsKey(gate.id)) {
        next = gate.id;
        break;
      }
    }
    if (next == null) {
      for (final Question q in record.questions) {
        if (!answers.containsKey(q.id)) {
          next = q.id;
          break;
        }
      }
    }
  }

  final List<CauseView> views = <CauseView>[];
  if (!screening.escalate) {
    for (final PossibleCause cause in record.causes) {
      final List<String> evidence = <String>[];
      final List<String> gaps = <String>[];
      bool contradicted = false;
      for (final Question question in record.questions) {
        final Answer? a = answers[question.id];
        if (a == null) continue;
        // Safety-gate responses are not diagnostic observations. In
        // particular, a safe 'no' must not contradict an unrelated cause.
        // Exact, deterministic key: the chosen observation id, else the
        // answer value name ('yes' | 'no' | 'unknown'). The catalogue
        // declares which keys support or contradict each cause; "unknown"
        // is never listed, so an unknown answer never discriminates.
        final String key = a.observationId ?? a.value.name;
        if (key == 'unknown') continue;
        if (cause.supports.contains(key)) evidence.add(key);
        if (cause.contradicts.contains(key)) {
          contradicted = true;
          gaps.add(key);
        }
      }
      views.add(CauseView(
        cause: cause,
        standing: contradicted
            ? CauseStanding.contradicted
            : (evidence.isNotEmpty
                ? CauseStanding.supported
                : CauseStanding.possible),
        evidence: evidence,
        gaps: gaps,
      ));
    }
  }

  int unknown = 0;
  for (final Answer a in answers.values) {
    if (a.value == AnswerValue.unknown) unknown += 1;
  }

  final int total = record.safetyGate.length + record.questions.length;
  final bool complete = answers.length >= total && !screening.escalate;
  final String uncertainty;
  if (screening.escalate) {
    uncertainty = 'Stopped for safety — no causes are assessed.';
  } else {
    final int possible = views
        .where((CauseView v) => v.standing != CauseStanding.contradicted)
        .length;
    uncertainty = complete
        ? '$possible cause(s) remain consistent with every answer. '
            'None is confirmed — inspection required.'
        : '${answers.length} of $total answers recorded; '
            '$possible cause(s) currently consistent.';
  }

  return EngineView(
    screening: screening,
    nextQuestionId: next,
    causeViews: views,
    answeredCount: answers.length,
    unknownCount: unknown,
    isComplete: complete,
    uncertainty: uncertainty,
  );
}

/// Question text lookup used by the runner and the history view.
Question? findQuestion(KnowledgeRecord record, String questionId) {
  for (final SafetyQuestion g in record.safetyGate) {
    if (g.id == questionId) {
      return Question(id: g.id, text: g.text);
    }
  }
  for (final Question q in record.questions) {
    if (q.id == questionId) return q;
  }
  return null;
}
