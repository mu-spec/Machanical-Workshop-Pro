/// Fabrication → irregular-nesting bridge (Phase 08, spec §14).
///
/// Implements `docs/phase-04/pattern-dto-handoff.md`: a PatternDesign
/// enters only through the validity gate (`validation.status == valid`
/// && `canEnterManufacturing`); refused and non-developable designs
/// carry no cutting geometry and are rejected here with the exact
/// refusal. Kerf must NOT already be applied (`kerfApplied == false`
/// hard-coded by Phase 04) — if a payload ever claims otherwise it is
/// refused rather than double-compensated.
///
/// Arcs are tessellated through Phase 04's own
/// [tessellateContour] with a disclosed sagitta bound (the design's
/// approximation tolerance when it has one, else the library target).
/// The achieved error travels back with the pieces so the job, the plan
/// and the quotation all record the same number.
///
/// Provenance preserved end to end: design id, revision, piece id,
/// canonical dimensions, material snapshot, thickness, quantity,
/// validation status, approximation tolerance, input fingerprint and
/// kerf metadata.
library;

import 'dart:convert';

import '../../fabrication/domain/geometry/geom_ops.dart';
import '../../fabrication/domain/geometry/geom_types.dart';
import '../../fabrication/domain/geometry/vec.dart';
import '../../fabrication/domain/pattern/pattern_dto.dart';
import '../domain/cut_types.dart';

/// One piece draft ready for the m70 setup screen (stocks are chosen
/// there — a pattern carries no sheet).
class PatternPieceDraft {
  const PatternPieceDraft({
    required this.spec,
    required this.sourcePieceId,
    required this.sourceLabel,
  });

  final PieceSpec spec;
  final String sourcePieceId;
  final String sourceLabel;
}

class PatternBridgeResult {
  const PatternBridgeResult._({
    required this.pieces,
    required this.provenance,
    required this.tessellationErrorM,
    required this.tessellationDisclosed,
    this.refusal,
  });

  factory PatternBridgeResult.ok({
    required List<PatternPieceDraft> pieces,
    required Map<String, Object?> provenance,
    required double tessellationErrorM,
    required String tessellationDisclosed,
  }) =>
      PatternBridgeResult._(
        pieces: pieces,
        provenance: provenance,
        tessellationErrorM: tessellationErrorM,
        tessellationDisclosed: tessellationDisclosed,
      );

  factory PatternBridgeResult.refused(String reason) =>
      PatternBridgeResult._(
        pieces: const <PatternPieceDraft>[],
        provenance: const <String, Object?>{},
        tessellationErrorM: 0,
        tessellationDisclosed: '',
        refusal: reason,
      );

  final List<PatternPieceDraft> pieces;
  final Map<String, Object?> provenance;
  final double tessellationErrorM;
  final String tessellationDisclosed;
  final String? refusal;

  bool get ok => refusal == null;
}

/// Default chordal bound when the design carries no approximation
/// tolerance: 0.5 mm — conservative for workshop sheets and disclosed
/// in every job that uses it.
const double kPatternTessellationTargetM = 0.0005;

