import 'calculator_spec.dart';

/// C09 — Helical compression/extension spring rate (elastic region).
final CalculatorSpec c09SpringRate = CalculatorSpec(
  id: 'c09-spring-rate',
  version: '1.0.0',
  title: 'Spring rate',
  category: 'Mechanics',
  description:
      'Linear spring rate (stiffness) of a helical spring from wire '
      'diameter, mean coil diameter, active coils and shear modulus.',
  formulaText: 'k = G · d⁴ / (8 · D³ · n)',
  assumptions: <String>[
    'Ends ground/squared and inactive coils excluded — n is the number of ACTIVE coils.',
    'Shear deformation of the wire only (no axial wire bending contribution).',
    'Elastic range: below the solid height and the proportional limit.',
    'G is the shear modulus of the wire material at working temperature.',
  ],
  limitations: <String>[
    'Rate only: no solid stress, no surge frequency, no buckling check.',
    'Wire friction (hysteresis) and coil-to-coil contact are not modelled.',
  ],
  sources: <String>[
    'Standard helical-spring rate relation derived from torsion of the wire: k = G·d⁴/(8·D³·n).',
  ],
  diagram: 'spring',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'wireDiameter',
      label: 'Wire diameter (d)',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 5,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'meanCoilDiameter',
      label: 'Mean coil diameter (D)',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must be greater than zero and larger than the wire diameter.',
      exampleValue: 35,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'activeCoils',
      label: 'Active coils (n)',
      dimension: 'dimensionless',
      units: <String>['1'],
      minValue: 0,
      hint: 'Must be greater than zero. Ground ends: count only the working coils.',
      exampleValue: 8,
      exampleUnit: '1',
    ),
    CalcInputSpec(
      key: 'shearModulus',
      label: 'Shear modulus (G)',
      dimension: 'shearModulus',
      units: <String>['GPa', 'MPa', 'Pa', 'ksi'],
      minValue: 0,
      hint: 'Must be greater than zero. Spring steel ≈ 77–79 GPa — check your material record.',
      exampleValue: 77,
      exampleUnit: 'GPa',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'springRate', label: 'Spring rate k', dimension: 'springRate', units: <String>['N/m', 'N/cm', 'kgf/mm'], primary: true),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: 'd=5, D=35 mm, 8 active coils, G=77 GPa',
      inputs: <String, double>{'wireDiameter': 0.005, 'meanCoilDiameter': 0.035, 'activeCoils': 8, 'shearModulus': 77e9},
      expectedValues: <String, double>{
        'springRate': 17538.265306122445,
      },
      tolerance: 1e-9,
      note: 'k = 77e9 × 0.005⁴ / (8 × 0.035³ × 8) = 17 538.2653… N/m = 17.54 N/mm.',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[
    CrossFieldCheck(
      message: 'Wire diameter must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['wireDiameter'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Mean coil diameter must be greater than the wire diameter.',
      ok: (Map<String, double> c, Map<String, String> s) {
        final double? d = c['wireDiameter'];
        final double? D = c['meanCoilDiameter'];
        if (d == null || D == null) return true;
        return D > d;
      },
    ),
    CrossFieldCheck(
      message: 'Active coils must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['activeCoils'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Shear modulus must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['shearModulus'] ?? 0) > 0,
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final double d = c['wireDiameter']!;
    final double D = c['meanCoilDiameter']!;
    final double n = c['activeCoils']!;
    final double G = c['shearModulus']!;
    assert(d > 0 && D > d && n > 0 && G > 0, 'invalid spring inputs');
    final double k = G * d * d * d * d / (8 * D * D * D * n);
    return CalcOutcome(
      values: <String, double>{'springRate': k},
      warnings: const <String>[
        'Elastic range only: check solid height and buckling before use.',
      ],
    );
  },
);
