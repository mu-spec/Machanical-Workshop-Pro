/// Shared scaffolding for the eight fabrication engines: the request
/// envelope they all receive, the abstract engine contract, and the
/// helpers that turn raw contours into a metrically consistent
/// [PatternPiece] / [PatternDesign] (areas computed analytically from the
/// contours themselves, never from bounding boxes).
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../geometry/geom_ops.dart';
import '../geometry/geom_types.dart';
import '../geometry/vec.dart';
import '../pattern/pattern_dto.dart';

/// Everything an engine needs to generate one pattern. The editor
/// resolves entered values + units into [canonical] (metres / radians)
/// before calling; engines validate canonical values and never do unit
/// conversion themselves.
class EngineRequest {
  const EngineRequest({
    required this.enteredValues,
    required this.enteredUnits,
    required this.canonical,
    required this.selects,
    required this.allowances,
    required this.material,
    required this.thicknessM,
    required this.quantity,
    required this.designId,
    required this.revision,
    required this.generatedAt,
    this.notes = const <String>[],
  });

  /// Field id → number exactly as the user typed it.
  final Map<String, double> enteredValues;

  /// Field id → unit symbol (`'mm'`, `'in'`, `'°'`, `'pcs'` …).
  final Map<String, String> enteredUnits;

  /// Field id → canonical SI value (metres for lengths, radians for
  /// angles, plain numbers for counts).
  final Map<String, double> canonical;

  /// Named selects (`seamPosition`, `unitSystem` …).
  final Map<String, String> selects;

  final AllowanceSet allowances;
  final MaterialSnapshot material;
  final double thicknessM;
  final int quantity;
  final String designId;
  final int revision;
  final DateTime generatedAt;
  final List<String> notes;
}

/// Contract every family engine implements.
abstract class FabricationEngine {
  /// Stable family id (`'cylinder'`, `'elbow'` …) — matches routes,
  /// saved designs and search.
  String get familyId;

  /// Engine identity written into every pattern (`'f01-cylinder'` …).
  String get engineId;

  /// Bump when the maths changes so saved designs can be recognised as
  /// historical without silent recalculation.
  int get engineVersion;

  /// Generate a pattern, refuse honestly, or report invalid inputs.
  GenerationOutcome generate(EngineRequest request);

  /// Display mesh for the 3D orbit view (m43): triangle soup in
  /// component space, built at the outer surface for legibility. Preview
  /// only — the flat pattern from [generate] remains the neutral
  /// development that exports. Deterministic from the design's canonical
  /// dimensions, so nothing bulky is persisted in the DTO.
  List<Vec3> buildMesh(PatternDesign design);
}

// ── Shared helpers ──────────────────────────────────────────────────────────

/// Deterministic fingerprint of the inputs a pattern was generated from.
/// The editor compares it against the live input state to decide whether
/// a displayed pattern is stale — never re-derives geometry from it.
String inputFingerprint(EngineRequest r) {
  final Map<String, Object?> payload = <String, Object?>{
    'entered': r.enteredValues,
    'units': r.enteredUnits,
    'canonical': r.canonical,
    'selects': r.selects,
    'thicknessM': r.thicknessM,
    'quantity': r.quantity,
    'allowances': r.allowances.toJson(),
    'materialId': r.material.materialId,
    'materialRevision': r.material.revision,
  };
  final Digest d = sha256.convert(utf8.encode(jsonEncode(payload)));
  return d.toString().substring(0, 32);
}

/// Build a piece from its contours, computing every metric analytically:
///
///  * gross area = Σ |outer contour areas| (exact line+arc integration);
///  * net area   = gross − Σ |hole areas|;
///  * perimeter / cut path = Σ cut-contour lengths (annotations excluded);
///  * bbox = exact union of contour bounding boxes.
///
/// [outer] must be non-empty; holes must lie inside an outer contour
/// (callers validate containment before building).
PatternPiece buildPiece({
  required String pieceId,
  required String label,
  required int index,
  required List<Contour2> outer,
  List<Contour2> holes = const <Contour2>[],
  List<LineAnnotation> lines = const <LineAnnotation>[],
  List<DimensionAnnotation> dimensions = const <DimensionAnnotation>[],
}) {
  double gross = 0;
  double perimeter = 0;
  final List<BBox2> boxes = <BBox2>[];
  for (final Contour2 c in outer) {
    gross += contourAbsArea(c);
    perimeter += c.length;
    boxes.add(contourBBox(c));
  }
  double holeArea = 0;
  for (final Contour2 h in holes) {
    holeArea += contourAbsArea(h);
    perimeter += h.length;
    boxes.add(contourBBox(h));
  }
  return PatternPiece(
    pieceId: pieceId,
    label: label,
    index: index,
    outerContours: outer,
    holes: holes,
    lines: lines,
    dimensions: dimensions,
    netAreaM2: gross - holeArea,
    grossAreaM2: gross,
    perimeterM: perimeter,
    cutPathLengthM: perimeter,
    bbox: BBox2.union(boxes),
  );
}

/// Assemble the pattern document around already-built pieces.
PatternDesign buildDesign({
  required EngineRequest request,
  required FabricationEngine engine,
  required List<PatternPiece> pieces,
  required PatternValidation validation,
  required ApproximationInfo approximation,
  required List<String> references,
  List<String> notes = const <String>[],
}) {
  return PatternDesign(
    designId: request.designId,
    revision: request.revision,
    familyId: engine.familyId,
    engineId: engine.engineId,
    engineVersion: engine.engineVersion,
    enteredValues: Map<String, double>.unmodifiable(request.enteredValues),
    enteredUnits: Map<String, String>.unmodifiable(request.enteredUnits),
    canonicalDims: Map<String, double>.unmodifiable(request.canonical),
    material: request.material,
    thicknessM: request.thicknessM,
    quantity: request.quantity,
    pieces: pieces,
    allowances: request.allowances,
    validation: validation,
    approximation: approximation,
    references: references,
    inputFingerprint: inputFingerprint(request),
    generatedAt: request.generatedAt,
    notes: <String>[...request.notes, ...notes],
  );
}

/// Millimetres with stable precision for annotation text (engines label
/// dimensions in mm regardless of the unit the user typed — the entered
/// unit travels separately in `enteredUnits`).
String formatMm(double metres) {
  final double mm = metres * 1000;
  return '${mm.toStringAsFixed(mm.abs() >= 100 ? 1 : 2)} mm';
}

/// Standard validation-issue constructor for a bad input field.
ValidationIssue badField(String field, String code, String message) =>
    ValidationIssue(code: code, message: message, field: field);

/// Pattern whose structural checks failed — status `invalidInput`.
GenerationOutcome invalidOutcome(List<ValidationIssue> issues) =>
    GenerationOutcome(issues: issues);

/// Wrap a pattern that could not be developed (m47 state): the design
/// already carries `validation.status == nonDevelopable` with its own
/// issues; the outcome simply exposes them alongside it.
GenerationOutcome nonDevelopable(PatternDesign design) {
  assert(design.validation.status == PatternStatus.nonDevelopable);
  return GenerationOutcome(
    design: design,
    issues: design.validation.issues,
  );
}
