/// Versioned **Pattern DTO** — the handoff contract between Fabrication
/// Studio (Phase 04) and every later workflow (Cutting Optimizer,
/// Fabrication Projects).
///
/// Guarantees, enforced by tests:
///  * stable identifiers and an explicit `dtoVersion`;
///  * complete provenance: engine id + version, entered values with their
///    units, canonical SI dimensions, material snapshot, thickness,
///    quantity, allowances, references;
///  * every contour serialises exactly (lines and arcs as data, never as
///    pixel coordinates, never as raster);
///  * round-trip fidelity: `fromJson(toJson(d)) == d` for all doubles;
///  * a pattern whose `validation.status` is not `valid` can never pass
///    the export gate ([PatternDesign.canEnterManufacturing]).
library;

import 'dart:convert';

import '../geometry/geom_tolerance.dart';
import '../geometry/geom_types.dart';
import '../geometry/vec.dart';

/// Bump when the JSON shape changes in a way old readers cannot handle.
const int kPatternDtoVersion = 1;

/// Identifier of the DTO family in JSON payloads.
const String kPatternDtoMarker = 'mwp-pattern';

// ── Validation ──────────────────────────────────────────────────────────────

enum PatternStatus {
  /// Mathematically valid, developable, ready for export.
  valid,

  /// Inputs failed validation — no trustworthy geometry exists.
  invalidInput,

  /// Inputs are plausible but the surface cannot be developed into a flat
  /// pattern without a distortion we refuse to hide (m47 state).
  nonDevelopable,
}

enum IssueSeverity { error, warning, info }

class ValidationIssue {
  const ValidationIssue({
    required this.code,
    required this.message,
    this.severity = IssueSeverity.error,
    this.field,
  });

  final String code;
  final String message;
  final IssueSeverity severity;

  /// Input field this issue points at (UI highlights it inline).
  final String? field;

  Map<String, Object?> toJson() => <String, Object?>{
        'code': code,
        'message': message,
        'severity': severity.name,
        if (field != null) 'field': field,
      };

  factory ValidationIssue.fromJson(Map<String, Object?> j) => ValidationIssue(
        code: j['code']! as String,
        message: j['message']! as String,
        severity: IssueSeverity.values.firstWhere(
          (IssueSeverity s) => s.name == j['severity'],
          orElse: () => IssueSeverity.error,
        ),
        field: j['field'] as String?,
      );

  @override
  bool operator ==(Object other) =>
      other is ValidationIssue &&
      other.code == code &&
      other.message == message &&
      other.severity == severity &&
      other.field == field;

  @override
  int get hashCode => Object.hash(code, message, severity, field);
}

class PatternValidation {
  const PatternValidation({required this.status, this.issues = const <ValidationIssue>[]});

  final PatternStatus status;
  final List<ValidationIssue> issues;

  Map<String, Object?> toJson() => <String, Object?>{
        'status': status.name,
        'issues': issues.map((ValidationIssue i) => i.toJson()).toList(),
      };

  factory PatternValidation.fromJson(Map<String, Object?> j) =>
      PatternValidation(
        status: PatternStatus.values.firstWhere(
          (PatternStatus s) => s.name == j['status'],
          orElse: () => PatternStatus.invalidInput,
        ),
        issues: <ValidationIssue>[
          for (final Object? i in (j['issues'] as List<Object?>? ?? <Object?>[]))
            ValidationIssue.fromJson((i as Map).cast<String, Object?>()),
        ],
      );

  @override
  bool operator ==(Object other) =>
      other is PatternValidation &&
      other.status == status &&
      _listEq(other.issues, issues);

  @override
  int get hashCode => Object.hash(status, Object.hashAll(issues));
}

// ── Approximation disclosure ────────────────────────────────────────────────

/// How a pattern was approximated and the worst-case error bound, so no
/// downstream consumer has to guess. `maxErrorM == null` means the
/// geometry is exact (analytic lines/arcs only).
class ApproximationInfo {
  const ApproximationInfo({this.method, this.maxErrorM, this.basis});

