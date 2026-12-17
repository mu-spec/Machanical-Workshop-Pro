import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import '../lib/features/studio/domain/belt_kinematics.dart';
import '../lib/features/studio/domain/linkage_kinematics.dart';
import '../lib/features/studio/domain/studio_types.dart';

void main() {
  test('open and crossed equal pulleys use correct ideal sense', () {
    for (final a in BeltArrangement.values) {
      final check = checkBeltPair(driverDiameterM: 0.1, drivenDiameterM: 0.2,
          centreM: 0.5, arrangement: a);
      expect(check.ok, isTrue);
      expect(check.ratioMagnitude, 0.5);
      expect(check.sameDirection, a == BeltArrangement.open);
    }
    expect(beltLengthM(driverDiameterM: 0.1, drivenDiameterM: 0.1,
        centreM: 0.5, arrangement: BeltArrangement.open), closeTo(1 + 0.1 * math.pi, 1e-12));
    final crossed = beltLengthM(driverDiameterM: 0.1, drivenDiameterM: 0.1,
        centreM: 0.5, arrangement: BeltArrangement.crossed);
    final expected = 2 * math.sqrt(0.5 * 0.5 - 0.1 * 0.1) +
        (math.pi + 2 * math.asin(0.2)) * 0.1;
    expect(crossed, closeTo(expected, 1e-12));
  });
  test('crossed path lines touch both circles perpendicularly', () {
    final path = beltPath(driverX: 0, driverY: 0, driverRadiusM: 0.08,
        drivenX: 0.5, drivenY: 0, drivenRadiusM: 0.05,
        arrangement: BeltArrangement.crossed)!;
    for (final t in [path.tangentA, path.tangentB]) {
      final dx = t.drivenX - t.driverX;
      final dy = t.drivenY - t.driverY;
      expect(t.driverX * dx + t.driverY * dy, closeTo(0, 1e-12));
      expect((t.drivenX - 0.5) * dx + t.drivenY * dy, closeTo(0, 1e-12));
    }
  });
  test('both tangent families remain perpendicular for rotated centres', () {
    for (final arrangement in BeltArrangement.values) {
      const x0 = 0.2, y0 = -0.1, x1 = 0.5, y1 = 0.3;
      final path = beltPath(driverX: x0, driverY: y0, driverRadiusM: 0.08,
          drivenX: x1, drivenY: y1, drivenRadiusM: 0.05,
          arrangement: arrangement)!;
      for (final t in [path.tangentA, path.tangentB]) {
        final dx = t.drivenX - t.driverX, dy = t.drivenY - t.driverY;
        expect((t.driverX - x0) * dx + (t.driverY - y0) * dy,
            closeTo(0, 1e-12));
        expect((t.drivenX - x1) * dx + (t.drivenY - y1) * dy,
            closeTo(0, 1e-12));
      }
    }
  });
  test('four-bar branches close both prescribed circles', () {
    for (final branch in [-1, 1]) {
      final p = solveLinkage(crankM: 0.04, couplerM: 0.08,
          rockerM: 0.06, groundM: 0.09, theta: 0, branch: branch);
      expect(p.reachable, isTrue);
      expect(math.sqrt(math.pow(p.rockerJointX - p.crankJointX, 2) +
          math.pow(p.rockerJointY - p.crankJointY, 2)), closeTo(0.08, 1e-12));
      expect(math.sqrt(math.pow(p.rockerJointX - 0.09, 2) +
          math.pow(p.rockerJointY, 2)), closeTo(0.06, 1e-12));
      expect(p.rockerJointY.sign, branch.toDouble());
    }
  });
  test('coincident centres are reported as indeterminate', () {
    final p = solveLinkage(crankM: 1, couplerM: 1, rockerM: 1,
        groundM: 1, theta: 0, branch: 1);
    expect(p.reachable, isFalse);
    expect(p.singular, isTrue);
  });
}