PatternBridgeResult bridgePatternToNesting(
  PatternDesign design, {
  String? expectedFingerprint,
}) {
  // ── the handoff gate ───────────────────────────────────────────────
  if (design.validation.status != PatternStatus.valid ||
      !design.canEnterManufacturing) {
    return PatternBridgeResult.refused(
      'Pattern ${design.designId} r${design.revision} is '
      '${design.validation.status.name} — only fully valid, developable '
      'patterns may enter nesting. The refusal is preserved; no cutting '
      'geometry exists for it.',
    );
  }
  if (design.kerfApplied) {
    return PatternBridgeResult.refused(
      'Pattern ${design.designId} already carries applied kerf. The '
      'nesting solver applies kerf once from its own inputs — accepting '
      'this payload would double-compensate.',
    );
  }
  if (expectedFingerprint != null &&
      design.inputFingerprint != expectedFingerprint) {
    return PatternBridgeResult.refused(
      'Pattern ${design.designId} is stale: its input fingerprint no '
      'longer matches the live design. Regenerate the pattern first.',
    );
  }
  if (design.inputFingerprint.trim().isEmpty) {
    return PatternBridgeResult.refused(
      'Pattern ${design.designId} has no input fingerprint — provenance '
      'cannot be proven, so it cannot enter nesting.',
    );
  }
  if (design.pieces.isEmpty) {
    return PatternBridgeResult.refused(
      'Pattern ${design.designId} contains no pieces.',
    );
  }

  // ── tessellation bound ─────────────────────────────────────────────
  double maxError = design.approximation.maxErrorM ?? kPatternTessellationTargetM;
  if (!(maxError > 0)) {
    maxError = kPatternTessellationTargetM;
  }
  // Never looser than1 mm — a coarse approximation must not silently
  // become the cut geometry.
  if (maxError > 0.001) {
    maxError = 0.001;
  }

  final List<PatternPieceDraft> drafts = <PatternPieceDraft>[];
  double worstError = 0;

  for (final PatternPiece p in design.pieces) {
    if (p.outerContours.length != 1) {
      return PatternBridgeResult.refused(
        'Piece ${p.label} has ${p.outerContours.length} outer contours — '
        'irregular nesting supports exactly one closed outline per piece '
        '(multi-body pieces are refused, never approximated).',
      );
    }
    final ({List<Vec2> points, double errorBound}) outer =
        tessellateContour(p.outerContours.first, maxError: maxError);
    final List<double> outerPts = <double>[];
    for (final Vec2 v in outer.points) {
      outerPts.add(v.x);
      outerPts.add(v.y);
    }
    if (outer.errorBound > worstError) {
      worstError = outer.errorBound;
    }

    final List<List<double>> holes = <List<double>>[];
    for (final Contour2 h in p.holes) {
      final ({List<Vec2> points, double errorBound}) hp =
          tessellateContour(h, maxError: maxError);
      final List<double> pts = <double>[];
      for (final Vec2 v in hp.points) {
        pts.add(v.x);
        pts.add(v.y);
      }
      if (hp.errorBound > worstError) {
        worstError = hp.errorBound;
      }
      holes.add(pts);
    }

    final PieceSpec spec = PieceSpec(
      id: '${design.designId}:${p.pieceId}',
      label: p.label,
      lengthM: 0,
      widthM: p.bbox.maxX - p.bbox.minX,
      heightM: p.bbox.maxY - p.bbox.minY,
      quantity: design.quantity,
      allowRotation: true,
      grainSensitive: false,
      materialId: design.material.materialId,
      profileType: '',
      polygon: outerPts,
      holes: holes.isEmpty ? null : holes,
    );
    drafts.add(PatternPieceDraft(
      spec: spec,
      sourcePieceId: p.pieceId,
      sourceLabel: p.label,
    ));
  }

  final String disclosed = design.approximation.isExact
      ? 'Contours are exact line/arc geometry; tessellation error0 '
          '(worst chord deviation ${worstError * 1000} mm at sampling).'
      : 'Arcs tessellated with sagitta ≤ ${(maxError * 1000).toStringAsFixed(3)} mm '
          '(worst achieved ${(worstError * 1000).toStringAsFixed(3)} mm); '
          'lines are exact.';

  return PatternBridgeResult.ok(
    pieces: drafts,
    provenance: <String, Object?>{
      'designId': design.designId,
      'revision': design.revision,
      'familyId': design.familyId,
      'engineId': design.engineId,
      'engineVersion': design.engineVersion,
      'dtoVersion': kPatternDtoVersion,
      'quantity': design.quantity,
      'thicknessM': design.thicknessM,
      'materialId': design.material.materialId,
      'materialGrade': design.material.grade,
      'validationStatus': design.validation.status.name,
      'kerfApplied': design.kerfApplied,
      'kerfM': design.allowances.kerfM,
      'approximationMethod': design.approximation.method,
      'approximationMaxErrorM': design.approximation.maxErrorM,
      'tessellationTargetM': maxError,
      'tessellationWorstErrorM': worstError,
      'tessellationDisclosed': disclosed,
      'inputFingerprint': design.inputFingerprint,
      'generatedAt': design.generatedAt.toUtc().toIso8601String(),
      'canonicalDims': design.canonicalDims,
      'source': 'fabrication-pattern-dto',
    },
    tessellationErrorM: worstError,
    tessellationDisclosed: disclosed,
  );
}

/// Encode a job's provenance map for the `nesting_jobs.provenance_json`
/// column (stable key order — same discipline as the backup codec).
String encodeProvenance(Map<String, Object?> provenance) =>
    jsonEncode(provenance);

Map<String, Object?>? decodeProvenance(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return null;
  }
  final Object? decoded = jsonDecode(raw);
  if (decoded is! Map<String, Object?>) {
    return null;
  }
  return decoded;
}