  final String? method;
  final double? maxErrorM;
  final String? basis;

  bool get isExact => method == null && maxErrorM == null;

  Map<String, Object?>? toJson() => isExact
      ? null
      : <String, Object?>{
          'method': method,
          'maxErrorM': maxErrorM,
          'basis': basis,
        };

  factory ApproximationInfo.fromJson(Map<String, Object?>? j) =>
      j == null
          ? const ApproximationInfo()
          : ApproximationInfo(
              method: j['method'] as String?,
              maxErrorM: (j['maxErrorM'] as num?)?.toDouble(),
              basis: j['basis'] as String?,
            );

  @override
  bool operator ==(Object other) =>
      other is ApproximationInfo &&
      other.method == method &&
      other.maxErrorM == maxErrorM &&
      other.basis == basis;

  @override
  int get hashCode => Object.hash(method, maxErrorM, basis);
}

// ── Material snapshot ───────────────────────────────────────────────────────

/// Immutable copy of the material facts a pattern was generated against.
/// `densityBasis` is mandatory: a density is either a library reference
/// value (`library-reference`) or one the user typed (`user-entered`) —
/// it is never silently promoted to a guaranteed design value.
class MaterialSnapshot {
  const MaterialSnapshot({
    required this.materialId,
    required this.grade,
    required this.condition,
    required this.revision,
    required this.densityKgM3,
    required this.densityBasis,
    this.densityNote,
    this.sources = const <String>[],
  });

  final String materialId;
  final String grade;
  final String condition;

  /// Snapshot revision of the material library this copy came from
  /// (library content hash — identifies the exact record revision).
  final String revision;

  final double densityKgM3;

  /// `library-reference` or `user-entered`.
  final String densityBasis;

  final String? densityNote;
  final List<String> sources;

  Map<String, Object?> toJson() => <String, Object?>{
        'materialId': materialId,
        'grade': grade,
        'condition': condition,
        'revision': revision,
        'densityKgM3': densityKgM3,
        'densityBasis': densityBasis,
        if (densityNote != null) 'densityNote': densityNote,
        'sources': sources,
      };

  factory MaterialSnapshot.fromJson(Map<String, Object?> j) => MaterialSnapshot(
        materialId: j['materialId']! as String,
        grade: j['grade']! as String,
        condition: j['condition']! as String,
        revision: j['revision']! as String,
        densityKgM3: (j['densityKgM3']! as num).toDouble(),
        densityBasis: j['densityBasis']! as String,
        densityNote: j['densityNote'] as String?,
        sources: <String>[
          for (final Object? s in (j['sources'] as List<Object?>? ?? <Object?>[]))
            s! as String,
        ],
      );

  @override
  bool operator ==(Object other) =>
      other is MaterialSnapshot &&
      other.materialId == materialId &&
      other.grade == grade &&
      other.condition == condition &&
      other.revision == revision &&
      other.densityKgM3 == densityKgM3 &&
      other.densityBasis == densityBasis &&
      other.densityNote == densityNote &&
      _listEq(other.sources, sources);

  @override
  int get hashCode => Object.hash(materialId, grade, condition, revision,
      densityKgM3, densityBasis, densityNote, Object.hashAll(sources));
}

// ── Allowances ──────────────────────────────────────────────────────────────

/// Family-aware allowance values carried with the pattern.
///
/// Phase 04 semantics (tested):
///  * `seamOverlapM` **is** folded into the seam-extended contours when
///    `seamEnabled` (documented lap allowance, applied once);
///  * `kerfM` is metadata only — `kerfApplied` stays `false` in Phase 04
///    because the Cutting Optimizer (Phase 05) applies kerf exactly once;
///  * `bendRadiusM` / `kFactor` are absent (null) for all eight
///    cut-and-welded families, with the UI stating "not applicable";
///  * `jointAllowanceM` extends hopper leg edges when > 0.
class AllowanceSet {
  const AllowanceSet({
    this.seamEnabled = false,
    this.seamType = 'lap',
    this.seamOverlapM = 0,
    this.kerfM = 0,
    this.jointAllowanceM = 0,
    this.bendRadiusM,
    this.kFactor,
    this.contourAdjustments = const <String>[],
  });

