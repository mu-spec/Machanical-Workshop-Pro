/// Deterministic gear kinematics (Phase 09 §7).
///
/// Relationships follow the existing Phase 03 calculator C01
/// (`c01_gear_ratio.dart`): for a pair without slip the speed factor is
/// N(driver)/N(driven), the driven speed is the driver times that
/// factor, and an EXTERNAL pair reverses direction. The acceptance
/// fixture — 20-tooth driver, 40-tooth driven, 1500 RPM in → 750 RPM
/// out, opposite direction, ideal 2:1 — is asserted in the tests from
/// independently computed values.
///
/// Tooth counts, module and centre distance are validated geometrically.
/// Nothing here models tooth strength, transmitted torque, contact
/// stress or load capacity; the ratio is a kinematic fact only.
library;

import 'dart:math' as math;

import 'assembly_dto.dart';
import 'studio_types.dart';

/// Result of checking one external gear pair.
class GearPairCheck {
  const GearPairCheck.ok({
    required this.expectedCentreM,
    required this.actualCentreM,
  })  : ok = true,
        refusal = null;

  const GearPairCheck.refused(this.refusal)
      : ok = false,
        expectedCentreM = 0,
        actualCentreM = 0;

  final bool ok;
  final String? refusal;
  final double expectedCentreM;
  final double actualCentreM;
}

/// Validates two gears as an external pair: positive integer teeth
/// (already enforced by the DTO), equal module, and a centre distance
/// matching m(z₁+z₂)/2 within [kStudioCentreTolM].
GearPairCheck checkGearPair(StudioComponent a, StudioComponent b) {
  if (a.kind != StudioComponentKind.gear ||
      b.kind != StudioComponentKind.gear) {
    return const GearPairCheck.refused('A gear mesh needs two gears.');
  }
  final int? z1 = a.dims.teeth;
  final int? z2 = b.dims.teeth;
  final double? m1 = a.dims.moduleM;
  final double? m2 = b.dims.moduleM;
  if (z1 == null || z2 == null || m1 == null || m2 == null) {
    return const GearPairCheck.refused(
        'Both gears need tooth counts and a module.');
  }
  if (z1 < 5 || z2 < 5) {
    return const GearPairCheck.refused(
        'Tooth counts below 5 are outside the supported scope.');
  }
  if ((m1 - m2).abs() > kStudioModuleTolM) {
    return GearPairCheck.refused(
        'Module mismatch: ${(m1 * 1000).toStringAsFixed(3)} mm vs '
        '${(m2 * 1000).toStringAsFixed(3)} mm.');
  }
  final double expected = m1 * (z1 + z2) / 2.0;
  final double actual = math.sqrt(
      (a.xM - b.xM) * (a.xM - b.xM) + (a.yM - b.yM) * (a.yM - b.yM));
  if ((expected - actual).abs() > kStudioCentreTolM) {
    return GearPairCheck.refused(
        'Centre distance ${(actual * 1000).toStringAsFixed(2)} mm ≠ '
        'required ${(expected * 1000).toStringAsFixed(2)} mm '
        '(m·(z₁+z₂)/2).');
  }
  return GearPairCheck.ok(
      expectedCentreM: expected, actualCentreM: actual);
}

/// Signed angular-velocity ratio ω(driven)/ω(driver) for an external
/// pair: −z(driver)/z(driven). Negative = opposite rotation.
double externalGearRatio({required int driverTeeth, required int drivenTeeth}) {
  return -driverTeeth / drivenTeeth;
}

/// Ideal reduction magnitude z(driven)/z(driver) (≥ 1 when driven is
/// larger). Kinematic only — NOT a torque or capacity claim.
double gearReductionMagnitude({required int driverTeeth, required int drivenTeeth}) {
  return drivenTeeth / driverTeeth;
}
