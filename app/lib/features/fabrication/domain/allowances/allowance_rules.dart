/// Family-aware allowance applicability — which allowance controls each
/// of the eight families shows, and the exact wording shown when one is
/// hidden.
///
/// Phase 04 policy (tested):
///  * **Seam allowance** applies to the rolled families the PRD names:
///    cylinder, cone, elbow, reducer (F01–F04). It extends the
///    development once (lap) and is recorded in
///    `AllowanceSet.contourAdjustments`.
///  * **Bend radius / K factor** apply to *no* family here: all eight
///    are cut-and-welded plate/duct work. The controls are hidden with
///    an explicit "not applicable" note — never silently omitted, never
///    shown as if they affected geometry.
///  * **Kerf** is a metadata field on every family: the width may be
///    recorded, but Phase 04 never applies it
///    (`kerfApplied == false`), so Phase 05 applies it exactly once.
library;

class FabricationFamilyRules {
  const FabricationFamilyRules({
    required this.familyId,
    required this.seamApplies,
    this.seamNote,
    required this.bendApplies,
  });

  final String familyId;
  final bool seamApplies;
  final String? seamNote;

  /// Always `false` in Phase 04 (cut-and-welded families only).
  final bool bendApplies;
}

const String kBendNotApplicableNote =
    'Bend radius and K factor are not applicable to this family — it is '
    'cut and welded, not bent. No bend allowance affects the pattern.';

const String kKerfMetadataNote =
    'Kerf width is recorded as metadata only. Phase 04 never applies it to '
    'the geometry, so the Cutting Optimizer can apply it exactly once '
    'without double compensation.';

const String kSeamLapNote =
    'Seam allowance extends the development once (lap). It is applied '
    'exactly once and never combined with kerf.';

const List<FabricationFamilyRules> kFabricationFamilyRules =
    <FabricationFamilyRules>[
  FabricationFamilyRules(
    familyId: 'cylinder',
    seamApplies: true,
    seamNote: kSeamLapNote,
    bendApplies: false,
  ),
  FabricationFamilyRules(
    familyId: 'cone',
    seamApplies: true,
    seamNote: kSeamLapNote,
    bendApplies: false,
  ),
  FabricationFamilyRules(
    familyId: 'elbow',
    seamApplies: true,
    seamNote: kSeamLapNote,
    bendApplies: false,
  ),
  FabricationFamilyRules(
    familyId: 'eccentric',
    seamApplies: true,
    seamNote: kSeamLapNote,
    bendApplies: false,
  ),
  FabricationFamilyRules(
    familyId: 'hopper',
    seamApplies: false,
    bendApplies: false,
  ),
  FabricationFamilyRules(
    familyId: 'squareRound',
    seamApplies: false,
    bendApplies: false,
  ),
  FabricationFamilyRules(
    familyId: 'tbranch',
    seamApplies: false,
    bendApplies: false,
  ),
  FabricationFamilyRules(
    familyId: 'flange',
    seamApplies: false,
    bendApplies: false,
  ),
];

FabricationFamilyRules familyRulesById(String familyId) {
  for (final FabricationFamilyRules r in kFabricationFamilyRules) {
    if (r.familyId == familyId) return r;
  }
  return const FabricationFamilyRules(
    familyId: '',
    seamApplies: false,
    bendApplies: false,
  );
}