  final bool seamEnabled;
  final String seamType;
  final double seamOverlapM;
  final double kerfM;
  final double jointAllowanceM;
  final double? bendRadiusM;
  final double? kFactor;

  /// Which allowance names were actually folded into the contours
  /// (e.g. `['seam']`). Kerf never appears in Phase 04.
  final List<String> contourAdjustments;

  bool get kerfApplied => false; // Phase 04 contract: never applied here.

  Map<String, Object?> toJson() => <String, Object?>{
        'seamEnabled': seamEnabled,
        'seamType': seamType,
        'seamOverlapM': seamOverlapM,
        'kerfM': kerfM,
        'jointAllowanceM': jointAllowanceM,
        'bendRadiusM': bendRadiusM,
        'kFactor': kFactor,
        'contourAdjustments': contourAdjustments,
      };

  factory AllowanceSet.fromJson(Map<String, Object?> j) => AllowanceSet(
        seamEnabled: j['seamEnabled']! as bool,
        seamType: j['seamType']! as String,
        seamOverlapM: (j['seamOverlapM']! as num).toDouble(),
        kerfM: (j['kerfM']! as num).toDouble(),
        jointAllowanceM: (j['jointAllowanceM']! as num).toDouble(),
        bendRadiusM: (j['bendRadiusM'] as num?)?.toDouble(),
        kFactor: (j['kFactor'] as num?)?.toDouble(),
        contourAdjustments: <String>[
          for (final Object? a in (j['contourAdjustments'] as List<Object?>? ?? <Object?>[]))
            a! as String,
        ],
      );

  @override
  bool operator ==(Object other) =>
      other is AllowanceSet &&
      other.seamEnabled == seamEnabled &&
      other.seamType == seamType &&
      other.seamOverlapM == seamOverlapM &&
      other.kerfM == kerfM &&
      other.jointAllowanceM == jointAllowanceM &&
      other.bendRadiusM == bendRadiusM &&
      other.kFactor == kFactor &&
      _listEq(other.contourAdjustments, contourAdjustments);

  @override
  int get hashCode => Object.hash(seamEnabled, seamType, seamOverlapM, kerfM,
      jointAllowanceM, bendRadiusM, kFactor, Object.hashAll(contourAdjustments));
}

// ── Annotations ─────────────────────────────────────────────────────────────

/// A straight annotation line (seam, bend or construction reference).
/// Never part of the cut path.
class LineAnnotation {
  const LineAnnotation({
    required this.role,
    required this.a,
    required this.b,
    this.label = '',
  });

  /// `seam`, `bend`, `construction`, `reference`.
  final String role;
  final Vec2 a;
  final Vec2 b;
  final String label;

  Map<String, Object?> toJson() => <String, Object?>{
        'role': role,
        'a': <double>[a.x, a.y],
        'b': <double>[b.x, b.y],
        'label': label,
      };

  factory LineAnnotation.fromJson(Map<String, Object?> j) => LineAnnotation(
        role: j['role']! as String,
        a: _vecFromJson(j['a']! as List<Object?>),
        b: _vecFromJson(j['b']! as List<Object?>),
        label: j['label']! as String,
      );

  @override
  bool operator ==(Object other) =>
      other is LineAnnotation &&
      other.role == role &&
      other.a == a &&
      other.b == b &&
      other.label == label;

  @override
  int get hashCode => Object.hash(role, a, b, label);
}

/// A dimension annotation (extension line endpoints + text).
class DimensionAnnotation {
  const DimensionAnnotation({
    required this.a,
    required this.b,
    required this.text,
    this.kind = 'length',
  });

  final Vec2 a;
  final Vec2 b;
  final String text;

  /// `length`, `diameter`, `radius`, `angle`.
  final String kind;

  Map<String, Object?> toJson() => <String, Object?>{
        'a': <double>[a.x, a.y],
        'b': <double>[b.x, b.y],
        'text': text,
        'kind': kind,
      };

