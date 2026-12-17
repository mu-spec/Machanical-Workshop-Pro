import 'package:flutter_test/flutter_test.dart';
import '../lib/features/studio/domain/assembly_dto.dart';
import '../lib/features/studio/domain/component_geometry.dart';
import '../lib/features/studio/domain/constraints.dart';
import '../lib/features/studio/domain/kinematics_engine.dart';
import '../lib/features/studio/domain/studio_types.dart';
import '../lib/features/studio/export/assembly_project_json.dart';

MechanicalAssembly fixture() {
  const motor = StudioComponent(id: 'm', kind: StudioComponentKind.motor,
      name: 'Motor', xM: 0, yM: 0, rotationRad: 0,
      dims: StudioDims(rpm: 1500, direction: 'counterclockwise'));
  const g1 = StudioComponent(id: 'g1', kind: StudioComponentKind.gear,
      name: 'Driver', xM: 0, yM: 0, rotationRad: 0,
      dims: StudioDims(teeth: 20, moduleM: 0.002, boreM: 0.006));
  const g2 = StudioComponent(id: 'g2', kind: StudioComponentKind.gear,
      name: 'Driven', xM: 0.06, yM: 0, rotationRad: 0,
      dims: StudioDims(teeth: 40, moduleM: 0.002, boreM: 0.006));
  return MechanicalAssembly(id: 'fixture', name: 'Test', revision: 1,
      projectId: null, enteredUnits: 'mm', engineVersion: kAssemblyEngineVersion,
      components: [motor, g1, g2], constraints: const [
        StudioConstraint(id: 'drive', kind: StudioConstraintKind.drive,
            fromComponentId: 'm', fromPortId: 'axis', toComponentId: 'g1', toPortId: 'axis'),
        StudioConstraint(id: 'mesh', kind: StudioConstraintKind.gearMesh,
            fromComponentId: 'g1', fromPortId: 'rim', toComponentId: 'g2', toPortId: 'rim'),
      ]);
}

void main() {
  test('independent motor/gear assembly gives opposite 750 RPM and replay', () {
    final a = fixture();
    final model = buildKinematics(a);
    expect(model.supported, isTrue);
    expect(radPerSecToRpm(model.componentSpeedRad['g2']!), closeTo(-750, 1e-8));
    expect(frameAt(a, model, 0.7).angles, frameAt(a, model, 0.7).angles);
  });
  test('an unrelated motor connection does not drive a free linkage', () {
    final base = fixture();
    final linkage = StudioComponent(id: 'link', kind: StudioComponentKind.linkage,
      name: 'Free linkage', xM: 0.3, yM: 0, rotationRad: 0,
      dims: defaultDimsFor(StudioComponentKind.linkage));
    final model = buildKinematics(base.copyWith(components: [...base.components, linkage]));
    expect(model.linkageInputs['link'], isNull);
  });
  test('project roundtrip and malformed duplicate id refusal', () {
    final a = fixture();
    expect(decodeAssemblyProject(encodeAssemblyProject(a)).toJson(), a.toJson());
    final raw = a.toJson();
    final components = raw['components'] as List;
    components.add(components.first);
    expect(() => MechanicalAssembly.fromJson(raw), throwsA(isA<AssemblyFormatException>()));
  });
  test('bearing bore mismatch refuses without changing either component', () {
    final c = StudioComponent(id: 'b', kind: StudioComponentKind.bearing, name: 'Bearing',
      xM: 0, yM: 0, rotationRad: 0, dims: defaultDimsFor(StudioComponentKind.bearing));
    final shaft = StudioComponent(id: 's', kind: StudioComponentKind.shaft, name: 'Shaft',
      xM: 0, yM: 0, rotationRad: 0, dims: const StudioDims(diameterM: 0.02, lengthM: 0.08));
    final a = fixture().copyWith(components: [c, shaft], constraints: []);
    final verdict = validateConnection(a, kind: StudioConstraintKind.bearingSupport,
      fromComponentId: 'b', fromPortId: 'axis', toComponentId: 's', toPortId: 'axis');
    expect(verdict.ok, isFalse);
    expect(c.dims.boreM, 0.012);
    expect(shaft.dims.diameterM, 0.02);
  });
}
