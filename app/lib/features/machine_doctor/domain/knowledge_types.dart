/// Troubleshooting knowledge types (Phase 07, m60/m61).
///
/// Every record is a reviewed decision structure, not a probability model:
/// stable id, equipment family, component applicability, symptom, operating
/// context, differentiating questions, possible causes with supporting and
/// contradictory observations, safe next steps, stop conditions, hazards,
/// source reference + revision and a review status. The engine in
/// `troubleshooting_engine.dart` only ever reads these shapes; the catalogue
/// in `knowledge_catalog.dart` is the only producer in this build.
library;

/// The six approved equipment families.
enum EquipmentFamily {
  pump('Pumps', 'pumps'),
  compressor('Compressors', 'compressors'),
  fan('Fans', 'fans'),
  gearbox('Gearboxes', 'gearboxes'),
  conveyor('Conveyors', 'conveyors'),
  hydraulic('Hydraulic equipment', 'hydraulic');

  const EquipmentFamily(this.label, this.slug);

  final String label;
  final String slug;
}

/// The symptom categories the approved content covers.
enum SymptomCategory {
  noise('Unusual noise'),
  vibration('Excessive vibration'),
  temperature('Elevated temperature'),
  performance('Reduced performance'),
  leakage('Leakage'),
  abnormalBehaviour('Abnormal operating behaviour'),
  unexpectedShutdown('Unexpected shutdown');

  const SymptomCategory(this.label);

  final String label;
}

/// Applicable hazards. Named exactly as the safety review lists them so a
/// screen never paraphrases a hazard into something softer.
enum Hazard {
  unexpectedMovement('Unexpected machine movement'),
  electrical('Electrical hazard'),
  storedPressure('Stored pressure'),
  hotSurfaces('Hot surfaces'),
  rotatingComponents('Rotating components'),
  hydraulicInjection('Hydraulic injection hazard'),
  suspendedLoad('Suspended or unsupported load'),
  fireOrSmoke('Fire or smoke'),
  damagedGuards('Damaged protective guards');

  const Hazard(this.label);

  final String label;
}

/// Answer to one question. `observation` carries the chosen observation id
/// from the question's own list — never free text, so matching stays
/// deterministic.
enum AnswerValue { yes, no, unknown, observation }

/// One preserved answer. Answers are the investigation history: backtracking
/// removes entries and the engine re-evaluates from scratch.
class Answer {
  const Answer({
    required this.questionId,
    required this.value,
    this.observationId,
    this.label = '',
  });

  final String questionId;
  final AnswerValue value;

  /// Set when [value] is [AnswerValue.observation]; indexes the question's
  /// `observations` list.
  final String? observationId;

  /// Human-readable chosen text (for history and reports).
  final String label;

  Map<String, Object?> toJson() => <String, Object?>{
        'q': questionId,
        'v': value.name,
        'o': observationId,
        'l': label,
      };

  static Answer fromJson(Map<String, Object?> json) => Answer(
        questionId: json['q']! as String,
        value: AnswerValue.values.firstWhere(
          (AnswerValue v) => v.name == json['v'],
          orElse: () => AnswerValue.unknown,
        ),
        observationId: json['o'] as String?,
        label: json['l'] as String? ?? '',
      );
}

/// A safety-gate question. Asked **before** ordinary troubleshooting: an
/// answer in [escalateOn] stops the run and routes to safe-stop / qualified
/// service guidance. `unknown` escalates on gates where guessing would be
/// dangerous (the engine never treats "unknown" as "safe").
class SafetyQuestion {
  const SafetyQuestion({
    required this.id,
    required this.text,
    required this.escalateOn,
    required this.hazards,
    required this.stopGuidance,
    this.escalateOnUnknown = true,
  });

  final String id;
  final String text;
  final Set<AnswerValue> escalateOn;
  final Set<Hazard> hazards;
  final String stopGuidance;
  final bool escalateOnUnknown;
}

/// A differentiating question with closed choices only.
class Question {
  const Question({
    required this.id,
    required this.text,
    this.observations = const <String>[],
  });

  final String id;
  final String text;

  /// Observation choices for [AnswerValue.observation] answers — stable ids
  /// used by the catalogue's supporting/contradictory lists.
  final List<String> observations;
}

/// One possible cause — never presented as a confirmed diagnosis.
class PossibleCause {
  const PossibleCause({
    required this.id,
    required this.title,
    required this.detail,
    this.supports = const <String>[],
    this.contradicts = const <String>[],
    this.hazards = const <Hazard>[],
    this.safeSteps = const <String>[],
    this.stopConditions = const <String>[],
  });

  final String id;
  final String title;
  final String detail;

  /// Answer labels / observation ids that increase consistency with this
  /// cause (evidence), and ones that reduce it. Matching is exact and
  /// deterministic — no weights, no scores.
  final List<String> supports;
  final List<String> contradicts;
  final List<Hazard> hazards;
  final List<String> safeSteps;
  final List<String> stopConditions;
}

/// Provenance for one source document.
class SourceRef {
  const SourceRef({
    required this.document,
    required this.section,
    this.revision,
    this.reviewStatus = ReviewStatus.sourced,
    this.note = '',
  });

  final String document;
  final String section;
  final String? revision;
  final ReviewStatus reviewStatus;
  final String note;
}

/// Review gate. Only [sourced] and [approved] records are reachable by the
/// runner; [draft] content is written but never offered. [approved] is
/// reserved for the independent technical reviewer whose sign-off remains a
/// public-release requirement.
enum ReviewStatus { draft, sourced, approved }

/// One versioned knowledge record.
class KnowledgeRecord {
  const KnowledgeRecord({
    required this.id,
    required this.family,
    required this.components,
    required this.symptom,
    required this.symptomText,
    required this.context,
    required this.safetyGate,
    required this.questions,
    required this.causes,
    required this.nextSteps,
    required this.escalation,
    required this.stopConditions,
    required this.sources,
    this.recordVersion = 1,
    this.reviewStatus = ReviewStatus.sourced,
  });

  final String id;
  final EquipmentFamily family;
  final List<String> components;
  final SymptomCategory symptom;
  final String symptomText;
  final String context;
  final List<SafetyQuestion> safetyGate;
  final List<Question> questions;
  final List<PossibleCause> causes;
  final List<String> nextSteps;
  final String escalation;
  final List<String> stopConditions;
  final List<SourceRef> sources;
  final int recordVersion;
  final ReviewStatus reviewStatus;

  bool get runnable => reviewStatus != ReviewStatus.draft;
}