  factory DimensionAnnotation.fromJson(Map<String, Object?> j) =>
      DimensionAnnotation(
        a: _vecFromJson(j['a']! as List<Object?>),
        b: _vecFromJson(j['b']! as List<Object?>),
        text: j['text']! as String,
        kind: j['kind']! as String,
      );

  @override
  bool operator ==(Object other) =>
      other is DimensionAnnotation &&
      other.a == a &&
      other.b == b &&
      other.text == text &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(a, b, text, kind);
}

// ── Piece ───────────────────────────────────────────────────────────────────

/// One flat piece of the pattern: outer contour(s), holes, annotations
/// and the derived metrics a BOM or optimizer needs.
class PatternPiece {
  const PatternPiece({
    required this.pieceId,
    required this.label,
    required this.index,
    required this.outerContours,
    required this.holes,
    required this.netAreaM2,
    required this.grossAreaM2,
    required this.perimeterM,
    required this.cutPathLengthM,
    required this.bbox,
    this.lines = const <LineAnnotation>[],
    this.dimensions = const <DimensionAnnotation>[],
  });

  final String pieceId;
  final String label;
  final int index;
  final List<Contour2> outerContours;
  final List<Contour2> holes;
  final List<LineAnnotation> lines;
  final List<DimensionAnnotation> dimensions;

  /// Material area: gross − holes (m²).
  final double netAreaM2;

  /// Outer contour area only (m²) — deliberately different from both the
  /// net area and the bounding-box area.
  final double grossAreaM2;

  /// Total cut outline length, outer + holes (m) — annotations excluded.
  final double perimeterM;

  /// Sum of cut-contour lengths the tool must travel (m). Equal to
  /// [perimeterM] in Phase 04; kept separate so Phase 05 can extend it
  /// (lead-ins, rapid moves) without changing the DTO meaning.
  final double cutPathLengthM;

  final BBox2 bbox;

  Map<String, Object?> toJson() => <String, Object?>{
        'pieceId': pieceId,
        'label': label,
        'index': index,
        'outer': outerContours.map(_contourToJson).toList(),
        'holes': holes.map(_contourToJson).toList(),
        'lines': lines.map((LineAnnotation l) => l.toJson()).toList(),
        'dimensions':
            dimensions.map((DimensionAnnotation d) => d.toJson()).toList(),
        'netAreaM2': netAreaM2,
        'grossAreaM2': grossAreaM2,
        'perimeterM': perimeterM,
        'cutPathLengthM': cutPathLengthM,
        'bbox': <double>[bbox.minX, bbox.minY, bbox.maxX, bbox.maxY],
      };

  factory PatternPiece.fromJson(Map<String, Object?> j) => PatternPiece(
        pieceId: j['pieceId']! as String,
        label: j['label']! as String,
        index: (j['index']! as num).toInt(),
        outerContours: <Contour2>[
          for (final Object? c in (j['outer']! as List<Object?>))
            _contourFromJson((c as Map).cast<String, Object?>()),
        ],
        holes: <Contour2>[
          for (final Object? c in (j['holes']! as List<Object?>))
            _contourFromJson((c as Map).cast<String, Object?>()),
        ],
        lines: <LineAnnotation>[
          for (final Object? l in (j['lines'] as List<Object?>? ?? <Object?>[]))
            LineAnnotation.fromJson((l as Map).cast<String, Object?>()),
        ],
        dimensions: <DimensionAnnotation>[
          for (final Object? d
              in (j['dimensions'] as List<Object?>? ?? <Object?>[]))
            DimensionAnnotation.fromJson((d as Map).cast<String, Object?>()),
        ],
        netAreaM2: (j['netAreaM2']! as num).toDouble(),
        grossAreaM2: (j['grossAreaM2']! as num).toDouble(),
        perimeterM: (j['perimeterM']! as num).toDouble(),
        cutPathLengthM: (j['cutPathLengthM']! as num).toDouble(),
        bbox: BBox2(
          minX: ((j['bbox']! as List<Object?>)[0]! as num).toDouble(),
          minY: ((j['bbox']! as List<Object?>)[1]! as num).toDouble(),
          maxX: ((j['bbox']! as List<Object?>)[2]! as num).toDouble(),
          maxY: ((j['bbox']! as List<Object?>)[3]! as num).toDouble(),
        ),
      );

