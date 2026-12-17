import 'package:flutter_test/flutter_test.dart';
import '../lib/features/studio/domain/assembly_dto.dart';
import '../lib/features/studio/domain/gear_kinematics.dart';
import '../lib/features/studio/domain/studio_types.dart';

void main() {
  test('20T drives 40T at 1500 RPM: 750 RPM opposite, 2:1', () {
    final ratio = externalGearRatio(driverTeeth: 20, drivenTeeth: 40);
    expect(ratio * 1500, -750);
    expect(gearReductionMagnitude(driverTeeth: 20, drivenTeeth: 40), 2);
  });

  test('gear pair refuses incorrect centre distance', () {
    StudioComponent gear(String id, int teeth, double x) => StudioComponent(
      id: id, kind: StudioComponentKind.gear, name: id,
      xM: x, yM: 0, rotationRad: 0,
      dims: StudioDims(teeth: teeth, moduleM: 0.002),
    );
    expect(checkGearPair(gear('a', 20, 0), gear('b', 40, 0.06)).ok, isTrue);
    expect(checkGearPair(gear('a', 20, 0), gear('b', 40, 0.08)).ok, isFalse);
  });
}
