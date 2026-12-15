import 'calculator_spec.dart';

/// C08 — Pressure ↔ force over an area (F = p·A), either direction.
final CalculatorSpec c08PressureForce = CalculatorSpec(
  id: 'c08-pressure-force',
  version: '1.0.0',
  title: 'Pressure & force',
  category: 'Mechanics',
  description:
      'Acting force from pressure and area, or the missing quantity from '
      'the other two (F = p·A).',
  formulaText: 'F = p · A',
  assumptions: <String>[
    'Pressure acts uniformly and perpendicular over the whole area.',
    'Area is the pressure-loaded area (piston face, gland, diaphragm), not the envelope.',
    'Static pressure — no flow, no dynamic or water-hammer effects.',
  ],
  limitations: <String>[
    'No seal friction, no rod area subtraction (single-acting idealisation unless the user enters the net area).',
    'Does not check pressure ratings of any component.',
  ],
  sources: <String>[
    'Definition of pressure: p = F/A, rearranged as F = p·A.',
    '1 bar = 100 000 Pa exactly; 1 psi = 4.4482216152605 N / (0.0254 m)².',
  ],
  diagram: 'piston',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'mode',
      label: 'Calculate',
      dimension: 'dimensionless',
      units: <String>['1'],
      selectOptions: <String>['Force from pressure', 'Area from force', 'Pressure from force'],
      hint: 'Pick the quantity to solve for.',
    ),
    CalcInputSpec(
      key: 'pressure',
      label: 'Pressure',
      dimension: 'pressure',
      units: <String>['Pa', 'kPa', 'MPa', 'bar', 'psi'],
      minValue: 0,
      required: false,
      hint: 'Required when solving for force or area.',
      exampleValue: 1,
      exampleUnit: 'bar',
    ),
    CalcInputSpec(
      key: 'force',
      label: 'Force',
      dimension: 'force',
      units: <String>['N', 'kN', 'lbf'],
      minValue: 0,
      required: false,
      hint: 'Required when solving for pressure or area.',
      exampleValue: 1000,
      exampleUnit: 'N',
    ),
    CalcInputSpec(
      key: 'area',
      label: 'Area',
      dimension: 'area',
      units: <String>['mm²', 'cm²', 'm²', 'in²'],
      minValue: 0,
      required: false,
      hint: 'Required when solving for force or pressure.',
      exampleValue: 100,
      exampleUnit: 'mm²',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'force', label: 'Force', dimension: 'force', units: <String>['N', 'kN', 'lbf'], primary: true),
    CalcOutputSpec(key: 'pressure', label: 'Pressure', dimension: 'pressure', units: <String>['Pa', 'kPa', 'MPa', 'bar', 'psi'], primary: true),
    CalcOutputSpec(key: 'area', label: 'Area', dimension: 'area', units: <String>['mm²', 'cm²', 'm²', 'in²'], primary: true),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: '1 bar over 100 mm² → force',
      inputs: <String, double>{'pressure': 100000, 'area': 0.0001},
      selects: <String, String>{'mode': 'Force from pressure'},
      expectedValues: <String, double>{'force': 10, 'pressure': 100000, 'area': 0.0001},
      tolerance: 1e-12,
      note: 'F = 1e5 Pa × 1e-4 m² = 10 N exactly.',
    ),
    CalcFixture(
      name: '1 kN over 500 mm² → pressure',
      inputs: <String, double>{'force': 1000, 'area': 0.0005},
      selects: <String, String>{'mode': 'Pressure from force'},
      expectedValues: <String, double>{'force': 1000, 'pressure': 2000000, 'area': 0.0005},
      tolerance: 1e-12,
      note: 'p = 1000 N / 5e-4 m² = 2e6 Pa = 20 bar.',
    ),
    CalcFixture(
      name: '2 bar and 1 kN → area',
      inputs: <String, double>{'pressure': 200000, 'force': 1000},
      selects: <String, String>{'mode': 'Area from force'},
      expectedValues: <String, double>{'force': 1000, 'pressure': 200000, 'area': 0.005},
      tolerance: 1e-12,
      note: 'A = 1000 N / 2e5 Pa = 0.005 m² = 5000 mm².',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[
    CrossFieldCheck(
      message: 'This mode needs a pressure value.',
      ok: (Map<String, double> c, Map<String, String> s) {
        final String mode = s['mode'] ?? 'Force from pressure';
        return mode != 'Force from pressure' && mode != 'Area from force' || c.containsKey('pressure');
      },
    ),
    CrossFieldCheck(
      message: 'This mode needs a force value.',
      ok: (Map<String, double> c, Map<String, String> s) {
        final String mode = s['mode'] ?? 'Force from pressure';
        return mode != 'Pressure from force' && mode != 'Area from force' || c.containsKey('force');
      },
    ),
    CrossFieldCheck(
      message: 'This mode needs an area value.',
      ok: (Map<String, double> c, Map<String, String> s) {
        final String mode = s['mode'] ?? 'Force from pressure';
        return mode != 'Force from pressure' && mode != 'Pressure from force' || c.containsKey('area');
      },
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final String mode = s['mode'] ?? 'Force from pressure';
    if (mode == 'Area from force') {
      final double pressure = c['pressure']!;
      final double force = c['force']!;
      assert(pressure > 0, 'pressure must be positive');
      final double area = force / pressure;
      return CalcOutcome(
        values: <String, double>{'force': force, 'pressure': pressure, 'area': area},
        warnings: const <String>['Uniform pressure over the full area, static conditions.'],
      );
    }
    if (mode == 'Pressure from force') {
      final double force = c['force']!;
      final double area = c['area']!;
      assert(area > 0, 'area must be positive');
      final double pressure = force / area;
      return CalcOutcome(
        values: <String, double>{'force': force, 'pressure': pressure, 'area': area},
        warnings: const <String>['Uniform pressure over the full area, static conditions.'],
      );
    }
    final double pressure = c['pressure']!;
    final double area = c['area']!;
    final double force = pressure * area;
    return CalcOutcome(
      values: <String, double>{'force': force, 'pressure': pressure, 'area': area},
      warnings: const <String>['Uniform pressure over the full area, static conditions.'],
    );
  },
);
