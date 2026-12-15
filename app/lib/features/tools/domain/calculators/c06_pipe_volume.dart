import 'dart:math' as math;

import 'calculator_spec.dart';

/// C06 — Vertical round pipe/tank: internal, external and material volume.
final CalculatorSpec c06PipeVolume = CalculatorSpec(
  id: 'c06-pipe-volume',
  version: '1.0.0',
  title: 'Pipe / tank volume',
  category: 'Materials & structure',
  description:
      'Internal capacity, external envelope and wall-material volume of a '
      'vertical right-circular cylinder from outside diameter, wall '
      'thickness and length.',
  formulaText: 'Dᵢ = Dₒ − 2t;  Vᵢ = (π/4)·Dᵢ²·L;  Vₒ = (π/4)·Dₒ²·L;  '
      'V_material = Vₒ − Vᵢ;  m = ρ·V_material',
  assumptions: <String>[
    'Right circular cylinder, axis vertical, flat ends (no dished heads, no cone).',
    'Constant wall thickness over the full length.',
    'Material volume is the shell only — no flanges, no fittings, no weld metal.',
  ],
  limitations: <String>[
    'Liquid capacity assumes filling to the full length; freeboard and ullage are the user’s concern.',
    'Does not compute pressure rating or hoop stress.',
  ],
  sources: <String>[
    'Cylinder volumes from π/4·D²·L; shell volume = external − internal cylinder.',
  ],
  diagram: 'pipe',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'outerDiameter',
      label: 'Outside diameter',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 300,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'wallThickness',
      label: 'Wall thickness',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must be greater than zero and less than half the outside diameter.',
      exampleValue: 5,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'length',
      label: 'Length (height)',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 1000,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'density',
      label: 'Density',
      dimension: 'density',
      units: <String>['kg/m³', 'g/cm³', 'lb/ft³', 'lb/in³'],
      minValue: 0,
      hint: 'Used only for the shell mass. Must be greater than zero.',
      exampleValue: 7850,
      exampleUnit: 'kg/m³',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'internalVolume', label: 'Internal capacity', dimension: 'volume', units: <String>['L', 'm³', 'cm³', 'in³'], primary: true),
    CalcOutputSpec(key: 'externalVolume', label: 'External envelope', dimension: 'volume', units: <String>['L', 'm³', 'cm³', 'in³']),
    CalcOutputSpec(key: 'materialVolume', label: 'Wall material volume', dimension: 'volume', units: <String>['L', 'm³', 'cm³', 'in³']),
    CalcOutputSpec(key: 'shellMass', label: 'Shell mass', dimension: 'mass', units: <String>['kg', 'g', 'lb', 'oz']),
    CalcOutputSpec(key: 'innerDiameter', label: 'Inside diameter', dimension: 'length', units: <String>['mm', 'cm', 'm', 'in']),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: 'Ø300 × 5 mm wall, 1 m long, steel',
      inputs: <String, double>{'outerDiameter': 0.3, 'wallThickness': 0.005, 'length': 1.0, 'density': 7850},
      expectedValues: <String, double>{
        'internalVolume': 0.0660519855417254,
        'externalVolume': 0.07068583470577035,
        'materialVolume': 0.004633849164044954,
        'shellMass': 36.37571593775289,
        'innerDiameter': 0.29,
      },
      tolerance: 1e-9,
      note: 'Dᵢ = 0.29 m; Vᵢ = (π/4)(0.29²)(1) = 0.0660519855…; Vₒ = (π/4)(0.09) = 0.0706858347…; '
          'shell = 0.0046338492 m³; m = ×7850 = 36.3757159… kg.',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[
    CrossFieldCheck(
      message: 'Outside diameter must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['outerDiameter'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Wall thickness must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['wallThickness'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Length must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['length'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Density must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['density'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Wall thickness must be less than half the outside diameter.',
      ok: (Map<String, double> c, Map<String, String> s) {
        final double? outer = c['outerDiameter'];
        final double? t = c['wallThickness'];
        if (outer == null || t == null) return true;
        return t < outer / 2;
      },
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final double outer = c['outerDiameter']!;
    final double t = c['wallThickness']!;
    final double length = c['length']!;
    final double density = c['density']!;
    assert(outer > 0 && t > 0 && t < outer / 2, 'invalid wall geometry');
    assert(length > 0 && density > 0, 'length and density must be positive');
    final double inner = outer - 2 * t;
    final double vExternal = math.pi / 4 * outer * outer * length;
    final double vInternal = math.pi / 4 * inner * inner * length;
    final double vMaterial = vExternal - vInternal;
    return CalcOutcome(
      values: <String, double>{
        'internalVolume': vInternal,
        'externalVolume': vExternal,
        'materialVolume': vMaterial,
        'shellMass': vMaterial * density,
        'innerDiameter': inner,
      },
      warnings: const <String>[
        'Flat-ended cylinder: dished heads, nozzles and fittings are not included.',
      ],
    );
  },
);
