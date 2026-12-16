/// Bill of materials from the same Pattern DTO the exports use (m45).
///
/// Honesty rules (Phase 04): net area is the true contour area — never the
/// bounding box; theoretical mass = user/library density × net area ×
/// thickness and is labelled as theoretical, distinct from purchased stock;
/// no nesting or utilisation claims; no quoting (Phase 05).
library;

import 'dart:math' as math;

import '../domain/pattern/pattern_dto.dart';

class BomRow {
  const BomRow({
    required this.pieceId,
    required this.label,
    required this.index,
    required this.netAreaM2,
    required this.volumeM3,
    required this.massKg,
  });

  final String pieceId;
  final String label;
  final int index;
  final double netAreaM2;
  final double volumeM3;
  final double massKg;
}

class BomTable {
  const BomTable({
    required this.rows,
    required this.designId,
    required this.familyId,
    required this.engineId,
    required this.engineVersion,
    required this.materialId,
    required this.grade,
    required this.materialRevision,
    required this.densityKgM3,
    required this.densityBasis,
    required this.thicknessM,
    required this.quantity,
    required this.totalNetAreaM2,
    required this.totalVolumeM3,
    required this.totalMassKg,
    required this.allowanceSummary,
    required this.notes,
  });

  final List<BomRow> rows;
  final String designId;
  final String familyId;
  final String engineId;
  final int engineVersion;
  final String materialId;
  final String grade;
  final String materialRevision;
  final double densityKgM3;
  final String densityBasis;
  final double thicknessM;
  final int quantity;
  final double totalNetAreaM2;
  final double totalVolumeM3;
  final double totalMassKg;
  final List<String> allowanceSummary;
  final List<String> notes;
}

/// Build the BOM for one design. Total quantities multiply by
/// [PatternDesign.quantity]; per-piece rows stay per-piece.
BomTable buildBom(PatternDesign design) {
  final double t = design.thicknessM;
  final double density = design.material.densityKgM3;
  final List<BomRow> rows = <BomRow>[];
  double totalNet = 0;
  double totalVol = 0;
  double totalMass = 0;
  for (final PatternPiece p in design.pieces) {
    final double vol = p.netAreaM2 * t;
    final double mass = density > 0 ? density * vol : 0;
    rows.add(BomRow(
      pieceId: p.pieceId,
      label: p.label,
      index: p.index,
      netAreaM2: p.netAreaM2,
      volumeM3: vol,
      massKg: mass,
    ));
    totalNet += p.netAreaM2;
    totalVol += vol;
    totalMass += mass;
  }
  final int qty = design.quantity < 1 ? 1 : design.quantity;
  final List<String> allowanceSummary = <String>[
    if (design.allowances.seamEnabled && design.allowances.seamOverlapM > 0)
      'Seam lap ${_mm(design.allowances.seamOverlapM)} (applied once to the '
          'development)',
    if (design.allowances.kerfM > 0)
      'Kerf ${_mm(design.allowances.kerfM)} recorded as metadata — not '
          'applied to this geometry (Phase 04)',
    if (!design.allowances.seamEnabled && design.allowances.kerfM == 0)
      'No seam or kerf folded into this pattern',
  ];
  return BomTable(
    rows: rows,
    designId: design.designId,
    familyId: design.familyId,
    engineId: design.engineId,
    engineVersion: design.engineVersion,
    materialId: design.material.materialId,
    grade: design.material.grade,
    materialRevision: design.material.revision,
    densityKgM3: density,
    densityBasis: design.material.densityBasis,
    thicknessM: t,
    quantity: qty,
    totalNetAreaM2: totalNet * qty,
    totalVolumeM3: totalVol * qty,
    totalMassKg: totalMass * qty,
    allowanceSummary: allowanceSummary,
    notes: <String>[
      'Net area is the true contour area of each piece — not a bounding box.',
      'Mass is theoretical (density × net area × thickness × quantity); '
          'purchased stock is not inferred and utilisation is not claimed.',
      if (design.material.densityBasis == 'user-entered')
        'Density basis: user-entered value — recorded as typed, not a '
            'library minimum.',
      'Material revision ${design.material.revision}; engine '
          '${design.engineId} v${design.engineVersion}.',
    ],
  );
}

String _mm(double m) {
  final double mm = m * 1000;
  return '${mm.toStringAsFixed(mm.abs() >= 100 ? 1 : 2)} mm';
}

/// Round for display without changing stored values.
double roundForDisplay(double v, int digits) {
  final double p = math.pow(10, digits).toDouble();
  return (v * p).roundToDouble() / p;
}