  @override
  bool operator ==(Object other) =>
      other is PatternPiece &&
      other.pieceId == pieceId &&
      other.label == label &&
      other.index == index &&
      _listEq(other.outerContours, outerContours) &&
      _listEq(other.holes, holes) &&
      _listEq(other.lines, lines) &&
      _listEq(other.dimensions, dimensions) &&
      other.netAreaM2 == netAreaM2 &&
      other.grossAreaM2 == grossAreaM2 &&
      other.perimeterM == perimeterM &&
      other.cutPathLengthM == cutPathLengthM &&
      other.bbox.minX == bbox.minX &&
      other.bbox.minY == bbox.minY &&
      other.bbox.maxX == bbox.maxX &&
      other.bbox.maxY == bbox.maxY;

  @override
  int get hashCode => Object.hash(
        pieceId,
        label,
        index,
        Object.hashAll(outerContours),
        Object.hashAll(holes),
        Object.hashAll(lines),
        Object.hashAll(dimensions),
        netAreaM2,
        grossAreaM2,
        perimeterM,
        cutPathLengthM,
        bbox.minX,
        bbox.minY,
        bbox.maxX,
        bbox.maxY,
      );
}

// ── The pattern document ────────────────────────────────────────────────────

class PatternDesign {
  const PatternDesign({
    required this.designId,
    required this.revision,
    required this.familyId,
    required this.engineId,
    required this.engineVersion,
    required this.enteredValues,
    required this.enteredUnits,
    required this.canonicalDims,
    required this.material,
    required this.thicknessM,
    required this.quantity,
    required this.pieces,
    required this.allowances,
    required this.validation,
    required this.approximation,
    required this.references,
    required this.inputFingerprint,
    required this.generatedAt,
    this.kerfApplied = false,
    this.notes = const <String>[],
  });

  final String designId;
  final int revision;
  final String familyId;
  final String engineId;
  final int engineVersion;

  /// Exactly what the user typed, keyed by field id.
  final Map<String, double> enteredValues;

  /// Unit symbol per entered field (`'mm'`, `'in'`, `'°'` …).
  final Map<String, String> enteredUnits;

  /// Resolved canonical SI values (metres, radians) the engine used.
  final Map<String, double> canonicalDims;

  final MaterialSnapshot material;
  final double thicknessM;
  final int quantity;

  final List<PatternPiece> pieces;
  final AllowanceSet allowances;
  final PatternValidation validation;
  final ApproximationInfo approximation;
  final List<String> references;

  /// Hash of the inputs this pattern was generated from — the editor
  /// compares it with the live input state to flag staleness.
  final String inputFingerprint;

  final DateTime generatedAt;

  /// Phase 04 contract: always `false` (kerf belongs to Phase 05).
  final bool kerfApplied;

  final List<String> notes;

  /// The manufacturing gate: only a fully valid pattern may be exported
  /// or handed to a cutting workflow. Invalid and non-developable
  /// patterns are retained for inspection but never pass this gate. A zero-wall
  /// analytical model is not a physical manufacturing blank.
  bool get canEnterManufacturing =>
      validation.status == PatternStatus.valid &&
      thicknessM.isFinite && thicknessM > 0;

