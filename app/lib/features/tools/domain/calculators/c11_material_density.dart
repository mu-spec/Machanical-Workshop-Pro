import 'calculator_spec.dart';

/// C11 — Material density from a known mass and volume.
final CalculatorSpec c11MaterialDensity = CalculatorSpec(
  id: 'c11-material-density',
  version: '1.0.0',
  title: 'Material density',
  category: 'Materials & structure',
  description:
      'Density from a measured mass and displaced/occupied volume — the '
      'check-your-stock way to confirm a material record.',
  formulaText: 'ρ = m / V',
  assumptions: <String>[
    'Mass and volume refer to the same, homogeneous sample.',
    'Volume is the true material volume (no trapped air, no open porosity counted as solid).',
  ],
  limitations: <String>[
    'Compare the result against the materials library yourself — the calculator does not judge match or mismatch.',
    'Loose-fill or bulk densities are not comparable to solid densities.',
  ],
  sources: <String>[
    'Definition of density: ρ = m/V (kg/m³).',
  ],
  diagram: 'density',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'mass',
      label: 'Mass (m)',
      dimension: 'mass',
      units: <String>['kg', 'g', 'lb', 'oz'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 0.785,
      exampleUnit: 'kg',
    ),
    CalcInputSpec(
      key: 'volume',
      label: 'Volume (V)',
      dimension: 'volume',
      units: <String>['m³', 'L', 'cm³', 'in³'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 100,
      exampleUnit: 'cm³',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'density', label: 'Density (ρ)', dimension: 'density', units: <String>['kg/m³', 'g/cm³', 'lb/ft³'], primary: true),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: '785 g in 100 cm³',
      inputs: <String, double>{'mass': 0.785, 'volume': 0.0001},
      expectedValues: <String, double>{'density': 7850},
      tolerance: 1e-12,
      note: 'ρ = 0.785 / 1e-4 = 7850 kg/m³ — the classic steel cross-check.',
    ),
    CalcFixture(
      name: '2.7 kg in 1 L',
      inputs: <String, double>{'mass': 2.7, 'volume': 0.001},
      expectedValues: <String, double>{'density': 2700},
      tolerance: 1e-12,
      note: 'ρ = 2.7 / 0.001 = 2700 kg/m³ (aluminium-range value).',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[
    CrossFieldCheck(
      message: 'Mass must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['mass'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Volume must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['volume'] ?? 0) > 0,
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final double mass = c['mass']!;
    final double volume = c['volume']!;
    assert(mass > 0 && volume > 0, 'mass and volume must be positive');
    return CalcOutcome(
      values: <String, double>{'density': mass / volume},
      warnings: const <String>['Compare against a sourced material record before relying on it.'],
    );
  },
);
