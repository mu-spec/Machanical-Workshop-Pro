import 'calculator_spec.dart';

/// C07 — Linear thermal expansion of a free length.
final CalculatorSpec c07ThermalExpansion = CalculatorSpec(
  id: 'c07-thermal-expansion',
  version: '1.0.0',
  title: 'Thermal expansion',
  category: 'Thermal & fluids',
  description:
      'Free (unrestrained) linear growth or shrinkage of a length for a '
      'temperature change, from the mean coefficient of expansion.',
  formulaText: 'ΔL = α · L₀ · ΔT',
  assumptions: <String>[
    'The body is free to expand — no restraint, no buckling, no thermal stress.',
    'α is the mean coefficient over the temperature range (not instantaneous).',
    'ΔT is a temperature difference; absolute temperatures are never mixed in.',
    'Single material, uniform temperature throughout.',
  ],
  limitations: <String>[
    'Does not compute restrained (thermal) stress — that needs E and the restraint condition.',
    'α varies with temperature; values far outside the α’s stated range are not valid.',
  ],
  sources: <String>[
    'Definition of linear thermal expansion: ΔL = α·L₀·ΔT for small strains.',
    'Temperature differences convert exactly: 1 °C of difference = 1 K of difference.',
  ],
  diagram: 'thermal',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'initialLength',
      label: 'Initial length L₀',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 1000,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'coefficient',
      label: 'Mean expansion coefficient α',
      dimension: 'expansionCoefficient',
      units: <String>['10⁻⁶/K', '1/K', '1/°C'],
      minValue: 0,
      hint: 'From the material’s datasheet for your temperature range. Must be greater than zero.',
      exampleValue: 12,
      exampleUnit: '10⁻⁶/K',
    ),
    CalcInputSpec(
      key: 'temperatureChange',
      label: 'Temperature change ΔT',
      dimension: 'temperatureDifference',
      units: <String>['°C', 'K', '°F'],
      hint: 'Positive = heating, negative = cooling.',
      exampleValue: 50,
      exampleUnit: '°C',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'expansion', label: 'Change in length ΔL', dimension: 'length', units: <String>['mm', 'µm', 'cm', 'm', 'in'], primary: true),
    CalcOutputSpec(key: 'finalLength', label: 'Final length', dimension: 'length', units: <String>['mm', 'cm', 'm', 'in']),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: '1 m steel bar, α = 12 µm/m·K, ΔT = +50 K',
      inputs: <String, double>{'initialLength': 1.0, 'coefficient': 0.000012, 'temperatureChange': 50},
      expectedValues: <String, double>{
        'expansion': 0.0006,
        'finalLength': 1.0006,
      },
      tolerance: 1e-12,
      note: 'ΔL = 12e-6 × 1 × 50 = 0.0006 m = 0.6 mm. Independent check.',
    ),
    CalcFixture(
      name: 'Shrinkage case: ΔT = −50 K',
      inputs: <String, double>{'initialLength': 1.0, 'coefficient': 0.000012, 'temperatureChange': -50},
      expectedValues: <String, double>{
        'expansion': -0.0006,
        'finalLength': 0.9994,
      },
      tolerance: 1e-12,
      note: 'Sign must survive: cooling shortens the bar by the same magnitude.',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[
    CrossFieldCheck(
      message: 'Initial length must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['initialLength'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Expansion coefficient must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['coefficient'] ?? 0) > 0,
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final double l0 = c['initialLength']!;
    final double alpha = c['coefficient']!;
    final double deltaT = c['temperatureChange']!;
    assert(l0 > 0 && alpha > 0, 'length and coefficient must be positive');
    final double deltaL = alpha * l0 * deltaT;
    return CalcOutcome(
      values: <String, double>{'expansion': deltaL, 'finalLength': l0 + deltaL},
      warnings: const <String>[
        'Free expansion only: a restrained body would develop thermal stress instead.',
      ],
    );
  },
);