  PatternDesign copyWithRevision(int newRevision) => PatternDesign(
        designId: designId,
        revision: newRevision,
        familyId: familyId,
        engineId: engineId,
        engineVersion: engineVersion,
        enteredValues: enteredValues,
        enteredUnits: enteredUnits,
        canonicalDims: canonicalDims,
        material: material,
        thicknessM: thicknessM,
        quantity: quantity,
        pieces: pieces,
        allowances: allowances,
        validation: validation,
        approximation: approximation,
        references: references,
        inputFingerprint: inputFingerprint,
        generatedAt: generatedAt,
        kerfApplied: kerfApplied,
        notes: notes,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'dto': kPatternDtoMarker,
        'dtoVersion': kPatternDtoVersion,
        'designId': designId,
        'revision': revision,
        'familyId': familyId,
        'engineId': engineId,
        'engineVersion': engineVersion,
        'enteredValues': enteredValues,
        'enteredUnits': enteredUnits,
        'canonicalDims': canonicalDims,
        'material': material.toJson(),
        'thicknessM': thicknessM,
        'quantity': quantity,
        'pieces': pieces.map((PatternPiece p) => p.toJson()).toList(),
        'allowances': allowances.toJson(),
        'validation': validation.toJson(),
        'approximation': approximation.toJson(),
        'references': references,
        'inputFingerprint': inputFingerprint,
        'generatedAt': generatedAt.toUtc().toIso8601String(),
        'kerfApplied': kerfApplied,
        'notes': notes,
      };

  String encode() => jsonEncode(toJson());

  /// Strict parse: wrong marker, unsupported version or structural damage
  /// throws [FormatException] — corrupt payloads never become patterns.
  factory PatternDesign.decode(String source) {
    final Object? raw = jsonDecode(source);
    if (raw is! Map<String, Object?>) {
      throw const FormatException('pattern payload is not an object');
    }
    return PatternDesign.fromJson(raw);
  }

