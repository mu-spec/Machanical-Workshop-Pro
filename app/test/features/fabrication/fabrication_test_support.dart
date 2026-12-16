/// Shared builders for the Fabrication Studio tests.
///
/// **Not executed in the authoring workspace** — `flutter test` is
/// prohibited by the owner (accelerated strategy). These run locally.
library;

import 'package:mwp_workshop/features/fabrication/domain/families/engine_api.dart';
import 'package:mwp_workshop/features/fabrication/domain/pattern/pattern_dto.dart';

/// A deterministic material snapshot for tests — mirrors the Phase 03
/// library record for ASTM A36 (density 7850 kg/m³, reference basis).
MaterialSnapshot testMaterial({double density = 7850}) {
  return MaterialSnapshot(
    materialId: 'astm-a36',
    grade: 'ASTM A36',
    condition: 'hot-rolled',
    revision: 'phase03-materials-v1',
    densityKgM3: density,
    densityBasis: 'library-reference',
    sources: const <String>['ASTM A36/A36M (minimum vs typical discussion)'],
  );
}

/// Build an [EngineRequest] from canonical SI values.
///
/// [entered] is written identically to [canonical] with the given unit
/// (tests that care about unit round-trips pass explicit values).
EngineRequest buildRequest({
  required Map<String, double> canonical,
  Map<String, String> units = const <String, String>{},
  Map<String, String> selects = const <String, String>{},
  AllowanceSet allowances = const AllowanceSet(),
  double thicknessM = 0,
  int quantity = 1,
  String designId = 'design-test-0001',
  int revision = 1,
  Map<String, double>? entered,
}) {
  final Map<String, String> resolvedUnits = <String, String>{
    for (final MapEntry<String, double> e in canonical.entries)
      e.key: units[e.key] ?? 'mm',
  };
  return EngineRequest(
    enteredValues: Map<String, double>.from(entered ?? canonical),
    enteredUnits: resolvedUnits,
    canonical: canonical,
    selects: selects,
    allowances: allowances,
    material: testMaterial(),
    thicknessM: thicknessM,
    quantity: quantity,
    designId: designId,
    revision: revision,
    generatedAt: DateTime(2026, 1, 1, 12),
  );
}

/// Seam allowance set with the given overlap (enabled).
AllowanceSet seamAllowance(double metres) => AllowanceSet(
      seamEnabled: true,
      seamOverlapM: metres,
      contourAdjustments: metres > 0 ? const <String>['seam'] : const <String>[],
    );

/// Kerf-carrying allowance set — kerf is metadata, never applied.
AllowanceSet kerfAllowance(double metres) =>
    AllowanceSet(kerfM: metres, seamEnabled: false);