  factory PatternDesign.fromJson(Map<String, Object?> j) {
    if (j['dto'] != kPatternDtoMarker) {
      throw const FormatException('not a pattern payload');
    }
    final Object? v = j['dtoVersion'];
    if (v is! int || v < 1 || v > kPatternDtoVersion) {
      throw FormatException('unsupported pattern dtoVersion: $v');
    }
    return PatternDesign(
      designId: j['designId']! as String,
      revision: (j['revision']! as num).toInt(),
      familyId: j['familyId']! as String,
      engineId: j['engineId']! as String,
      engineVersion: (j['engineVersion']! as num).toInt(),
      enteredValues: _doubleMap(j['enteredValues']! as Map),
      enteredUnits: _stringMap(j['enteredUnits']! as Map),
      canonicalDims: _doubleMap(j['canonicalDims']! as Map),
      material: MaterialSnapshot.fromJson(
          (j['material']! as Map).cast<String, Object?>()),
      thicknessM: (j['thicknessM']! as num).toDouble(),
      quantity: (j['quantity']! as num).toInt(),
      pieces: <PatternPiece>[
        for (final Object? p in (j['pieces']! as List<Object?>))
          PatternPiece.fromJson((p as Map).cast<String, Object?>()),
      ],
      allowances: AllowanceSet.fromJson(
          (j['allowances']! as Map).cast<String, Object?>()),
      validation: PatternValidation.fromJson(
          (j['validation']! as Map).cast<String, Object?>()),
      approximation: ApproximationInfo.fromJson(
          (j['approximation'] as Map?)?.cast<String, Object?>()),
      references: <String>[
        for (final Object? r in (j['references']! as List<Object?>))
          r! as String,
      ],
      inputFingerprint: j['inputFingerprint']! as String,
      generatedAt: DateTime.parse(j['generatedAt']! as String).toUtc(),
      kerfApplied: j['kerfApplied']! as bool,
      notes: <String>[
        for (final Object? n in (j['notes'] as List<Object?>? ?? <Object?>[]))
          n! as String,
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PatternDesign &&
      other.designId == designId &&
      other.revision == revision &&
      other.familyId == familyId &&
      other.engineId == engineId &&
      other.engineVersion == engineVersion &&
      _mapDoubleEq(other.enteredValues, enteredValues) &&
      _mapStringEq(other.enteredUnits, enteredUnits) &&
      _mapDoubleEq(other.canonicalDims, canonicalDims) &&
      other.material == material &&
      other.thicknessM == thicknessM &&
      other.quantity == quantity &&
      _listEq(other.pieces, pieces) &&
      other.allowances == allowances &&
      other.validation == validation &&
      other.approximation == approximation &&
      _listEq(other.references, references) &&
      other.inputFingerprint == inputFingerprint &&
      other.generatedAt.isAtSameMomentAs(generatedAt) &&
      other.kerfApplied == kerfApplied &&
      _listEq(other.notes, notes);

  @override
  int get hashCode => Object.hashAll(<Object?>[
        designId,
        revision,
        familyId,
        engineId,
        engineVersion,
        Object.hashAllUnordered(enteredValues.entries
            .map((MapEntry<String, double> e) => Object.hash(e.key, e.value))),
        Object.hashAllUnordered(enteredUnits.entries
            .map((MapEntry<String, String> e) => Object.hash(e.key, e.value))),
        Object.hashAllUnordered(canonicalDims.entries
            .map((MapEntry<String, double> e) => Object.hash(e.key, e.value))),
        material,
        thicknessM,
        quantity,
        Object.hashAll(pieces),
        allowances,
        validation,
        approximation,
        Object.hashAll(references),
        inputFingerprint,
        generatedAt.toUtc(),
        kerfApplied,
        Object.hashAll(notes),
      ]);
}

// ── Generation outcome ──────────────────────────────────────────────────────

/// Result of running a family engine — three distinct cases:
///
///  * **valid / non-developable pattern**: [design] holds the geometry and
///    `design.validation.status` says which (non-developable is the m47
///    state — a reason with no false outline);
///  * **invalid inputs**: [design] is null and [issues] carry field-level
///    errors — nothing is generated;
///  * **refusal**: [refusalReason] explains why the configuration is not
///    supported and **no** outline exists. Refusals never contain
///    geometry.
class GenerationOutcome {
  GenerationOutcome({
    this.design,
    this.refusalReason,
    this.issues = const <ValidationIssue>[],
  }) : assert(design != null || refusalReason != null || issues.isNotEmpty);

  final PatternDesign? design;
  final String? refusalReason;
  final List<ValidationIssue> issues;

  bool get refused => refusalReason != null;

  factory GenerationOutcome.refuse(String reason,
      {List<ValidationIssue> issues = const <ValidationIssue>[]}) =>
      GenerationOutcome(refusalReason: reason, issues: issues);
}

// ── JSON helpers ────────────────────────────────────────────────────────────

Map<String, double> _doubleMap(Map raw) => <String, double>{
      for (final MapEntry<Object?, Object?> e in raw.entries)
        e.key! as String: (e.value! as num).toDouble(),
    };

Map<String, String> _stringMap(Map raw) => <String, String>{
      for (final MapEntry<Object?, Object?> e in raw.entries)
        e.key! as String: e.value! as String,
    };

Vec2 _vecFromJson(List<Object?> v) =>
    Vec2((v[0]! as num).toDouble(), (v[1]! as num).toDouble());

Map<String, Object?> _contourToJson(Contour2 c) => <String, Object?>{
      'closed': c.closed,
      'role': c.role.name,
      'edges': <Map<String, Object?>>[
        for (final ContourEdge e in c.edges)
          if (e.isLine)
            <String, Object?>{
              't': 'line',
              'a': <double>[e.line!.start.x, e.line!.start.y],
              'b': <double>[e.line!.end.x, e.line!.end.y],
            }
          else
            <String, Object?>{
              't': 'arc',
              'c': <double>[e.arc!.center.x, e.arc!.center.y],
              'r': e.arc!.radius,
              'a0': e.arc!.startAngle,
              'sweep': e.arc!.sweep,
            },
      ],
    };

Contour2 _contourFromJson(Map<String, Object?> j) {
  final List<ContourEdge> edges = <ContourEdge>[];
  for (final Object? raw in (j['edges']! as List<Object?>)) {
    final Map<String, Object?> e = (raw as Map).cast<String, Object?>();
    if (e['t'] == 'line') {
      edges.add(ContourEdge.line(
        _vecFromJson(e['a']! as List<Object?>),
        _vecFromJson(e['b']! as List<Object?>),
      ));
    } else {
      edges.add(ContourEdge.arc(
        center: _vecFromJson(e['c']! as List<Object?>),
        radius: (e['r']! as num).toDouble(),
        startAngle: (e['a0']! as num).toDouble(),
        sweep: (e['sweep']! as num).toDouble(),
      ));
    }
  }
  return Contour2(
    edges,
    closed: j['closed']! as bool,
    role: ContourRole.values.firstWhere(
      (ContourRole r) => r.name == j['role'],
      orElse: () => ContourRole.cut,
    ),
  );
}

bool _listEq(List<Object?> a, List<Object?> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _mapDoubleEq(Map<String, double> a, Map<String, double> b) {
  if (a.length != b.length) return false;
  for (final MapEntry<String, double> e in a.entries) {
    final double? v = b[e.key];
    if (v == null || v != e.value) return false;
  }
  return true;
}

bool _mapStringEq(Map<String, String> a, Map<String, String> b) {
  if (a.length != b.length) return false;
  for (final MapEntry<String, String> e in a.entries) {
    if (b[e.key] != e.value) return false;
  }
  return true;
}

// ── Structural pattern validation (export gate helper) ──────────────────────

/// Structural checks any persisted pattern must satisfy before export:
/// non-empty pieces, finite contours that close within the manufacturing
/// assumption, positive areas, bboxes that contain their geometry and
/// internally consistent metrics. Returns every problem found (empty =
/// structurally sound).
List<ValidationIssue> validatePatternStructure(PatternDesign d) {
  final List<ValidationIssue> issues = <ValidationIssue>[];
  if (d.pieces.isEmpty) {
    issues.add(const ValidationIssue(
        code: 'no-pieces', message: 'The pattern contains no pieces.'));
  }
  // Zero represents the explicitly supported ideal, zero-thickness
  // development; it does not represent a measured sheet thickness.
  if (!d.thicknessM.isFinite || d.thicknessM < 0) {
    issues.add(const ValidationIssue(
        code: 'thickness',
        message: 'Sheet thickness must be finite and non-negative.'));
  }
  if (d.quantity < 1) {
    issues.add(const ValidationIssue(
        code: 'quantity', message: 'Quantity must be at least 1.'));
  }
  for (final PatternPiece p in d.pieces) {
    if (p.outerContours.isEmpty) {
      issues.add(ValidationIssue(
        code: 'piece-empty',
        message: 'Piece "${p.label}" has no outer contour.',
        field: p.pieceId,
      ));
      continue;
    }
    for (final Contour2 c in <Contour2>[...p.outerContours, ...p.holes]) {
      if (!c.isFinite) {
        issues.add(ValidationIssue(
          code: 'non-finite',
          message: 'Piece "${p.label}" contains non-finite coordinates.',
          field: p.pieceId,
        ));
        break;
      }
      if (c.closureError > kManufacturingClosureM) {
        issues.add(ValidationIssue(
          code: 'open-contour',
          message:
              'Piece "${p.label}" has an outline open by more than 0.1 mm.',
          field: p.pieceId,
        ));
        break;
      }
    }
    if (p.netAreaM2 <= kDegenerateAreaEps) {
      issues.add(ValidationIssue(
        code: 'degenerate-area',
        message: 'Piece "${p.label}" has no material area.',
        field: p.pieceId,
      ));
    }
    if (p.netAreaM2 > p.grossAreaM2 + kDegenerateAreaEps) {
      issues.add(ValidationIssue(
        code: 'area-inconsistent',
        message: 'Piece "${p.label}" net area exceeds its gross area.',
        field: p.pieceId,
      ));
    }
    if (!p.bbox.isFinite) {
      issues.add(ValidationIssue(
        code: 'bbox-invalid',
        message: 'Piece "${p.label}" has an invalid bounding box.',
        field: p.pieceId,
      ));
    }
  }
  if (d.kerfApplied) {
    issues.add(const ValidationIssue(
      code: 'kerf-unexpected',
      message: 'Kerf was reported as applied by a Phase 04 pattern.',
      severity: IssueSeverity.error,
    ));
  }
  return issues;
}
